# Kan on iPhone

Native SwiftUI app in `ios/`, with the same engine (Tesseract, same Sinhala, Tamil and English models), the same two-read safety rule and the same test log as the Android app. Free, offline, no account.

- Volume up reads. Volume down repeats. Hold volume down to switch language. The Action button and Camera Control act like volume down. (Apple's AVCaptureEventInteraction, iOS 17.2 or later. It works while Kan is open with the camera running.)
- On-screen Read and Language buttons for VoiceOver users.
- Every push builds the app on GitHub's Mac machines and runs the reading test on an iPhone simulator. Results appear on the "iOS app" run page. No Mac needed.

## Getting test builds on your iPhone (TestFlight)

One-time setup in App Store Connect (https://appstoreconnect.apple.com):

1. **Create the app.** Apps, +, New App. Platform iOS, name "Kan: Talking Reader", primary language English, bundle ID `ca.afflu.kan` (register it under Certificates, Identifiers & Profiles first if it is not listed), SKU `kan-reader`.
2. **Create an API key.** Users and Access, Integrations, App Store Connect API, Team Keys, +. Name "Kan GitHub", access **App Manager**. Download the `.p8` file (only possible once) and note the Key ID and Issuer ID.
3. **Find your Team ID.** developer.apple.com, Account, Membership details.

Then in GitHub: kan-reader, Settings, Secrets and variables, Actions, New repository secret:

| Secret | Value |
|---|---|
| `ASC_KEY_ID` | the Key ID |
| `ASC_ISSUER_ID` | the Issuer ID |
| `ASC_KEY_P8` | the full contents of the `.p8` file, including the BEGIN and END lines |
| `APPLE_TEAM_ID` | your Team ID |

After that, every push to `main` that touches the iOS app uploads a build to TestFlight. In App Store Connect, TestFlight, add yourself (and up to 100 internal testers) and install with the TestFlight app on the iPhone. The first build may ask for export compliance: Kan uses no encryption (already declared in Info.plist).

## App Store listing later

Reuse the Play Store text (`fastlane/metadata/android/`), the privacy policy at https://kan.afflu.ca/privacy.html, and answer App Privacy as "Data Not Collected". Price: free.
