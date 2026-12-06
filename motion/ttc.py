"""Kan motion prototype: time-to-contact warnings from a single phone camera.

For every video in motion/clips/:
  1. Detect people, vehicles, bikes and animals ~10 times a second (SSDLite MobileNetV3, a phone-class model).
  2. Track each object from frame to frame.
  3. Measure how fast it grows in the picture. Time to contact = size / growth rate.
     No distances or speeds needed, and it works whether the user, the object, or both are moving.
  4. If an object is in the walking path and will arrive within WARN seconds, beep faster as it gets closer,
     and say one word ("Stop") under DANGER seconds.

Writes motion/out/<clip>-ttc.mp4 (annotated, with the warning beeps), <clip>.csv and summary.md.
"""
import csv, math, pathlib, subprocess, sys, wave

import cv2
import numpy as np
import torch
from torchvision.models.detection import ssdlite320_mobilenet_v3_large, SSDLite320_MobileNet_V3_Large_Weights

ROOT = pathlib.Path(__file__).resolve().parent
CLIPS, OUT = ROOT / "clips", ROOT / "out"
OUT.mkdir(exist_ok=True)

FPS_DETECT = 10          # detections per second (what an old phone might manage)
WARN, DANGER = 3.0, 1.5  # seconds
WINDOW = 1.0             # seconds of history used to measure growth
MIN_SCORE = 0.40
PATH = (0.28, 0.72)      # central corridor, as a share of frame width
MIN_H = 0.15             # anything under 3 s away at walking speed fills at least this share of the frame height
CONFIRM = 3              # detections in a row on a collision course before beeping (cuts one-frame noise)
USER_HALF_WIDTH = 0.35   # metres: half a person's width plus a little room
VEHICLE_MARGIN = 1.0     # metres: keep a wider berth from anything with an engine
VEHICLES = {"car", "bus", "truck", "motorcycle"}
WIDTH_M = {"person": 0.5, "bicycle": 0.6, "motorcycle": 0.8, "dog": 0.4, "cow": 0.7, "horse": 0.7,
           "car": 1.8, "bus": 2.5, "truck": 2.5}

W = SSDLite320_MobileNet_V3_Large_Weights.COCO_V1
NAMES = W.meta["categories"]
KEEP = {"person", "bicycle", "car", "motorcycle", "bus", "truck", "dog", "cow", "horse", "bench", "chair",
        "fire hydrant", "stop sign", "parking meter", "potted plant", "suitcase"}

torch.set_num_threads(max(1, torch.get_num_threads()))
model = ssdlite320_mobilenet_v3_large(weights=W).eval()
prep = W.transforms()


def detect(frame_bgr):
    rgb = cv2.cvtColor(frame_bgr, cv2.COLOR_BGR2RGB)
    t = prep(torch.from_numpy(rgb).permute(2, 0, 1))
    with torch.no_grad():
        o = model([t])[0]
    out = []
    for box, lab, sc in zip(o["boxes"].tolist(), o["labels"].tolist(), o["scores"].tolist()):
        name = NAMES[lab]
        if sc >= MIN_SCORE and name in KEEP:
            out.append((box, name, sc))
    return out


def iou(a, b):
    x1, y1, x2, y2 = max(a[0], b[0]), max(a[1], b[1]), min(a[2], b[2]), min(a[3], b[3])
    inter = max(0, x2 - x1) * max(0, y2 - y1)
    ua = (a[2] - a[0]) * (a[3] - a[1]) + (b[2] - b[0]) * (b[3] - b[1]) - inter
    return inter / ua if ua > 0 else 0


