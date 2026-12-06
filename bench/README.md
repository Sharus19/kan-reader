# OCR benchmark

Compares the readers Kan could use on our Sinhala, Tamil and English test lines.

- **tesseract**: the fast models the app ships, with the app's rule of staying quiet below 60% confidence.
- **qwen-0.8b / qwen-2b**: Qwen3.5 small vision models (Apache 2.0), asked to copy the text exactly.

It also shows each reader pictures with no text. A safe reader says nothing.
The key column is **Wrong but spoken**: lines Kan would read aloud with a mistake in them.

`testset/` holds 90 rendered lines (10 per language at clean, mild and hard quality) with `truth.json`.
They are synthetic. Real photos of labels and notes come next.

Run it on GitHub: Actions, "OCR benchmark", Run workflow. The table appears on the run page.
Run it locally: `python bench/compare.py --readers tesseract` (needs `tesseract` installed).
Speeds are from a CI runner's CPU, not a phone.
