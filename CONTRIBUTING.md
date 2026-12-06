# Contributing to Kan

Thank you for helping. Kan is built by volunteers for blind and low-vision people in Sri Lanka.

## Ground rules

- Read [SAFETY.md](SAFETY.md) first. Changes to how results are spoken must keep every rule.
- Keep it cheap and offline. Kan runs on used phones from about 2019 with 2 to 3 GB of memory and no data plan. No cloud services, no accounts, no ads, no tracking.
- Keep it simple for the user: one button to read. New features must not add steps to reading.
- Open source only. New dependencies need a licence compatible with Apache 2.0, and model weights need a licence that allows free redistribution.

## What we need most

1. **Sinhala and Tamil speakers:** check [docs/TRANSLATIONS.md](docs/TRANSLATIONS.md).
2. **Testers with a spare Android phone:** run [docs/PHASE0.md](docs/PHASE0.md) and share the log.
3. **Android developers:**
   - Bundle offline Sinhala, Tamil and English voices (Piper models through sherpa-onnx).
   - A small on-device model for Sri Lankan notes and coins (Phase 1).
   - Better aiming hints ("move left", "move closer") from a text-finding model.

## How to send a change

1. Open an issue describing the problem or idea.
2. Fork the repository, make the change on a branch, and open a pull request.
3. GitHub builds an APK for every pull request. Test it on a real phone and say which model in the pull request.
