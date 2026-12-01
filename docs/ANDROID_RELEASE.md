# Android release

The application ID is `com.moneymatters.money_matters`.

## Verify

1. Run `flutter pub get`, `flutter analyze`, and `flutter test`.
2. Build the ARM64 development APK with
   `flutter build apk --debug --target-platform android-arm64`.
3. Run the integration test on a connected Android target. Set
   `ORG_GRADLE_PROJECT_moneyMattersIntegration=true` for that command so the
   test build installs as `com.moneymatters.money_matters.integration` and
   leaves the user's regular installation alone.

   ```powershell
   $env:ORG_GRADLE_PROJECT_moneyMattersIntegration = 'true'
   try { flutter test integration_test/app_flow_test.dart -d DEVICE_ID }
   finally { Remove-Item Env:ORG_GRADLE_PROJECT_moneyMattersIntegration }
   ```

   Check light and dark themes and large font sizes on the regular APK.
4. On a clean install, deny SMS and check manual entry. Grant permission after
   the disclosure in More → SMS intelligence. Verify scanning, review,
   deduplication, new synthetic alert delivery, and catch-up after restart.
   Check app lock, Android file picking, and a backup round trip on-device.
5. Verify anonymized genuine bank alerts with consent before broad
   distribution. The checked-in examples are synthetic.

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
properties file out of version control.

Run `flutter build appbundle --release` for Play or
`flutter build apk --release` for a signed release APK. Release builds
without the signing configuration are unsigned. The debug APK uses Android's
development key.
