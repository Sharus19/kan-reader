# OCR benchmark results, 2026-12-06

Run: https://github.com/Sharus19/kan-reader/actions/runs/47668497426 (90 synthetic lines, 6 blank pictures).

| Reader | Sinhala CER | Tamil CER | English CER | Wrong but spoken (of 90) | Blank pictures spoken (of 6) | s/line (CI CPU) |
|---|---:|---:|---:|---:|---:|---:|
| Tesseract fast + 60% gate | 2 to 23% | 0 to 13% | 0 to 13% | 7 | 0 | 0.03 to 0.09 |
| Qwen3.5-0.8B | 117 to 152% | 17 to 36% | 0% | 53 | 4 | 3 to 6 |
| Qwen3.5-2B | 104 to 121% | 14 to 19% | 1% | 49 | 4 | 7 to 11 |

Decision: Tesseract stays the reader. Qwen3.5 small models cannot read Sinhala (0 of 30 lines right; they write unrelated Sinhala sentences), are weaker than Tesseract on Tamil, and invent text on blank pictures with no way to tell. Revisit for English-only scene description, or if a Sinhala fine-tune appears.

## Stricter speaking rule (same day)

Tesseract's 7 wrong-but-spoken lines were tested against stricter rules (90 lines, after tidying stray marks like `_` `|` `..` and joining ඔ + ෟ into ඖ):

| Rule | Read aloud correctly | Read aloud wrongly |
|---|---:|---:|
| Confidence at least 60 (old) | 76 | 7 |
| Confidence at least 80 | 74 | 0 |
| Two reads match, both at least 60 | 71 | 2 |
| **Confidence at least 80 and a second read at another size matches (chosen)** | **70** | **0** |
| Confidence at least 85 | 66 | 0 |

Chosen: 80% plus a matching second read. It costs a few lines that Kan now calls "not sure", and roughly doubles reading time, in exchange for a second, independent check. Synthetic lines are easier than real photos, so Phase 0 logs both confidences and whether the reads matched (`confidence2`, `reads_match`) to tune this on real labels.

