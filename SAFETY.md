# Safety rules

People will trust what Kan says about their money and their medicine. These rules come before features, speed and convenience. A change that weakens one needs a written reason and a test.

## 1. Never guess. Say "not sure".

- If the reading is unclear (low confidence, blur, nothing found), Kan says **"Not sure. Move a little closer and try again."** It does not read out a best guess.
- The confidence threshold lives in `MainActivity.MIN_CONFIDENCE`. Phase 0 tunes it with real photos. It may only go down with test results that show it is still safe.

Text is read twice: the photo as taken, then the same photo at another size. Kan reads aloud only the lines that both readings saw the same way, and only when the reader is confident enough (Tesseract at least 80%; ML Kit, used for English on Android, at least 65%, because it scores clear text lower). If any line was left out, Kan says **"Some of the text was not clear"** after the reading, and again on repeat, because the missing line could be a dose. On the benchmark this took wrongly spoken lines from 7 of 90 to 0, while still reading 70 of 90 (docs/OCR_BENCHMARK.md).

## 2. Money is spoken only after two matching reads.

When money recognition arrives (Phase 1), Kan says an amount only when two separate photos agree. If they disagree, it says "not sure". It never says an amount for a note it has not been trained on.

## 3. Medicine and numbers are read exactly as printed.

- Kan reads labels line by line, as printed. It never summarises, explains or converts a dose.
- If a number is unclear, Kan says so rather than reading a digit it is unsure of.
- Kan never gives medical advice.

## 4. Nothing leaves the phone.

- The app has no internet permission. ML Kit asks for one, so the manifest removes it, along with ML Kit's usage reporting. CI checks every build (`scripts/check-permissions.sh`).
- Logs hold timings and counts only: no photos and no recognised text.
- A tester shares a log only by pressing **Share log** themselves.

## 5. Everything a user needs is spoken.

- Every state change (ready, reading, result, not sure, language) is spoken.
- If the phone has no voice for the chosen language, Kan says so in English instead of staying silent.

## 6. Tested before it reaches users.

No build goes to a blind user until it has passed the Phase 0 checks in [docs/PHASE0.md](docs/PHASE0.md) on that phone model.
