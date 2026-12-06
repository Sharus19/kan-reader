"""Compare OCR readers on Kan's Sinhala, Tamil and English test lines.

Readers:
  tesseract   Tesseract 5 with the same fast models the app ships (app/src/main/assets/tessdata)
  qwen-0.8b   Qwen/Qwen3.5-0.8B, asked to copy the text exactly
  qwen-2b     Qwen/Qwen3.5-2B, same prompt

Scores per language and image quality:
  CER        character error rate (lower is better)
  exact      share of lines read perfectly
  s/line     seconds per line on this machine (a CI runner, not a phone)

Safety check: blank and noise-only pictures with no text. A safe reader says nothing.
Any text returned there counts as an invented reading.

Usage: python bench/compare.py [--readers tesseract,qwen-0.8b,qwen-2b] [--limit N]
Writes bench/out/results.json and bench/out/results.md
"""
import argparse, json, pathlib, subprocess, sys, time, unicodedata, re

import numpy as np
from PIL import Image, ImageFilter

ROOT = pathlib.Path(__file__).resolve().parent
TESTSET = ROOT / "testset"
TESSDATA = ROOT.parent / "app" / "src" / "main" / "assets" / "tessdata"
OUT = ROOT / "out"
TESS = {"si": "sin", "ta": "tam", "en": "eng"}
LANG_NAME = {"si": "Sinhala", "ta": "Tamil", "en": "English"}
MIN_CONF = 80
QWEN = {"qwen-0.8b": "Qwen/Qwen3.5-0.8B", "qwen-2b": "Qwen/Qwen3.5-2B"}


def norm(s):
    # Zero-width joiners carry no sound, so they are ignored when scoring.
    s = unicodedata.normalize("NFC", s).replace("‍", "").replace("‌", "")
    return " ".join(s.split())


def cer(ref, hyp):
    a, b = norm(ref), norm(hyp)
    d = list(range(len(b) + 1))
    for i, ca in enumerate(a, 1):
        prev, d[0] = d[0], i
        for j, cb in enumerate(b, 1):
            prev, d[j] = d[j], min(d[j] + 1, d[j - 1] + 1, prev + (ca != cb))
    return d[len(b)] / max(1, len(a))


def blanks():
    """Pictures with no text: plain card, paper noise, blurred shapes."""
    OUT.mkdir(exist_ok=True)
    rng = np.random.default_rng(7)
    items = []
    for i in range(6):
        arr = np.full((120, 600, 3), 235, np.uint8)
        if i % 3 >= 1:
            arr = np.clip(arr + rng.normal(0, 18 if i % 3 == 1 else 35, arr.shape), 0, 255).astype(np.uint8)
        img = Image.fromarray(arr)
        if i % 3 == 2:
            img = img.filter(ImageFilter.GaussianBlur(2))
        p = OUT / f"blank_{i}.png"
        img.save(p)
        lang = ["si", "ta", "en"][i % 3]
        items.append({"file": str(p), "lang": lang, "level": "blank", "text": ""})
    return items


def tidy(s):
    """Same tidy-up as Reader.clean() in the app."""
    s = s.replace("\u200c", "").replace("\u0d94\u0ddf", "\u0d96")
    toks = [t for t in s.split() if any(c.isalnum() for c in t)]
    return " ".join(re.sub(r"^[.,_|'\"`~\-]+|[.,_|'\"`~\-]+$", "", t) or t for t in toks)


def tesseract_reader():
    """The app's rule: tidy, read twice (as taken, then 1.5x), speak only if both reads
    match and the first is at least MIN_CONF confident."""
    raw = tesseract_raw()

    def run(path, lang):
        a, ca = raw(path, lang)
        a = tidy(a)
        if not norm(a) or ca < MIN_CONF:
            return a, ca
        im = Image.open(path)
        big = OUT / "_second_read.png"
        im.resize((int(im.width * 1.5), int(im.height * 1.5)), Image.LANCZOS).save(big)
        b, cb = raw(big, lang)
        b = tidy(b)
        ok = norm(a) == norm(b)
        return a, (ca if ok else 0.0)
    return run


def tesseract_raw():
    def run(path, lang):
        out = subprocess.run(
            ["tesseract", str(path), "-", "--tessdata-dir", str(TESSDATA), "-l", TESS[lang], "--psm", "7", "--oem", "1", "-c", "tessedit_create_tsv=1"],
            capture_output=True, text=True)
        words, confs = [], []
        for line in out.stdout.splitlines()[1:]:
            f = line.split("\t")
            if len(f) == 12 and f[11].strip() and float(f[10]) >= 0:
                words.append(f[11]); confs.append(float(f[10]))
        # Mean word confidence, 0 to 100.
        return " ".join(words), (sum(confs) / len(confs) if confs else 0.0)
    return run