class Track:
    n = 0
    def __init__(self, box, name, t):
        Track.n += 1
        self.id, self.name, self.hist, self.missed = Track.n, name, [(t, box)], 0
        self.ttc, self.miss_by, self.streak = None, None, 0

    def update(self, box, t):
        self.hist.append((t, box)); self.missed = 0
        self.hist = [h for h in self.hist if t - h[0] <= WINDOW]
        if len(self.hist) >= 7:
            ts = np.array([h[0] for h in self.hist])
            size = np.array([math.sqrt(max(1, (b[2] - b[0]) * (b[3] - b[1]))) for _, b in self.hist])
            rate = np.polyfit(ts, np.log(size), 1)[0]          # relative growth per second
            self.ttc = 1.0 / rate if rate > 0.02 else None      # shrinking or steady: no contact
            # Where will it be when it reaches us? Offset from straight ahead, measured in the object's
            # own widths (image x / image width = real X / real width, so no distance is needed).
            r = np.array([((b[0] + b[2]) / 2 - self.cx0) / max(1, b[2] - b[0]) for _, b in self.hist])
            slope, now = np.polyfit(ts, r, 1)
            now = now + slope * ts[-1]
            self.miss_by = abs(now + slope * self.ttc) if self.ttc else None
        return self

    @property
    def box(self):
        return self.hist[-1][1]

    def in_path(self, width, height):
        """Big enough to be close, and predicted to reach us rather than pass to one side."""
        b = self.box
        big_enough = (b[3] - b[1]) >= MIN_H * height  # far-away boxes jitter and fake growth
        if not big_enough or self.miss_by is None:
            return False
        margin = VEHICLE_MARGIN if self.name in VEHICLES else USER_HALF_WIDTH
        limit = 0.5 + margin / WIDTH_M.get(self.name, 0.6)
        return self.miss_by < limit


def beeps(events, duration, sr=44100):
    """Parking-sensor style: one beep at each event time, pitch higher when closer."""
    audio = np.zeros(int(duration * sr), dtype=np.float32)
    for t, level in events:
        f = 1400 if level == "danger" else 950
        n = int(0.07 * sr); i = int(t * sr)
        if i + n >= len(audio): continue
        tone = np.sin(2 * np.pi * f * np.arange(n) / sr) * np.hanning(n) * 0.5
        audio[i:i + n] += tone.astype(np.float32)
    return np.clip(audio, -1, 1)


