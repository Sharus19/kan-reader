"""Turn the Dilu Piper voice (MIT, chaturadilan/dilu-tts) into a sherpa-onnx voice pack:
voice/pack/si/{model.onnx, tokens.txt, espeak-ng-data/}. Then speak a test sentence with sherpa-onnx."""
import json, pathlib, shutil, sys
import onnx
from huggingface_hub import hf_hub_download

PACK = pathlib.Path(__file__).parent / "pack" / "si"
PACK.mkdir(parents=True, exist_ok=True)
onnx_path = hf_hub_download("chaturadilan/dilu-tts", "onnx/si_LK-dilu-medium.onnx")
cfg = json.load(open(hf_hub_download("chaturadilan/dilu-tts", "onnx/si_LK-dilu-medium.onnx.json")))
print("espeak voice:", cfg["espeak"]["voice"], "sample rate:", cfg["audio"]["sample_rate"])

with open(PACK / "tokens.txt", "w", encoding="utf-8") as f:
    for sym, ids in cfg["phoneme_id_map"].items():
        f.write(f"{sym} {ids[0]}\n")

model = onnx.load(onnx_path)
while len(model.metadata_props):
    model.metadata_props.pop()
for k, v in {"model_type": "vits", "comment": "piper", "language": "Sinhala",
             "voice": cfg["espeak"]["voice"], "has_espeak": 1,
             "n_speakers": cfg.get("num_speakers", 1), "sample_rate": cfg["audio"]["sample_rate"]}.items():
    m = model.metadata_props.add(); m.key = k; m.value = str(v)
onnx.save(model, str(PACK / "model.onnx"))

# Test: speak with sherpa-onnx itself (the same engine the apps use)
import sherpa_onnx, soundfile as sf
tts = sherpa_onnx.OfflineTts(sherpa_onnx.OfflineTtsConfig(model=sherpa_onnx.OfflineTtsModelConfig(
    vits=sherpa_onnx.OfflineTtsVitsModelConfig(model=str(PACK / "model.onnx"), tokens=str(PACK / "tokens.txt"),
                                               data_dir=str(PACK / "espeak-ng-data")),
    num_threads=2, debug=True)))
import os
print("si files in espeak data:", [f for f in os.listdir(PACK / "espeak-ng-data") if f.startswith("si")])
print("tokens:", sum(1 for _ in open(PACK / "tokens.txt", encoding="utf-8")), "lines; first:", open(PACK / "tokens.txt", encoding="utf-8").read()[:80].replace("\n", " | "))
for text in ["Hello, this is a test.", "විශ්වාස නැත. ටිකක් ළං වී නැවත උත්සාහ කරන්න."]:
    audio = tts.generate(text, sid=0, speed=1.0)
    print(repr(text[:20]), "->", len(audio.samples), "samples at", audio.sample_rate)
assert len(audio.samples) > audio.sample_rate * 0.5, "voice produced no audio"
sf.write(str(PACK.parent / "test-sherpa.wav"), audio.samples, audio.sample_rate)
print("ok", len(audio.samples) / audio.sample_rate, "s")
