"""Sinhala voice samples: Dilu (Piper, MIT) vs Meta MMS (CC-BY-NC), on Kan's own sentences.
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

# Meta MMS
import torch
from transformers import VitsModel, AutoTokenizer
tok = AutoTokenizer.from_pretrained("facebook/mms-tts-sin")
model = VitsModel.from_pretrained("facebook/mms-tts-sin")
for k, t in lines.items():
    with torch.no_grad():
        wav = model(**tok(t, return_tensors="pt")).waveform[0].numpy()
    pcm = (np.clip(wav, -1, 1) * 32767).astype(np.int16)
    with wave.open(str(OUT / f"mms_{k}.wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(model.config.sampling_rate); w.writeframes(pcm.tobytes())

# One file per voice, with a short gap between sentences
for v in ["dilu", "mms"]:
    lst = OUT / f"{v}_list.txt"
    gap = OUT / "gap.wav"
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "lavfi", "-i", "anullsrc=r=22050:cl=mono", "-t", "0.8", str(gap)], check=True)
    with open(lst, "w") as f:
        for k in lines:
            f.write(f"file '{(OUT / f'{v}_{k}.wav').resolve()}'\nfile '{gap.resolve()}'\n")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "concat", "-safe", "0", "-i", str(lst),
                    "-ar", "22050", "-ac", "1", "-b:a", "96k", str(OUT / f"Sinhala voice - {v}.mp3")], check=True)
print("done")
