# Kan reader

**Kan** is a free, offline reader for blind and low-vision people in Sri Lanka. It runs on cheap used Android phones and reads printed text aloud in Sinhala, Tamil and English.

*கண் (kaṇ) means eye in Tamil. කන් (kan) means ears in Sinhala. The phone looks, and you hear.*

Website: [kan.afflu.ca](https://kan.afflu.ca)

> **Status: Phase 0, an early test app.** It is for testing on spare phones, not for real users yet. The first public release reads **printed text only**: labels, letters, bills and signs. Reading money comes next, after its own testing. What has to be true before release: [docs/RELEASE_CHECKLIST.md](docs/RELEASE_CHECKLIST.md).

## How it works

The whole phone is one app, and one button does the main job.

| Button | What happens |
| --- | --- |
| **Volume up** | Beeps guide the aim (faster beeps when the picture is sharp). The phone takes the photo itself, reads the text and says it aloud. |
| **Volume down, short press** | Repeats the last reading. |
| **Volume down, hold** | Switches language: English, Sinhala, Tamil. |

The screen is only for sighted helpers and testers. Everything a user needs is spoken.

Everything happens on the phone. The app has **no internet permission**, so it cannot send photos or text anywhere. CI checks this on every Android build.

Android test builds 27 to 46 (2026-12-07) did ask for internet access, because a Google library added it. Kan itself sent nothing, but please replace those builds with a newer one.


## Free, always

Kan is free for everyone who uses it, forever: no price, no ads, no subscriptions, no in-app purchases, and no selling or collecting of data. Supporters and partners fund the work. This is a founding promise of the project, and the Apache 2.0 licence means anyone can keep the code free even if we cannot.

Privacy policy: [PRIVACY.md](PRIVACY.md)

## Phase 0: what this version tests

This build answers the questions in the [build plan](docs/PHASE0.md) before we hand phones to anyone:

1. **Reading:** how well Tesseract reads Sinhala, Tamil and English printed text from a cheap phone camera.
2. **Speed:** how long a read takes on old phones (the **Speed test** button runs 24 sample lines).
3. **Voices:** which used phones already have offline Sinhala and Tamil voices.
4. **Aiming:** whether simple sharpness beeps are enough to frame a label.
5. **Battery:** how much one read costs.

Each read adds a row of timings to a log file (no photos, no text), which a tester shares with the **Share log** button.

## Install a test build

1. On the test phone, open the [Releases page](../../releases) and download the newest `kan-reader-N.apk`.
2. Allow your browser to install unknown apps when Android asks.
3. Open Kan and allow the camera.

Test builds install as a separate app called **Kan test**, and each new one installs over the last. If you have a build from before 2026-12-27, delete it: it will not update.

## Build it yourself

GitHub builds a new APK on every push (see `.github/workflows/build.yml`). To build locally you need JDK 17 and the Android SDK:

```bash
gradle :app:assembleDebug     # Gradle 8.9 or newer
```

The APK lands in `app/build/outputs/apk/debug/`.

## Project layout

| Path | What it is |
| --- | --- |
| `app/src/main/java/ca/afflu/kan/MainActivity.kt` | Buttons, camera and the read flow |
| `Reader.kt` | Offline text reading with Tesseract 5 |
| `Speaker.kt` | Speech through the phone's text-to-speech |
| `Aimer.kt` | Aiming by sound |
| `Lang.kt` | The three languages and every spoken phrase |
| `Bench.kt` | The speed and accuracy test |
| `PhaseLog.kt` | Phase 0 measurements |
| `app/src/main/assets/tessdata` | Tesseract "fast" models: `sin`, `tam`, `eng` |

## Safety rules

People will use Kan for medicine and bills, so a wrong answer can cost someone money or harm their health. The rules in [SAFETY.md](SAFETY.md) are part of the product. Please read them before changing how results are spoken.

## Help wanted

- **Native speakers:** check the Sinhala and Tamil phrases in [docs/TRANSLATIONS.md](docs/TRANSLATIONS.md).
- **Android developers:** see [CONTRIBUTING.md](CONTRIBUTING.md).
- **Testers:** follow [docs/TESTERS.md](docs/TESTERS.md). It takes about 45 minutes.
- **Photos from Sri Lanka:** photos of real labels, signs and bills (with permission) for the Phase 0 test set.

## Built with

- [Tesseract](https://github.com/tesseract-ocr/tesseract) (Apache-2.0) reads Sinhala and Tamil; English uses the phone's own reader (Apple Vision, Google ML Kit).
- [Dilu](https://huggingface.co/chaturadilan/dilu-tts) (MIT), an open Sinhala voice by Dilexus, speaks Sinhala on phones that have no Sinhala voice of their own.
- [sherpa-onnx](https://github.com/k2-fsa/sherpa-onnx) (Apache-2.0) runs that voice offline, with [eSpeak NG](https://github.com/espeak-ng/espeak-ng) (GPL-3.0) for pronunciation.

## License

Apache License 2.0. See [LICENSE](LICENSE) and [NOTICE](NOTICE).

"Kan" and the Kan mascot are the project's name and logo. You are welcome to use and change the code, but please give your version its own name, so people can tell which apps follow the safety rules.
