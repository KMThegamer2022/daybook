# Verification

Android builds and passes lint using JDK 17, Gradle 8.13, Android Gradle Plugin 8.13.0 and compileSdk 36. Android 8+ is supported. Android verification includes 21 JVM core checks, 42 DOM fixtures and 20 device instrumentation checks (83 total). The debug-only instrumentation runner tests identity guards, duplicate homework, cleared-account protection, URL validation and preview isolation.

The app was installed and tested using ADB and scrcpy on a physical Android 12 phone. Actual login handoff, native homework/instructions, five-day calendars for two weeks, rooms, teachers, overdue visibility and restart cache were verified. A native vector location pin was verified on device. No real homework was submitted during Android testing.

The iPhone app builds for iOS 17+ and was tested on a physical iPhone. Homework, timetable, teachers, saved data, login handoff and one user-authorized submission/readback were verified. Core and DOM tests are included with the source.

Notifications and background detention discovery have not been verified end to end. Operating-system scheduling, expired login and network restrictions can delay or prevent checks. Detention detection requires event titles containing “detention” and events in successfully synced weeks. Monday–Friday is covered; weekend events require original Arbor. Missing or unreadable data must not be treated as proof there is no schoolwork.

This initial APK is development signed. Future updates must use the same signing identity to update an existing installation without reinstalling. Signing keys are not in this repository. Friend installations start with an empty on-device session and require their own login.

The downloadable iPhone IPA is packaged from a Release arm64 iPhoneOS build with code signing disabled. Its ZIP structure, Info.plist, executable architecture and absence of provisioning profiles/signing-account material are checked before upload. The iPhone source was tested in a development-signed build; this unsigned release archive has not been installed through a recipient's signing tool. Each recipient must sign it for their own device.
