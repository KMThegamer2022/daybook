# Daybook for Android

Native Android companion for Nova Hreod Academy's Arbor portal, matching the iPhone app's Calm cards design. Android 8.0 or later. No custom server or runtime third-party libraries.

## Install

Download `Daybook-Android.apk` from the [latest release](https://github.com/KMThegamer2022/daybook/releases/latest), then install it on your Android phone, or use `adb install -r Daybook-Android.apk`. Open Daybook and tap Connect Arbor. Sign in on the real Arbor page; after a verified authenticated dashboard, Daybook closes login and syncs automatically. Credentials and cookies are never extracted. This is a development-signed personal build, not a Play Store release. Keep the same signing identity for future updates if you want to preserve app data.

## Included

- Native Today, Week, Homework, Settings and assignment instruction screens.
- Calm cards colours, spacing, rounded cards, Up next card and pill navigation; follows Android dark/light appearance and back navigation.
- Real Arbor homework, submitted view, subject filter and submission status. Due soon first, Upcoming next; Overdue hidden by default and shown last when enabled.
- Real Monday–Friday lesson dates, times, rooms and per-lesson Staff names. This week and next week sync by default; week navigation supports dates within twelve weeks.
- Native assignment instructions and links. Mark as submitted checks the account and exact assignment and changes the tick only after Arbor readback. No automatic retry of writes or fabricated undo. Ambiguous tasks, attachments and special actions use More options in Arbor, with Android file selection.
- Fresh saved data opens immediately; automatic refresh runs when homework is older than 15 minutes or the current week is missing. Manual sync remains available.
- Private saved snapshot and persistent on-device Arbor session; no app backup, analytics or password store. Sign out clears the snapshot, reminders, cookies and WebView cache/history.
- Opt-in homework reminders and detention alerts/reminders. New-event alerts require a prior successful calendar baseline. Android background jobs check roughly every 30 minutes when allowed; the OS may delay or stop them. Notifications and reminders can arrive late. Names without “detention”, hidden events and unsynced weeks cannot be detected. Weekend events require original Arbor.

## Build

Open the project in Android Studio, select an installed Android SDK (compileSdk 36), then run the app target. The Gradle wrapper pins Gradle 8.13 and Android Gradle Plugin 8.13.0; use JDK 17. Android Studio generates your machine's local.properties.

```sh
./gradlew assembleDebug lintDebug
adb install -r app/build/outputs/apk/debug/app-debug.apk
adb shell am start -n app.personal.daybook/.MainActivity
scrcpy --no-audio --window-title='Daybook Android test'
```

For a cloud-synced source directory, set `DAYBOOK_BUILD_DIR` to a local temporary directory and use `--project-cache-dir` outside the synced folder to avoid duplicate generated files.

```sh
javac -d /tmp/daybook-checks app/src/main/java/app/personal/daybook/Core.java tests/CoreChecks.java
java -cp /tmp/daybook-checks app.personal.daybook.CoreChecks
# Debug APK only: identity/cache regressions on the attached device.
adb shell am instrument -w app.personal.daybook/.DeviceChecks
```

PortalReader.js is shared with the iPhone source. Run its fixture suite with `cd tests && npm install && npm test`; jsdom is only a development test dependency. See docs/Validation.md for the actual scope of device verification.
