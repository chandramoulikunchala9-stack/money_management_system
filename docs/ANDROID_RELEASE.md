# Android release

The application ID is `com.moneymatters.money_matters`.

## Preview install

Use `ORG_GRADLE_PROJECT_moneyMattersPreview=true flutter build apk --debug --target-platform android-arm64` to build **Money Matters Preview** as `com.moneymatters.money_matters.preview`. The preview has a separate ledger, permissions, Android storage keys and OAuth client registration. Verify the package name in the output before installing. Preserve the original app if Android reports a signature mismatch. A user can export an encrypted backup and restore it in Preview. Restore replaces Preview's current ledger.

## Verify

1. Run `flutter pub get`, `flutter analyze`, and `flutter test`.
2. Build the ARM64 development APK with
   `flutter build apk --debug --target-platform android-arm64`.
3. Run `flutter test integration_test/app_flow_test.dart -d DEVICE_ID` on a
   connected Android target. Gradle recognizes the integration test entry
   point and installs it as `com.moneymatters.money_matters.integration`.
   The test uses an in-memory ledger. Check light and dark themes and large
   font sizes on the regular APK.
4. On a clean install, deny SMS and check manual entry. Grant permission after
   the disclosure in More → Import & sync → Bank SMS. Verify scanning, review,
   deduplication, new synthetic alert delivery, and catch-up after restart.
   Check app lock, Android file picking, and a backup round trip on-device.
5. Verify anonymized genuine bank alerts with consent before broad
   distribution. The checked-in examples are synthetic.

6. Follow the [import setup and device checks](IMPORTS.md) to verify Android
   notification access, Gmail consent and revocation, and bank statement
   previews. Check the app-signing fingerprint for the build being tested.

## Play Console declaration

Google lists SMS-based money management as a reviewable exception for
`READ_SMS` and `RECEIVE_SMS`. In the declaration, explain how the app builds
an offline ledger from bank alerts, requests permission after disclosure, and
discards OTPs and unrelated messages. Show disclosure, scanning, review, and
live import in the review video. Disclose optional provider data flows in the
Data safety form and publish the privacy policy with a publisher contact.

[Google Play SMS permissions guidance](https://support.google.com/googleplay/android-developer/answer/10208820)

## Production signing

Put upload signing details in the ignored `android/key.properties` file.
Supply `storeFile`, `storePassword`, `keyAlias`, and `keyPassword`.
`storeFile` can be absolute or relative to `android/`. Keep the keystore and
properties file out of version control. Use forward slashes in the properties
file for Windows paths.

Run `flutter build appbundle --release` for Play or
`flutter build apk --release` for a signed release APK. Release builds
without the signing configuration are unsigned. The debug APK uses Android's
development key.
