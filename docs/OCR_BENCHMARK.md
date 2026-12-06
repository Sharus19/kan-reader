# OCR benchmark results, 2026-12-06

Run: https://github.com/Sharus19/kan-reader/actions/runs/47668497426 (90 synthetic lines, 6 blank pictures).

| Reader | Sinhala CER | Tamil CER | English CER | Wrong but spoken (of 90) | Blank pictures spoken (of 6) | s/line (CI CPU) |
|---|---:|---:|---:|---:|---:|---:|
| Tesseract fast + 60% gate | 2 to 23% | 0 to 13% | 0 to 13% | 7 | 0 | 0.03 to 0.09 |
| Qwen3.5-0.8B | 117 to 152% | 17 to 36% | 0% | 53 | 4 | 3 to 6 |
| Qwen3.5-2B | 104 to 121% | 14 to 19% | 1% | 49 | 4 | 7 to 11 |

Decision: Tesseract stays the reader. Qwen3.5 small models cannot read Sinhala (0 of 30 lines right; they write unrelated Sinhala sentences), are weaker than Tesseract on Tamil, and invent text on blank pictures with no way to tell. Revisit for English-only scene description, or if a Sinhala fine-tune appears.

Next: cut Tesseract's 7 wrong-but-spoken lines (mostly Sinhala and hard pictures), for example by raising the gate or requiring two matching reads.