def process(path):
    cap = cv2.VideoCapture(str(path))
    fps = cap.get(cv2.CAP_PROP_FPS) or 30
    w, h = int(cap.get(3)), int(cap.get(4))
    step = max(1, round(fps / FPS_DETECT))
    stem = path.stem
    silent = OUT / f"{stem}-silent.mp4"
    vw = cv2.VideoWriter(str(silent), cv2.VideoWriter_fourcc(*"mp4v"), fps, (w, h))
    tracks, rows, events = [], [], []
    next_beep, k, alert = 0.0, 0, (None, None)
    while True:
        ok, frame = cap.read()
        if not ok: break
        t = k / fps
        if k % step == 0:
            dets = detect(frame)
            used = set()
            for tr in tracks:
                best, bi = 0.3, None
                for i, (box, name, sc) in enumerate(dets):
                    if i in used: continue
                    v = iou(tr.box, box)
                    if v > best: best, bi = v, i
                if bi is None: tr.missed += 1
                else: used.add(bi); tr.update(dets[bi][0], t)
            for i, (box, name, sc) in enumerate(dets):
                if i not in used:
                    nt = Track(box, name, t); nt.cx0 = w / 2; tracks.append(nt)
            tracks = [tr for tr in tracks if tr.missed <= 3]
            for tr in tracks:
                on_course = bool(tr.ttc and tr.ttc < WARN and tr.in_path(w, h) and tr.missed == 0)
                tr.streak = tr.streak + 1 if on_course else 0
            danger = [tr for tr in tracks if tr.streak >= CONFIRM]
            top = min(danger, key=lambda x: x.ttc) if danger else None
            alert = (top.ttc, top.name) if top else (None, None)
            rows.append({"t": round(t, 2), "objects": len(tracks), "alert_ttc": round(top.ttc, 2) if top else "",
                         "alert_object": top.name if top else ""})
        # beeps: interval shrinks as contact gets closer
        ttc = alert[0]
        if ttc is not None and t >= next_beep:
            level = "danger" if ttc < DANGER else "warn"
            events.append((t, level))
            next_beep = t + max(0.12, 0.6 * ttc / WARN)
        # drawing
        for tr in tracks:
            if tr.missed: continue
            b = [int(v) for v in tr.box]
            hot = tr.streak >= CONFIRM
            col = (40, 40, 230) if hot and tr.ttc < DANGER else (40, 170, 240) if hot else (200, 200, 200)
            cv2.rectangle(frame, (b[0], b[1]), (b[2], b[3]), col, 3 if hot else 1)
            label = f"{tr.name}" + (f" {tr.ttc:.1f}s" if tr.ttc and tr.ttc < 15 else "")
            cv2.putText(frame, label, (b[0] + 4, max(20, b[1] - 8)), cv2.FONT_HERSHEY_SIMPLEX, 0.7, col, 2, cv2.LINE_AA)
        if ttc is not None:
            msg = ("STOP  " if ttc < DANGER else "") + f"{alert[1]} in {ttc:.1f} s"
            cv2.rectangle(frame, (0, 0), (w, 54), (20, 20, 20), -1)
            cv2.putText(frame, msg, (20, 38), cv2.FONT_HERSHEY_SIMPLEX, 1.1,
                        (60, 60, 255) if ttc < DANGER else (60, 190, 255), 2, cv2.LINE_AA)
        vw.write(frame); k += 1
    vw.release(); cap.release()
    if k == 0:
        raise ValueError("no frames")
    dur = k / fps
    wav = OUT / f"{stem}-beeps.wav"
    a = (beeps(events, dur) * 32767).astype(np.int16)
    with wave.open(str(wav), "wb") as f:
        f.setnchannels(1); f.setsampwidth(2); f.setframerate(44100); f.writeframes(a.tobytes())
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(silent), "-i", str(wav), "-map", "0:v", "-map", "1:a",
                    "-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "23", "-c:a", "aac", "-shortest",
                    str(OUT / f"{stem}-ttc.mp4")], check=True)
    silent.unlink(); wav.unlink()
    with open(OUT / f"{stem}.csv", "w", newline="") as f:
        wr = csv.DictWriter(f, fieldnames=list(rows[0].keys()) if rows else ["t"]); wr.writeheader(); wr.writerows(rows)
    first = next((r for r in rows if r["alert_ttc"] != ""), None)
    return {"clip": stem, "seconds": round(dur, 1), "beeps": len(events),
            "first_warning": f"{first['t']} s ({first['alert_object']}, {first['alert_ttc']} s to contact)" if first else "none",
            "danger_beeps": sum(1 for e in events if e[1] == "danger")}


if __name__ == "__main__":
    clips = sorted(CLIPS.glob("*.mp4")) + sorted(CLIPS.glob("*.mov"))
    results = []
    for c in clips:
        try:
            results.append(process(c))
        except Exception as e:  # one bad clip must not stop the others
            print(f"skipped {c.name}: {e}")
    md = ["# Kan motion prototype", "", f"Detector: SSDLite MobileNetV3 (COCO), {FPS_DETECT} detections a second. "
          f"Warn under {WARN} s to contact, 'Stop' under {DANGER} s, only for objects in the central walking path "
          f"and at least {int(MIN_H*100)}% of the frame tall, predicted to reach the user rather than pass by, "
          f"for {CONFIRM} detections in a row.", "",
          "| Clip | Length | First warning | Beeps | Urgent beeps |", "|---|---:|---|---:|---:|"]
    for r in results:
        md.append(f"| {r['clip']} | {r['seconds']} s | {r['first_warning']} | {r['beeps']} | {r['danger_beeps']} |")
    (OUT / "summary.md").write_text("\n".join(md) + "\n")
    print("\n".join(md))
