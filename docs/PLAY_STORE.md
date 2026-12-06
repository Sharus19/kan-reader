# Publishing Kan on Google Play

Kan is free, always: no price, no ads, no in-app purchases.

Store text and graphics live in `fastlane/metadata/android/` (English `en-US`, Sinhala `si-LK`, Tamil `ta-IN`). The same folder works for F-Droid.
The Sinhala and Tamil text needs a check by a native speaker before it goes live.

## Order of work

1. Finish the Phase 0 phone test.
2. Create a Google Play developer account (one-time US$25). A personal account is fine.
3. Create the upload key (below) and add it to GitHub. CI then builds a signed `.aab` with every push.
4. Create the app in Play Console and fill in the forms using the answers below.
5. Upload the `.aab` to **Closed testing**. Invite at least 12 testers (family, friends, testers from a blind association), and keep them opted in for 14 days in a row. New personal accounts must do this before they can publish.
6. Apply for production access, then release to everyone, Sri Lanka first.

## Upload key

Play signs the final app with its own key (Play App Signing). We only need an upload key, which can be reset through Play support if it is ever lost.

On a computer with Java installed:

```
keytool -genkeypair -v -keystore kan-upload.jks -alias kan-upload -keyalg RSA -keysize 4096 -validity 10000
base64 -w0 kan-upload.jks > kan-upload.b64     # on macOS: base64 -i kan-upload.jks -o kan-upload.b64
```

In GitHub: kan-reader, Settings, Secrets and variables, Actions, New repository secret. Add:

| Secret | Value |
|---|---|
| `KAN_KEYSTORE_B64` | contents of `kan-upload.b64` |
| `KAN_KEYSTORE_PASSWORD` | the keystore password you chose |
| `KAN_KEY_ALIAS` | `kan-upload` |
| `KAN_KEY_PASSWORD` | the key password you chose |

Keep `kan-upload.jks` and the passwords in a password manager. Never commit them.

## Play Console answers

**Main store listing**
- App name, short and full description: from `fastlane/metadata/android/<language>/`
- App icon: `en-US/images/icon.png` (512 x 512)
- Feature graphic: `en-US/images/featureGraphic.png` (1024 x 500)
- Phone screenshots (at least 2): take them on the test phone. Suggested: the ready screen, a label being read, and the "not sure" screen.
- Category: Tools. Tags: accessibility, reader.
- Contact email: kan@afflu.ca (an alias on the afflu.ca domain). Website: https://kan.afflu.ca
- Privacy policy URL: https://kan.afflu.ca/privacy.html

**App content**
- Privacy policy: the URL above.
- Ads: No, the app contains no ads.
- App access: All functionality is available without special access (no login).
- Content rating questionnaire: category "Utility, productivity, communication or other". Answer No to all content questions. No user-generated content, no sharing of location, no purchases.
- Target audience: 13 and over. (Choosing under 13 brings in the Families policy, which Kan does not need.)
- News app: No.
- Data safety:
  - Does the app collect or share user data? **No.**
  - The app has no internet permission. Camera images are processed on the device and never stored or sent.
  - The test log stays on the device and is shared only when the user taps "Share log". Data the user shares on their own, through the Android share sheet, is not collection.
- Government app: No. Financial features: None. Health app: No (it reads text; it gives no medical advice).

**Pricing and distribution**
- Free. (Once an app is free on Play it cannot be changed to paid, which matches our promise.)
- Countries: Sri Lanka first. Add India, Canada, the UK and others later for the diaspora.
- Contains ads: No.

## Technical requirements already met
- Target API level 36 (Android 16), as Play requires for new apps from 2026-08-31.
- Minimum Android 7 (API 24), for old donated phones.
- Only one permission: camera.
- Edge-to-edge layout handled for Android 16.
