# Daybook — personal Arbor companion for iPhone

A native SwiftUI app for iOS 17 or later. Today, Week, Homework and Settings are native screens. Arbor login and original assignments use Apple's WKWebView. There is no custom server, analytics or stored password field.

## IPA download

An [unsigned iPhone IPA](https://github.com/KMThegamer2022/daybook/releases/latest/download/Daybook-iOS-unsigned.ipa) is available in GitHub Releases. It requires signing for your own device, for example through [AltStore Classic](https://faq.altstore.io/altstore-classic/your-altstore). Downloading alone does not install it. No personal provisioning profile or signed-in session is included.

## Build and put it on your iPhone

1. Open **ArborCompanion.xcodeproj** in Xcode on your Mac.
2. Connect and unlock your iPhone. Select **ArborCompanion** as the scheme and your iPhone as the run destination. Install any iOS platform/device support components Xcode requests.
3. Select the project, then the **ArborCompanion** target → **Signing & Capabilities**. Choose your Apple development team and enable automatic signing. If the bundle identifier is unavailable, replace `app.personal.daybook` with a unique identifier. The background task identifier in Info.plist is independent and can stay as supplied.
4. Press **Run** (⌘R). Follow any device trust or Developer Mode prompts on your phone.
5. Open Daybook, tap **Connect Arbor**, sign in on the real Arbor page. Once the authenticated dashboard is verified, login closes and sync starts automatically.

This package contains source, not a signed App Store/TestFlight release. No third-party libraries are needed to build the app. The asset catalog is retained as icon source; the project uses bundled PNG icons so an unsigned device build can run without an installed simulator runtime.

## Try the design first

Tap **Explore the design preview** on the welcome screen. It uses fictional schoolwork, rooms and an explicitly labelled example detention. It never saves those examples to your real snapshot or sends notifications. Exit preview to return to your saved account. Light/dark mode follows the device.

## What is implemented

- Next/current lesson card, today's agenda and deadline cards. Lesson teacher names are read from Arbor's lesson-specific Staff field and shown on Today and Week.
- Selected-day weekly agenda and week navigation.
- Homework shows Due soon first, then Upcoming. Overdue is hidden by default and appears last when Show overdue is enabled. Submitted assignments and subject filtering are supported.
- DOM readers for the school's dashboard, all three assignment lists and five-day calendar. Collapsed assignment rows are included.
- Persistent WebKit session, explicit re-login on session expiration, protected atomic local snapshots and per-source/per-week refresh dates.
- Native assignment instructions and links. Mark as submitted updates real Arbor only after fresh account/assignment checks and verified status readback. Ambiguous assignments, uploads and special actions use More options in Arbor. Submitted work cannot be unticked unless Arbor offers an undo.
- Optional 6 pm reminders the day before homework is due.
- Detention cards, alerts for newly discovered upcoming detentions after an initial baseline sync, and reminders 30 minutes before already-synced detentions.
- Best-effort iOS background refresh when detention alerts are enabled. The first sync establishes a baseline and does not announce every existing detention as newly added.
- Sign-out cancels tracked work and clears session, saved account data and reminders.

## Practical limits and device checks

The unsigned iPhone target compiles, and parser/date/alert-planning tests pass. The native fictional preview was opened on the Mac through Mac Catalyst. **Login, live homework/timetable sync, rooms, native instructions, one authorised Geography submission with original-Arbor readback, automatic login dismissal/sync, overdue filtering and saved-data reload were verified on the connected iPhone. Notification delivery and background checks remain unverified end to end.** The existing signed-in Chrome portal was inspected to establish its actual routes and markup; no Chrome session or password is copied into this app.

Arbor's pages are an unofficial integration surface and may change. When a page cannot be read reliably, Daybook reports an error and keeps the last successful data. It deliberately rejects an empty calendar shell unless the page explicitly confirms no events; some genuinely empty weeks may consequently remain unsynced until the adapter is adjusted. Do not interpret an unsynced week as no lessons.

The calendar adapter reads Monday–Friday, using the five-day grid where available or accumulating five explicitly dated phone day views. Weekend events should be checked in the original portal. Default sync reads this week and next week, plus a selected week if different, within twelve weeks of the portal's starting week. Room labels are extracted from the phone calendar when its time labels include a Location field. Teacher names are loaded from each lesson's own Staff field when available; missing details are left blank. The preview's room labels are fictional examples.

Detections currently recognise calendar event titles containing “detention” (case-insensitive). School-specific names without that word need an adapter update. Unscheduled detentions, hidden events and events outside successfully synced weeks cannot be detected.

Background refresh is controlled by iOS, can be delayed or suspended and is not continuous polling. WebKit page execution in the background is also best effort. Force-quitting the app, expired login, disabled Background App Refresh, network failure or power restrictions can prevent checks. There is no server push notification integration, and immediate new-detention alerts are not guaranteed. Open Daybook to refresh directly. Local reminders for already-synced events can fire without another network check.

## Verify from the command line

Use the selected Xcode developer directory, or set `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer` before these commands if command-line tools are selected globally.

```sh
# iPhone device build; signing intentionally omitted for this check.
xcodebuild -project ArborCompanion.xcodeproj -target ArborCompanion \
  -configuration Debug -sdk iphoneos CODE_SIGNING_ALLOWED=NO build

# Foundation-only date and detention planner checks (on Mac).
xcrun swiftc ArborCompanion/Core.swift Tests/CoreTests.swift -o /tmp/daybook-core-tests
/tmp/daybook-core-tests

# DOM fixture checks; jsdom is only a test dependency, never an app dependency.
cd Tests
npm ci
npm test
```

See `docs/Validation.md` for the build and review results.
