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

## iPhone

The [iPhone source](ios/) can be built and signed in Xcode with your own Apple development team. An APK only works on Android; there is no directly installable iPhone release in this repository.

## Source and building

- [Android project and build instructions](android/README.md)
- [iPhone project and build instructions](ios/README.md)
- [Verification and known limits](VALIDATION.md)

App sources, icons, fixtures and build wrappers are included. Local SDK settings, signing keys, real account data, personal device logs and live school screenshots are excluded.
