# 0019. The wake-up push: UnifiedPush first, FCM otherwise, APNs on iOS

- Status: proposed (lot 6e4b; two Android builds and the ntfy wake-up in the CI)
- Date: 2026-12-02

## Context

Since lot 6e4 (ADR 0018) the app syncs with its family in the background when the system
allows it, about every 15 minutes at best and once a day or less at worst. A change made on
another phone should reach this one sooner. The relay wakes the other devices of a space when a
batch is accepted (protocol section 3.5), at most once every 20 minutes per device, with a
message that carries nothing. Since relay `main` `b074cc4` it wakes, besides APNs and FCM,
**UnifiedPush** endpoints (Web Push, RFC 8030/8291/8292), signed with its own VAPID key.

**The maintainer's decision:** on Android, **UnifiedPush first** (a distributor the person
chose, with no Google), **FCM as the fallback** for a phone without a distributor; on iOS,
**APNs**. The wake-up is empty and only starts a sync.

## Decision

**What the app sends.** One target per device on the relay (`PUT /v1/spaces/{s}/push`), chosen
by `choosePushChannel` (`lib/sync/push/push_wake.dart`): on Android, UnifiedPush when a
distributor is installed and the relay announces `unifiedpush` with a `vapid` key; FCM when the
phone and the relay both have it; on iOS, APNs when the relay wakes it; otherwise nothing, and
the background sync of ADR 0018 is what remains. `PushRegistrar` registers at each opening and
after an entry in a family, sends the target only when it differs from the one sent last (a
SHA-256 digest of it is kept in `local_settings`, `family_push`; never the token), unregisters
from the system a channel or a distributor left, and replaces the target with one `PUT`.

**Under the entry of the family.** Every write of the registration (the `PUT`, the `DELETE`
when a distributor disappears, the record) runs only while the entry token of the family is the
one read at its start (`Repository.holdsFamilyEntry`, the check of `FamilySync._stillMine`,
ADR 0018): a registration that a leave overtakes sends nothing more (`PushAborted`).

