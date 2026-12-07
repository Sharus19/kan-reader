"""Sinhala voice samples: Dilu (Piper, MIT) vs eSpeak NG, on Kan's own sentences.
Writes voice/out/<voice>_<line>.wav and one combined mp3 per voice."""
import json, pathlib, subprocess, wave
import numpy as np

ROOT = pathlib.Path(__file__).parent
OUT = ROOT / "out"; OUT.mkdir(exist_ok=True)
lines = json.load(open(ROOT / "sinhala_lines.json"))

# Dilu (Piper)
from huggingface_hub import hf_hub_download
onnx = hf_hub_download("chaturadilan/dilu-tts", "onnx/si_LK-dilu-medium.onnx")
cfg = hf_hub_download("chaturadilan/dilu-tts", "onnx/si_LK-dilu-medium.onnx.json")
for k, t in lines.items():
    subprocess.run(["piper", "--model", onnx, "--config", cfg, "--output_file", str(OUT / f"dilu_{k}.wav")],
                   input=t, text=True, check=True)

# eSpeak NG: the basic robotic voice many screen readers fall back on (for comparison)
for k, t in lines.items():
    subprocess.run(["espeak-ng", "-v", "si", "-s", "150", "-w", str(OUT / f"espeak_{k}.wav"), t], check=True)

# One file per voice, with a short gap between sentences
for v in ["dilu", "espeak"]:
    lst = OUT / f"{v}_list.txt"
    gap = OUT / "gap.wav"
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "lavfi", "-i", "anullsrc=r=22050:cl=mono", "-t", "0.8", str(gap)], check=True)
    with open(lst, "w") as f:
        for k in lines:
            f.write(f"file '{(OUT / f'{v}_{k}.wav').resolve()}'\nfile '{gap.resolve()}'\n")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "concat", "-safe", "0", "-i", str(lst),
                    "-ar", "22050", "-ac", "1", "-b:a", "96k", str(OUT / f"Sinhala voice - {v}.mp3")], check=True)
print("done")