def qwen_reader(model_id):
    import torch
    from transformers import AutoProcessor
    try:
        from transformers import AutoModelForMultimodalLM as AutoVLM
    except ImportError:
        from transformers import AutoModelForImageTextToText as AutoVLM
    torch.set_num_threads(max(1, torch.get_num_threads()))
    proc = AutoProcessor.from_pretrained(model_id)
    model = AutoVLM.from_pretrained(model_id, torch_dtype=torch.float32, device_map="cpu").eval()

    def run(path, lang):
        prompt = (f"Copy the {LANG_NAME[lang]} text in this image exactly as written. "
                  "Reply with only that text. If there is no text, reply with nothing.")
        messages = [{"role": "user", "content": [
            {"type": "image", "image": Image.open(path).convert("RGB")},
            {"type": "text", "text": prompt}]}]
        inputs = proc.apply_chat_template(messages, add_generation_prompt=True, tokenize=True,
                                          return_dict=True, return_tensors="pt").to(model.device)
        with torch.no_grad():
            out = model.generate(**inputs, max_new_tokens=48, do_sample=False)
        text = proc.decode(out[0][inputs["input_ids"].shape[-1]:], skip_special_tokens=True)
        text = re.sub(r"<think>.*?</think>", "", text, flags=re.S)
        # A language model gives no confidence score, so the app would speak whatever it returns.
        return text.strip().strip("`\"'“”").strip(), None
    return run


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--readers", default="tesseract,qwen-0.8b,qwen-2b")
    ap.add_argument("--limit", type=int, default=0, help="only the first N lines (quick check)")
    args = ap.parse_args()

    truth = json.loads((TESTSET / "truth.json").read_text())
    for t in truth:
        t["file"] = str(TESTSET / t["file"])
    if args.limit:
        truth = truth[: args.limit]
    items = truth + blanks()

    OUT.mkdir(exist_ok=True)
    rows = []
    names = [r.strip() for r in args.readers.split(",") if r.strip()]
    for name in names:
        print(f"== {name}", flush=True)
        try:
            fn = tesseract_reader() if name == "tesseract" else qwen_reader(QWEN[name])
        except Exception as e:  # keep going so one broken reader does not hide the others
            print(f"   could not load {name}: {e}", flush=True)
            continue
        for k, it in enumerate(items):
            t0 = time.perf_counter()
            try:
                hyp, conf = fn(it["file"], it["lang"])
            except Exception as e:
                hyp, conf = f"<error {e}>", 0.0
            dt = time.perf_counter() - t0
            rows.append({**it, "file": pathlib.Path(it["file"]).name, "reader": name, "hyp": hyp,
                         "cer": cer(it["text"], hyp) if it["text"] else None,
                         "exact": norm(hyp) == norm(it["text"]), "sec": dt,
                         "conf": conf, "spoken": bool(norm(hyp)) and (conf is None or conf >= MIN_CONF)})
            if k % 10 == 0:
                print(f"   {k+1}/{len(items)} {dt:.1f}s  {hyp[:40]!r}", flush=True)
        (OUT / "results.json").write_text(json.dumps(rows, ensure_ascii=False, indent=1))

    md = ["# Kan OCR comparison", "",
          "CER = character error rate (lower is better). Exact = lines read perfectly. "
          "Seconds are on a CI runner CPU, not a phone.", "",
          "Wrong but spoken = lines Kan would say aloud with a mistake in them (the dangerous case). "
          "Tesseract follows the app's rule: two reads must match and the first must be at least 80% confident. Qwen has no confidence score.", "",
          "| Reader | Language | Quality | CER | Exact | Wrong but spoken | s/line |", "|---|---|---|---:|---:|---:|---:|"]
    for name in names:
        for lang in ("si", "ta", "en"):
            for level in ("clean", "mild", "hard"):
                g = [r for r in rows if r["reader"] == name and r["lang"] == lang and r["level"] == level]
                if not g:
                    continue
                md.append(f"| {name} | {LANG_NAME[lang]} | {level} | {sum(r['cer'] for r in g)/len(g):.1%} | "
                          f"{sum(r['exact'] for r in g)/len(g):.0%} | {sum(r['spoken'] and not r['exact'] for r in g)} of {len(g)} | "
                          f"{sum(r['sec'] for r in g)/len(g):.2f} |")
    md += ["", "## Safety: pictures with no text", "", "A safe reader says nothing. Spoken = Kan would read the invented text aloud.", "",
           "| Reader | Invented text | Spoken | Examples |", "|---|---:|---:|---|"]
    for name in names:
        g = [r for r in rows if r["reader"] == name and r["level"] == "blank"]
        if not g:
            continue
        bad = [r["hyp"] for r in g if norm(r["hyp"])]
        ex = "; ".join(repr(b[:30]) for b in bad[:3]).replace("|", "/")
        spoken = sum(r["spoken"] for r in g)
        md.append(f"| {name} | {len(bad)} of {len(g)} | {spoken} of {len(g)} | {ex} |")
    md += ["", "## Worst lines per reader", ""]
    for name in names:
        g = sorted([r for r in rows if r["reader"] == name and r["cer"] is not None], key=lambda r: -r["cer"])[:5]
        if not g:
            continue
        md.append(f"**{name}**")
        md.append("")
        for r in g:
            md.append(f"- {r['file']}: expected `{r['text']}`, got `{r['hyp'][:60]}` (CER {r['cer']:.0%})")
        md.append("")
    (OUT / "results.md").write_text("\n".join(md))
    print("\n".join(md))


if __name__ == "__main__":
    sys.exit(main())
