"""Tamil: Tesseract (the app's rule) vs PaddleOCR PP-OCRv5 (text finder + Tamil reader).

Both readers get the same safety rule as the app: read twice (as taken, and at another size), and
speak only the lines both reads agree on, when the first read is confident enough.

Pictures: the 30 Tamil test lines + 2 blanks from bench/testset, and real photos in bench/real.
Writes bench/out/tamil.md
"""
import json, pathlib, subprocess, time, sys
from PIL import Image, ImageOps

sys.path.insert(0, str(pathlib.Path(__file__).parent))
from compare import TESTSET, TESSDATA, OUT, norm, tidy, blanks  # noqa: E402

REAL = pathlib.Path(__file__).parent / "real"
OUT.mkdir(exist_ok=True)


def other_size(path):
    im = Image.open(path)
    f = 1.5 if max(im.size) <= 1400 else 0.67
    p = OUT / ("_other_" + pathlib.Path(path).name)
    im.resize((int(im.width * f), int(im.height * f)), Image.LANCZOS).save(p)
    return p


def agreed(a_lines, b_lines):
    """Lines of a that b also has (same rule as the app: 4+ letters, 40%+ of the text)."""
    count = lambda s: sum(c.isalnum() or 0x0B82 <= ord(c) <= 0x0BCD for c in s)
    b = {norm(x) for x in b_lines}
    a = [norm(x) for x in a_lines if norm(x)]
    kept = [x for x in a if x in b and count(x) >= 3]
    tot, k = count("".join(a)), count("".join(kept))
    return kept if (k >= 4 and tot and k / tot >= 0.4) else []


def tess_once(path):
    g = OUT / ("_grey_" + pathlib.Path(path).name)
    ImageOps.grayscale(Image.open(path)).save(g)
    out = subprocess.run(["tesseract", str(g), "-", "--tessdata-dir", str(TESSDATA), "-l", "tam", "--psm", "3",
                          "--oem", "1", "-c", "tessedit_create_tsv=1"], capture_output=True, text=True).stdout
    lines, confs, cur = {}, [], None
    for row in out.splitlines()[1:]:
        f = row.split("\t")
        if len(f) == 12 and f[11].strip() and float(f[10]) >= 0:
            key = (f[2], f[3], f[4])
            lines.setdefault(key, []).append(f[11]); confs.append(float(f[10]))
    text = [tidy(" ".join(w)) for w in lines.values()]
    return [t for t in text if t], (sum(confs) / len(confs) if confs else 0)


_paddle = None
def paddle_once(path):
    global _paddle
    if _paddle is None:
        from paddleocr import PaddleOCR
        _paddle = PaddleOCR(text_detection_model_name="PP-OCRv5_mobile_det",
                            text_recognition_model_name="ta_PP-OCRv5_mobile_rec",
                            use_doc_orientation_classify=False, use_doc_unwarping=False,
                            use_textline_orientation=False, enable_mkldnn=False)
    res = _paddle.predict(str(path))
    texts, scores = [], []
    for r in res:
        for t, s in zip(r["rec_texts"], r["rec_scores"]):
            if t.strip():
                texts.append(t); scores.append(s * 100)
    return texts, (sum(scores) / len(scores) if scores else 0)


def checked(fn, path):
    t0 = time.time()
    a, ca = fn(path)
    if not a or ca < 80:
        return [], ca, time.time() - t0
    b, _ = fn(other_size(path))
    return agreed(a, b), ca, time.time() - t0


def main():
    truth = [r for r in json.load(open(TESTSET / "truth.json")) if r["lang"] == "ta"]
    items = [{"file": str(TESTSET / r["file"]), "level": r["level"], "text": r["text"]} for r in truth]
    items += [dict(b, level="blank") for b in blanks() if b["lang"] == "ta"]
    real = [r for r in json.load(open(REAL / "truth.json")) if r["lang"] == "ta"]
    md = ["# Tamil: Tesseract vs PaddleOCR PP-OCRv5", "",
          "| Reader | Level | Pictures | Read aloud correctly | Read aloud wrongly | Held back | s/picture |",
          "|---|---|---:|---:|---:|---:|---:|"]
    wrong_notes, real_notes = [], []
    for name, fn in [("Tesseract", tess_once), ("PaddleOCR", paddle_once)]:
        rows = []
        for it in items:
            kept, c, s = checked(fn, it["file"])
            said = " ".join(kept)
            ok = norm(said) == norm(it["text"])
            rows.append((it, said, ok, s))
            if said and not ok:
                wrong_notes.append(f"- {name} {pathlib.Path(it['file']).name}: expected `{it['text']}`, said `{said}`")
        for lvl in ["clean", "mild", "hard", "blank"]:
            g = [r for r in rows if r[0]["level"] == lvl]
            md.append(f"| {name} | {lvl} | {len(g)} | {sum(1 for r in g if r[1] and r[2])} | "
                      f"{sum(1 for r in g if r[1] and not r[2])} | {sum(1 for r in g if not r[1])} | "
                      f"{sum(r[3] for r in g) / max(1, len(g)):.2f} |")
        for r in real:
            kept, c, _ = checked(fn, REAL / r["file"])
            raw, _ = fn(REAL / r["file"])
            hit = [k for k in r["key"] if norm(k) in norm(" ".join(kept))]
            real_notes.append(f"- {name} {r['file']}: spoke `{' / '.join(kept) or '(held back)'}`; "
                              f"key phrases found {len(hit)}/{len(r['key'])}; first read (not spoken): `{' / '.join(raw)[:160]}`")
    md += ["", "## Wrong readings", *(wrong_notes or ["None."]), "", "## Real photos", *real_notes]
    (OUT / "tamil.md").write_text("\n".join(md) + "\n")
    print("\n".join(md))


if __name__ == "__main__":
    main()
