# Daybook

A cleaner native companion for Arbor, with iPhone and Android apps using the same on-device portal reader.

## Download for Android

**[Download Daybook-Android.apk](https://github.com/KMThegamer2022/daybook/releases/latest/download/Daybook-Android.apk)**

1. Download the APK on your Android phone (Android 8 or later).
2. Open it and allow your browser/file manager to install it if Android asks.
3. Open Daybook → Connect Arbor, then sign in with **your own** school account.

This personal development build is configured for **Nova Hreod Academy**. Other Arbor schools require changes to the configured portal host and may need different readers. It contains no signed-in school account, password or school snapshot. It is not a Play Store release or an official Arbor app.

## Features

- Today, Week, Homework and Settings in the Calm cards design.
- Lesson times, rooms and teacher names read from Arbor.
- Due soon first; overdue assignments hidden unless enabled.
- Native assignment instructions, links and verified submission status.
- Automatic close and sync after verified login; private saved data for quick reopening.
- Optional homework reminders and detention alerts. Background execution is best effort, so immediate alerts are not guaranteed.

Android uses native views and Android back navigation, file selection and notification controls. iPhone uses SwiftUI. Both use an on-device WebView session with Arbor. The unofficial page integration may need updates when Arbor changes its site.

## Download for iPhone

**[Download Daybook-iOS-unsigned.ipa](https://github.com/KMThegamer2022/daybook/releases/latest/download/Daybook-iOS-unsigned.ipa)** — iOS 17 or later.

The IPA is **unsigned** and must be signed for the recipient's own device before it can be installed. It cannot be installed just by tapping its GitHub download link. For example, [AltStore Classic](https://faq.altstore.io/altstore-classic/your-altstore) supports importing IPA files and signing them using the recipient's Apple account; follow its official setup instructions. AltStore Classic is distinct from AltStore PAL.

The IPA contains no provisioning profile, signing certificate, registered device IDs or school session. It is not an App Store or TestFlight release. The [iPhone source](ios/) is also available for building/signing directly in Xcode with your own development team. It uses the same school configuration as Android.

## Source and building

- [Android project and build instructions](android/README.md)
- [iPhone project and build instructions](ios/README.md)
- [Verification and known limits](VALIDATION.md)

App sources, icons, fixtures and build wrappers are included. Local SDK settings, signing keys, real account data, personal device logs and live school screenshots are excluded.
