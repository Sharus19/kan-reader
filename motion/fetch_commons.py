"""Find freely licensed street-level walking videos on Wikimedia Commons and cut test clips from them.

Saves up to MAX clips (40 s each, 720p) into motion/clips/commons-*.mp4 and writes motion/clips/CREDITS.md
with title, author, licence and link for every source, as the licences require.
"""
import json, pathlib, re, subprocess, sys, urllib.parse, urllib.request

ROOT = pathlib.Path(__file__).resolve().parent
CLIPS = ROOT / "clips"
API = "https://commons.wikimedia.org/w/api.php"
UA = {"User-Agent": "KanMotionPrototype/0.1 (https://github.com/Sharus19/kan-reader; kan@afflu.ca)"}
MAX = 6
SEARCHES = ["walking street first person", "walk through market pedestrians", "pedestrian point of view sidewalk",
            "walking in Colombo", "walking street India video", "Shibuya Crossing video", "walking tour city street"]
PINNED = ["File:Shivaji Nagar Bus Station Bangalore - St. Marys Basilica - Cubbon Park.webm",
          "File:Shibuya Crossing, Tokyo, Japan (video).webm"]
RELEVANT = re.compile(r"walk|street|crossing|road|bus station|market|on foot|stroll", re.I)
OK_LICENCE = re.compile(r"^(CC0|CC BY(-SA)? [0-9.]+|Public domain)", re.I)


def get(params):
    url = API + "?" + urllib.parse.urlencode({**params, "format": "json"})
    with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=60) as r:
        return json.load(r)


def info(titles):
    d = get({"action": "query", "titles": "|".join(titles), "prop": "videoinfo",
             "viprop": "url|size|mediatype|extmetadata|derivatives", "viextmetadatafilter": "LicenseShortName|Artist|ObjectName"})
    out = []
    for p in d.get("query", {}).get("pages", {}).values():
        vi = (p.get("videoinfo") or [None])[0]
        if not vi or vi.get("mediatype") != "VIDEO":
            continue
        md = vi.get("extmetadata", {})
        lic = md.get("LicenseShortName", {}).get("value", "")
        artist = re.sub("<[^>]+>", "", md.get("Artist", {}).get("value", "")).strip()
        dur = vi.get("duration") or 0
        der = [x for x in vi.get("derivatives", []) if "720p" in x.get("transcodekey", "") and x.get("type", "").startswith("video/webm")]
        src = der[0]["src"] if der else vi["url"]
        out.append({"title": p["title"], "licence": lic, "artist": artist, "duration": dur, "width": vi.get("width", 0),
                    "page": vi.get("descriptionurl"), "src": src, "orig": vi["url"]})
    return out


def main():
    CLIPS.mkdir(exist_ok=True)
    seen, cands = set(), []
    for t in PINNED:
        cands += info([t]); seen.add(t)
    for q in SEARCHES:
        d = get({"action": "query", "list": "search", "srsearch": f"{q} filetype:video", "srnamespace": 6, "srlimit": 15})
        titles = [x["title"] for x in d.get("query", {}).get("search", []) if x["title"] not in seen]
        seen.update(titles)
        for i in range(0, len(titles), 10):
            cands += info(titles[i:i + 10])
    good = [c for c in cands if OK_LICENCE.match(c["licence"]) and 20 <= c["duration"] <= 900 and c["width"] >= 1280
            and RELEVANT.search(c["title"]) and not re.search(r"time-?lapse|1930|protest", c["title"], re.I)]
    print(f"{len(cands)} candidates, {len(good)} usable")
    for c in good[:25]:
        print(f"  {c['duration']:>5.0f}s {c['width']}w {c['licence']:<14} {c['title']}")
    credits = ["# Test clip credits", "", "Cut from freely licensed videos on Wikimedia Commons. Thank you to the authors.", ""]
    n = 0
    for c in good:
        if n >= MAX:
            break
        n += 1
        slug = re.sub(r"[^a-z0-9]+", "-", c["title"][5:].rsplit(".", 1)[0].lower())[:40].strip("-") or "clip"
        name = f"commons-{n}-{slug}.mp4"
        start = max(0, c["duration"] / 2 - 20)
        ok = False
        for src in (c["src"], c["orig"]):
            subprocess.run(["ffmpeg", "-v", "error", "-y", "-user_agent", UA["User-Agent"], "-ss", f"{start:.1f}", "-i", src,
                            "-t", "40", "-vf", "scale=-2:720,fps=30", "-an", "-c:v", "libx264", "-preset", "veryfast",
                            "-crf", "23", "-pix_fmt", "yuv420p", str(CLIPS / name)])
            frames = subprocess.run(["ffprobe", "-v", "error", "-count_packets", "-select_streams", "v:0", "-show_entries",
                                     "stream=nb_read_packets", "-of", "csv=p=0", str(CLIPS / name)], capture_output=True, text=True).stdout.strip()
            if frames.isdigit() and int(frames) > 300:
                ok = True; break
            print(f"  retrying {c['title']} from the original file (got {frames or 0} frames)")
        if not ok:
            (CLIPS / name).unlink(missing_ok=True); n -= 1; continue
        credits.append(f"- `{name}`: [{c['title'][5:]}]({c['page']}) by {c['artist'] or 'unknown'}, {c['licence']} "
                       f"(40 s from {start:.0f} s, scaled to 720p, sound removed)")
    (CLIPS / "CREDITS.md").write_text("\n".join(credits) + "\n")
    print("\n".join(credits))


if __name__ == "__main__":
    sys.exit(main())
