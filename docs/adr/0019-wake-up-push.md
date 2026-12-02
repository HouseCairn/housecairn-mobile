# 0019. The wake-up push: UnifiedPush first, FCM otherwise, APNs on iOS

- Status: proposed (lot 6e4b)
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
endpoint with its keys is sent as a Web Push subscription. The person sees the channel in
**Settings > Sync with the family > Wake-ups** and picks the distributor there when several
are installed; the one chosen replaces the target. No distributor: the row says so, and that
the background sync of about every 15 minutes remains.

**FCM is not in this build.** Adding `firebase_messaging` would put Firebase (Google Play
services, a Firebase project and its configuration) into the only build the app has; there is
no flavor without Google yet. The choice of the channel, the target and the registration take
FCM already (`FcmTarget`, `PushOffer.fcmAvailable`), so a later build flavor with Google can
plug a `PushSource` that gives a token, configured from ignored files and CI secrets
(`google-services.json`, never in the repository). Until then **a phone without a distributor
gets no wake-up**: it syncs at each opening and in the background as in lot 6e4, with or
without Play Services.

**APNs on iOS.** No package: the app delegate asks `registerForRemoteNotifications` (a
background notification needs no permission of the person) and gives the token in
hexadecimal; `UIBackgroundModes` has `remote-notification`, and `Runner.entitlements` has
`aps-environment`. The `sandbox` flag of the target is set for a debug build (signed for
development, tokens of the APNs sandbox) and cleared otherwise (TestFlight and the App Store
are production; the export with the distribution profile sets `aps-environment` to
`production`). No secret of Apple is in the repository: the APNs key is the relay's
(`RELAY_APNS_KEY_FILE`), and the push capability of the App ID is set by the maintainer.

## Consequences

- No new data collected: the app sends the relay a push token or an endpoint and its public
  keys, which the relay already received for APNs and FCM; the relay keeps them per device
  and never logs them. The App Privacy and Data safety declarations are unchanged by this
  lot (they are due with the store release, plan lot 7); the distributor the person installed
  is a service they chose, and the endpoint goes only to the relay of their family.
- **Not verified on a device** in this lot: a real wake-up through a distributor or APNs,
  the start of the app by the connector when it is closed, the launch of an iOS app killed
  by a background notification under the UIScene lifecycle. The tests run the choice, the
  registration, the leave and the wake-up on the in-memory relay, and the registration of a
  Web Push subscription against the relay image (`test_relay`).
- **No end-to-end wake-up through ntfy in the CI.** The relay connects only to a public
  address on port 443 with a certificate of a public authority (its protection against
  request forgery, `docs/unifiedpush.md` of the relay); an ntfy server in a container of the
  runner has a private address and no such certificate, so the published image refuses its
  endpoint. Such a test needs a relay setting meant for tests, or a public push server.
- No real APNs push in the CI: there is no key there.