**When the phone leaves its family.** `AppState.leaveFamily` takes the lease, then removes the
target from the relay (`DELETE`, signed with the device's keys, which are still there) and
unregisters the app from its channel, before the mark of the leave; a relay out of reach does
not stop the leave (the target then fails as gone on the relay's side, or stays until the
space is deleted). `Repository.forgetFamily` clears the record.

**A wake-up.** Nothing of the message is read. It runs one round of the family sync:

- the app on screen: `syncWithFamily`, the round of the app, under the lease of the sync;
- in the background, or started for it: `syncInBackground`, the round of the background task,
  with its lease (nothing when the app holds it), its 25-second budget and its guard.
  On Android the UnifiedPush connector starts the app's `main` with `--unifiedpush-bg` when the
  app is closed: `main` then opens the phone as the background task does and runs the round
  for each message, with no screen. On iOS `didReceiveRemoteNotification` asks Dart for the
  round through the channel `app.housecairn.mobile/push` and ends its fetch with the answer.

**UnifiedPush on Android.** The connector of the UnifiedPush project for Flutter,
`unifiedpush_android` 3.5.1 with `unifiedpush_platform_interface` 4.1.0 (Apache-2.0, pinned;
the Android library `org.unifiedpush.android:connector` 3.3.6 under it, Apache-2.0). Not the
`unifiedpush` facade: its Linux implementation brings `webcrypto`, which builds BoringSSL into
every platform of the app. The app registers the instance `familySync` with the relay's VAPID
key (`vapid` of `GET /v1/info`); the connector decrypts the message (RFC 8291), and the
endpoint with its keys is sent as a Web Push subscription. A registration waits 20 seconds
for the endpoint; when the distributor says nothing it asks a second time, and not after an
answer, a refusal included (registering is idempotent, and a request can be lost: in the CI,
an opening of the app that overlapped the end of a background task never reached ntfy). The
person sees the channel in
**Settings > Sync with the family > Instant sync** (named *Wake-ups* until the writing lot T2,
docs/writing.md) and picks the distributor there when several are installed; the one chosen
replaces the target. No distributor: the row says it is off, and that the background sync of
about every 15 minutes remains; its ⓘ says what wakes the phone.

**Two Android builds** (the maintainer's decision of 2026-12-03), Gradle flavors of one
package name, `app.housecairn.mobile`:

- **`foss`**: no code of Google at all, no Firebase and no Play services, not even through
  another library. UnifiedPush only; a phone without a distributor gets no wake-up and syncs
  at each opening and in the background (ADR 0018). The CI proves it on every change
  (`.github/scripts/no-google.sh`, in the required check "Android build"): the resolved
  dependencies of `fossRelease`, the class names in the dex files and the files of the APK
  name nothing of `com.google.firebase` or `com.google.android.gms`, and the same searches
  find Firebase in the `play` APK. The fix of the two Tinks (the connector's
  `com.google.crypto.tink:tink` replaced by `tink-android`, also used by the secure store)
  is not about Google's services: Tink is a cryptography library, under Apache-2.0.
- **`play`**: UnifiedPush first, **FCM** when the phone has no distributor and the relay
  wakes FCM. `com.google.firebase:firebase-messaging` is a `playImplementation` dependency,
  and its code is in `android/app/src/play` only: `PushFlavor` answers the channel
  `app.housecairn.mobile/fcm` (`available`, `token`, `deleteToken`; to Dart `token` and
  `wake`), `WakeMessagingService` receives the messages. A message with the app running
  runs the round of the app; with the app closed it enqueues one run of the background
  sync task of WorkManager (ADR 0018). No token is asked before the app registers
  (`firebase_messaging_auto_init_enabled` off), nothing of Firebase Analytics is collected.
  The Dart side has no Firebase package: `FcmSource` (`lib/sync/push/system_push.dart`)
  talks to that channel; in `foss` the channel has no handler, which means "no FCM".

**No secret in the repository.** The Firebase project of `play` is read at build time from
`android/firebase.properties` (ignored by git) or from the environment variables
`HC_FIREBASE_PROJECT_ID`, `HC_FIREBASE_APP_ID`, `HC_FIREBASE_API_KEY` and
`HC_FIREBASE_SENDER_ID`, and initialised by the app (`FirebaseOptions`), without the
`google-services` plugin nor a `google-services.json`. Without them the `play` build has no
FCM. The CI builds `play` with a fake project written in the job and keeps only the `foss`
APK as an artifact. The real values are the maintainer's, set as secrets of the release
workflow when the store release comes (plan lot 7); the relay's side of FCM is its service
account (`RELAY_FCM_SERVICE_ACCOUNT_FILE`).

**APNs on iOS.** No package: the app delegate asks `registerForRemoteNotifications` (a
background notification needs no permission of the person) and gives the token in
hexadecimal; `UIBackgroundModes` has `remote-notification`. `aps-environment` is set per
configuration: `development` in `Runner.entitlements` for Debug, `production` in
`RunnerRelease.entitlements` for Release and Profile (TestFlight and the App Store are
production); the CI job "iOS build (unsigned)" reads both through the build settings. The
`sandbox` flag of the target is set for a debug build (tokens of the APNs sandbox) and
cleared otherwise. No secret of Apple is in the repository: the APNs key is the relay's
(`RELAY_APNS_KEY_FILE`), and the push capability of the App ID is set by the maintainer.

## Consequences

- No new data collected: the app sends the relay a push token or an endpoint and its public
  keys, which the relay already received for APNs and FCM; the relay keeps them per device
  and never logs them. The App Privacy and Data safety declarations are unchanged by this
  lot (they are due with the store release, plan lot 7, and written in
  [store-privacy.md](../store-privacy.md)); the distributor the person installed
  is a service they chose, and the endpoint goes only to the relay of their family.
- **A real wake-up through ntfy in the CI** (job "Two Android phones against the relay
  (e2e)", docs/two-phones-e2e.md): the `foss` app on an emulator registers with the ntfy
  app as its distributor, on a ntfy server in a container; the other phone writes; the
  relay, in its test mode (`RELAY_TEST_MODE`, `RELAY_TEST_PUSH_ORIGINS`, relay `main`
  `613a0cb`), wakes it through ntfy, and the round of the wake-up brings the change, with
  no sync called and no network for WorkManager.
- **Not verified on a device**: a wake-up through FCM (the CI has no Firebase project) or
  APNs (no key), the start of the app by the connector or by FCM when it is closed, the
  launch of an iOS app killed by a background notification under the UIScene lifecycle.
  The tests run the choice of the channel in both builds, the registration, the leave and
  the wake-up on the in-memory relay, and the registration of a Web Push subscription
  against the relay image (`test_relay`).
