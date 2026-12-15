# Offline Full-Length Mocks on iPhone and iPad

Agreed design (2026-11-26). Same flow and server API as Android
([offline-mock-api.md](offline-mock-api.md)); only the device checks differ, because iOS
doesn't let apps read the airplane-mode switch, change Focus / Do Not Disturb, or lock
themselves on a student's own device.

## Checklist before Start (in order, each verified by the app)

1. **No internet:** Wi-Fi and mobile data off, or airplane mode on. Checked with
   `NWPathMonitor`: the path must be `unsatisfied` for every interface (Wi-Fi, cellular, wired,
   other). If the reason is `cellularDenied` (mobile data switched off for Neetora only, while
   other apps stay online), it does **not** count as offline.
2. **Guided Access on** (Settings → Accessibility → Guided Access, then triple-click the side or
   Home button). Checked with `UIAccessibility.isGuidedAccessEnabled`. The app can't start it.
3. **"I am ready to start"** → Start unlocks.

No Focus / Do Not Disturb step: Guided Access already hides Notification Center and other apps'
pop-ups, and the Focus-status permission is meant for messaging apps (App Store risk).

## During the exam

The same cover screen and 3-warning rule as Android (the next time after the third warning
submits the test; the timer keeps running). A warning is raised when:

| Event | How iOS reports it |
| --- | --- |
| The device goes online (Wi-Fi auto-join, hotspot) | `NWPathMonitor` path becomes `satisfied` |
| Guided Access is ended (triple-click + passcode) | `UIAccessibility.guidedAccessStatusDidChangeNotification` |
| Screen recording, AirPlay or mirroring is running | `UIScreen.isCaptured` / `capturedDidChangeNotification`: the paper is hidden until it stops |

Recorded for admins on proctored mocks: the events above, plus screenshots
(`userDidTakeScreenshotNotification`; iOS can't block them), leaving the app (scene goes to the
background), and restarts.

iPad: if the app's window isn't the full screen (Split View, Slide Over, Stage Manager), the
exam is covered with "Use Neetora in full screen" until it is. Apple is phasing out
`UIRequiresFullScreen`, so this check replaces it.

Status bar and home indicator hidden; iPhone locked to portrait.

## Shared with Android (no change)

- Paper without answer key; plain loading ring with a percentage.
- Exam clock: server time at download + time since boot. On iOS use `mach_continuous_time()`
  (keeps counting while asleep), and `sysctl kern.boottime` to spot restarts.
- Answers: AES-GCM (CryptoKit) with the key in the Keychain, files with
  `NSFileProtectionComplete`. Locked on submit.
- Silent upload on app open, on return to the app, and every 15 s while open; plus a
  `BGProcessingTask`, which iOS runs when it chooses. Never say "waiting for internet".
- 24-hour late rule, IST display, per-mock proctoring switch.

## Implementation

Flutter side: implement `DeviceGuard` (`lib/platform/device.dart`) for iOS with a Swift
`FlutterMethodChannel` in `ios/Runner/AppDelegate.swift`, adding `guidedAccess` and `captured`
to the status it returns; `ExamFocus.required` stays false on iOS. The instructions checklist
and the exam's warning logic pick the iOS steps when running on iOS.

Status (2026-12-15): the channel, the no-internet / Guided Access / screen-capture checks,
the iOS checklist and the cover screen are in. Not yet: the iPad full-screen check, recording
screenshots for admins, the `BGProcessingTask` upload, and Keychain/CryptoKit storage. Note that
iOS shifts `kern.boottime` when the clock is set by hand, which the app reads as a restart.

Needs a Mac with Xcode, an Apple Developer account, and a real iPhone and iPad to test.
Before shipping, confirm on devices which pop-ups, calls and alarms still appear during
Guided Access.

## Later: Neetora-owned iPads

On iPads that Neetora owns and manages (MDM, supervised), the app can lock itself with Autonomous
Single App Mode (`UIAccessibility.requestGuidedAccessSession`): no triple-click, and the student
can't exit. Only possible on managed devices, not students' own phones.
