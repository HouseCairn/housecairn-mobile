# 0020. The optional lock of the app, and the recovery code step

- Status: proposed (lot 8)
- Date: 2026-12-10

## Context

The threat model (section "Lost or stolen phone") says the app adds neither a lock nor an
encryption of its own in v1, and that an optional lock may come in lot 8
([ADR 0002](0002-local-storage-and-migrations.md)). The plan (lot 8) also asks for the recovery
code step in the onboarding of the family sync, and an in-app explanation of what the relay can
see.

## Decision

**An optional lock, off by default**, in More ("App lock"). The app has **no code of its own**:
it asks the system, which checks a fingerprint, a face or the code of the phone.

- **The package `local_auth` 3.0.2** (flutter.dev, BSD-3-Clause, with `local_auth_android`,
  `local_auth_darwin`, `local_auth_windows` and `local_auth_platform_interface`, all
  BSD-3-Clause, checked by `tool/check_licenses.dart`). Face ID or Touch ID or the passcode on
  iOS, `BiometricPrompt` on Android (biometrics or the screen lock). On Android it needs only
  `androidx.biometric`, `androidx.core` and `androidx.fragment`: **no Google Play services**, so
  the `foss` build stays clean (the CI check "no Google" proves it). `MainActivity` becomes a
  `FlutterFragmentActivity`, which the prompt requires. iOS asks for `NSFaceIDUsageDescription`.
  The README of `local_auth_android` 2.3.2 also requires a `LaunchTheme` that inherits from
  `Theme.AppCompat` (the prompt crashes on Android 8 and before otherwise), and the app supports
  Android 7 (minSdk 24). The two themes of the app (`LaunchTheme` and `NormalTheme`, in
  `values` and `values-night`) therefore inherit from `Theme.AppCompat.Light.NoActionBar` and
  `Theme.AppCompat.NoActionBar` (no title bar, as before), `android:colorBackground` is set to
  white and black as the platform themes they replace had it, so the launch screen does not
  change, the status bar stays black and the navigation bar keeps the color of those themes
  by API level (black up to API 33, `navigation_bar_default` from API 34, through the color
  resource `system_navigation_bar`), `android:windowDrawsSystemBarBackgrounds` stays false as
  they had it (`Theme.Material` sets it to true), and `androidx.appcompat` 1.7.1 is declared in
  the app (no Google code: the CI check "no Google" still applies).
- **Where it is kept**: in the secure store (`Store`, key `app_lock`: on or off, the delay), not
  in the database. A backup or a move to another phone carries the database and never the secure
  store ([threat model](../threat-model.md)): a lock turned on on one phone must not arrive on
  another that may not be able to open it. A phone that updates from a build without the lock
  holds no such key, which reads as off: no migration.
- **When it asks**: at the opening of the app when it is on, and when the app comes back to the
  front after the delay chosen in More: **right away, 1 minute or 5 minutes, 1 minute by
  default**. The time is counted from the moment the app goes to the background (paused or
  hidden); inactive alone does not count, nor does a look at the list of recent apps. While the
  system prompt is shown the app does not count its own leaving (some phones send the app to
  the background for it), **but it keeps the last state of the app**: when the prompt ends with
  the app still not in front (the person left during the prompt and the system cancelled it),
  the time of the end of the prompt counts as the time of leaving, so the delay runs and the
  app is locked on the way back. The time is never erased while the app is away.
- **What is hidden**: while the lock is on, the content of the app is replaced by a cover as soon
  as the app is no longer in front (iOS: a view drawn over the app, from Dart; Android too), and
  on Android the window carries `FLAG_SECURE`, **set only while the lock is on** (it also blocks
  screenshots), through a channel of `MainActivity` (`app.housecairn.mobile/screen_privacy`).
  With the lock off, the flag is never set. The list of recent apps of iOS shows the cover when
  the system takes its snapshot after the app became inactive; that cannot be proved in a widget
  test and is checked by hand on a phone.
- **Turning it on and off both ask the system.** On: proves the phone can open it, so the person
  is not locked out. Off: whoever holds an unlocked phone cannot remove it.
- **A phone with neither biometrics nor a code**: the switch is greyed and says why. A lock that
  is on and whose phone lost its biometrics and its code **stops asking** (it is on again when
  the system is back): locking a person out of their homes for good is worse than no lock.
- **Out of reach of the lock**: what an unlocked phone does not need the app for (the widgets of
  the system, the notifications of reminders, which name a task) is not covered; the lock is
  against someone who holds an unlocked phone and opens the app, not against the OS.

**The recovery code step** (ADR 0004, "the onboarding of sync makes writing down the recovery
code a step that cannot be skipped"). The code is shown when the family space starts, and the
person must **type two groups of it back** (two of the eight, drawn each time) before the step
ends; the format and the cryptography do not change. The simplest check that proves the code was
written and not only tapped past, with no extra storage. There is no way back from the screen,
including the system's back (`Shell` used `Navigator.pop`, which walked through the `PopScope`
of the screen; it uses `maybePop`). The code is kept in the secure store until the step ends, as
before, so that closing the app does not lose it, and is then deleted.

**Showing it again from Settings is a new code.** The code written down is not kept on the phone
(it would sit next to the keys it is meant to survive losing), so it cannot be shown again. A row
of the family settings makes **a new code** (`FamilyDevice.newRecoveryCode`, an admin phone: the
old code stops signing, the epoch rotates, ADR 0004), after a confirmation and **after the check
of the system when the app lock is on**, then shows it with the same step.

**A known window.** The new code is made on the relay first (`newRecoveryCode`: the old code
stops signing at once) and put in the secure store right after (`keepRecoveryCode`), before the
screen shows it. If the app is killed between the two, the new code exists nowhere on the phone:
the old code no longer works and the new one was never shown. No data is lost, since the phones
of the family keep their keys and keep syncing; the family only has no usable recovery code until
an admin phone makes another one from Settings, which is the same action. It is two calls in a
row, a second try costs one tap, and closing it would need the relay to accept the new code only
once the phone confirmed the store (a protocol change, out of the scope of this lot), so the
code does not change.

**What the relay sees**: a short screen from the start of the family way and from Settings. Each
claim is tied to a sentence of the threat model or of the protocol, which
`test/relay_sees_test.dart` reads.

## Consequences

- A dependency (`local_auth`) and two native changes (the activity, a usage string) enter the
  app, and the list of [ADR 0001](0001-flutter-stack-and-packages.md) gets a row.
- `FLAG_SECURE` blocks screenshots on Android while the lock is on. The screen of the lock does
  not say so, because it follows from "hides its content in the list of recent apps"; it is
  written here.
- The lock is no encryption: a stolen phone that is unlocked, or whose code is known, is still
  open, and the database stays under the OS encryption only ([threat model](../threat-model.md)).
