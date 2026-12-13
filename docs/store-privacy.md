# Store privacy declarations

The answers to give in **App Privacy** (App Store Connect) and in **Data safety** (Google Play
Console), question by question, for the app as it is on `main`. Each answer names its source in
this repository, in the relay ([HouseCairn/housecairn-relay](https://github.com/HouseCairn/housecairn-relay))
or in the published privacy policy. A case the store guidance does not settle is marked
**Ambiguous** and listed at the end with the options: the maintainer chooses, the document
does not.

- Checked against: this repository at `c397c68`, the relay at `ffc9074` (and its
  `docs/self-hosting.md` at `e274e1f` for the push gateway), the website at `3ee177b` (the
  privacy policy and the terms of use as published on 2026-12-11).
- Store guidance read on 2026-12-11:
  - Apple, [App privacy details on the App Store](https://developer.apple.com/app-store/app-privacy-details/)
    (definitions of "collect", data types, purposes, "linked", tracking, privacy links);
  - Apple, [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/),
    last updated 2026-10-16 (3.1.2 and 5.1.1(v));
  - Google, [Provide information for Google Play's Data safety section](https://support.google.com/googleplay/android-developer/answer/10787469)
    (collection, sharing, ephemeral processing, end-to-end encryption, data types, purposes,
    the steps of the form, the FAQ). Most of this page sits in sections folded by default:
    each quote below names its section ("What developers need to declare across data types",
    then "Data collection", "Data sharing" or "Data handling"; "Data types and purposes",
    then "Data types"; or the title of the FAQ entry);
  - Google, [Understanding Google Play's app account deletion requirements](https://support.google.com/googleplay/android-developer/answer/13327111);
  - Firebase, [Data disclosure for Google Play's Data safety section](https://firebase.google.com/docs/android/play-data-disclosure)
    (what `firebase-messaging` and `firebase-installations` collect).

Update this file, then both declarations, whenever what leaves the phone changes: Apple and
Google both hold the developer to keep them accurate at all times.

## Privacy policy URL

Declare in both stores: **`https://housecairn.app/privacy/`** (French: `https://housecairn.app/fr/privacy/`).

- App Store Connect, App Privacy, **Privacy Policy URL** (required). **Privacy Choices URL**
  (optional): leave empty, or the same URL; there is no other page where a person manages
  their data, they do it in the app (leave the family, remove phones) or by writing to the
  contact address of the policy.
- Play Console, **App content**, **Privacy policy**: the same URL. Google requires it even when
  nothing is collected.

The app links to the policy and to the terms of use (`https://housecairn.app/terms/`) on the
subscription screen, under the offers, and in About (`lib/ui/legal_links.dart`,
`lib/version.dart` `legalAddress`).

## What leaves the phone

The facts both forms are built from.

| What | Leaves the phone? | Where it goes, kept how long | Source |
| --- | --- | --- | --- |
| Telemetry, analytics, crash reports, remote configuration, advertising, trackers | Never: none in the app | | [threat model](threat-model.md#what-the-project-commits-to); `android/app/src/play/AndroidManifest.xml` (`firebase_analytics_collection_deactivated`); `.github/scripts/no-google.sh` (no Google code in `foss`) |
| The homes, alone on the phone | No | | [ADR 0010](adr/0010-three-ways-to-use-the-app.md); privacy policy, "The three ways" |
| Content with Family sync: rooms, items, tasks, notes, budgets, photos, names of homes and members | Yes, **encrypted end to end** | Hosted relay; it holds no key and cannot read it | [protocol](protocol.md) sections 2.3, 2.4, 2.9; [ADR 0004](adr/0004-encryption-and-family-keys.md); [threat model](threat-model.md#compromised-or-curious-relay-the-operator-an-intruder-a-court-order) |
| Space id (16 random bytes per family space), device id (16 random bytes per install) and the public keys of each phone; membership log | Yes, readable | Relay, as long as the space exists | [protocol](protocol.md) section 1 and 2.5; relay `src/housecairn_relay/models.py` (`Space`, `Record`, `Token`) |
| Push token (APNs, FCM) or UnifiedPush endpoint | Yes, readable | Relay, until the phone leaves, the push service rejects it, or the space is deleted; never logged | relay `models.py` `PushToken`, `src/housecairn_relay/push.py`; [ADR 0019](adr/0019-wake-up-push.md) |
| Firebase installation ID (FID), app version, Firebase user agent | Yes, by the Firebase SDK, **`play` Android build only**, when FCM is used | Google (FCM) | `android/app/build.gradle.kts` (`playImplementation` `firebase-messaging`); Firebase data disclosure, "Cloud Messaging" and "Installations" |
| Subscription: store, SHA-256 of the purchase id, product, expiry, state, time of the latest store information | Yes; the proof of purchase is checked with the store then dropped | Relay, as long as the space exists | relay `docs/subscription.md` "What the relay keeps", `src/housecairn_relay/entitlement/models.py`; [ADR 0006](adr/0006-subscription.md) |
| Payment, store account, price, currency, country | No: handled by the store; never reaches the app's code or the relay | Apple, Google | [ADR 0006](adr/0006-subscription.md); relay `docs/subscription.md` |
| Sizes (padded) and times of uploads and downloads, total volume | Yes, as metadata of what is stored | Relay | [threat model](threat-model.md#compromised-or-curious-relay-the-operator-an-intruder-a-court-order); relay `models.py` (`Batch`, `Blob`: `size`, `created_at`) |
| IP address | Yes, with every request | Relay: hourly request counts per address, deleted by the daily clean-up once the hour is over. Reverse proxy of the hosted service: request log, 90 days. Alongside, not by address: the relay also counts requests per hour per device (key `d:<space>:<device>`), and the push gateway keeps hourly counts under a SHA-256 hash of the platform and push token and under the address of the calling relay. These keys are the space id, the device id and the push token, already declared as Device ID, or the address of a relay, not of a phone; kept as long (the hour, then the daily clean-up) | relay `src/housecairn_relay/throttling.py` (`AddressThrottle`, `DeviceThrottle`, `GatewayRelayThrottle`), `push_routes.py` `WakeView`, `retention.py`, `models.py` `Hits`, `docs/self-hosting.md` "What a gateway receives and keeps"; privacy policy, "How long" |
| A scanned barcode | Only after the person allowed it at their first scan; from the phone straight to Open Products Facts, then Open Food Facts | Those projects, not the maintainer | [ADR 0015](adr/0015-barcode-lookup.md); [threat model](threat-model.md#the-open-databases-of-products) |
| Android system backup of the app's database | Only if the person turned on the backup of their phone | Their own Google account | [threat model](threat-model.md#lost-or-stolen-phone), "Backups by the OS" |
| With a relay or a Housecairn server the person runs or chose | Yes | That server, not the maintainer | [ADR 0010](adr/0010-three-ways-to-use-the-app.md); privacy policy, "The three ways" |

Everything to the hosted relay goes over HTTPS; the app refuses a relay without valid TLS
([threat model](threat-model.md#a-person-on-the-network)). The lookups of barcodes are HTTPS
too ([ADR 0015](adr/0015-barcode-lookup.md)).

## App Store Connect: App Privacy

App Store Connect, the app, **App Privacy**, **Get Started** / **Edit**.

### Do you or your third-party partners collect data from this app?

**Yes.** Apple defines collecting as "transmitting data off the device in a way that allows you
and/or your third-party partners to access it for a period longer than what is necessary to
service the transmitted request in real time". The hosted relay keeps device ids, push tokens
and the state of the subscription for as long as the space exists.

### Data types to select

| Category, data type | Select? | Why | Source |
| --- | --- | --- | --- |
| Contact Info (all) | No | No account: no name, e-mail, phone or address is asked or sent. Member names are inside the encrypted content. | privacy policy, "What the app never does"; [protocol](protocol.md) 2.5 |
| Health & Fitness, Sensitive Info, Contacts, Location, Browsing History, Surroundings, Body | No | Not read, or read on the phone only (the camera for photos and codes) | `ios/Runner/Info.plist` (camera, photo library, Face ID only) |
| Financial Info, Payment Info | No | Apple: a payment service whose payment information is entered outside the app and that the developer never sees "is not collected". | Apple, "Types of data", Payment Info |
| User Content: Photos or Videos, Other User Content | No (A1, decided) | Sent only encrypted end to end; the relay cannot read them | [threat model](threat-model.md#compromised-or-curious-relay-the-operator-an-intruder-a-court-order) |
| Identifiers, **Device ID** | **Yes** | The device id of each install and its push token, kept by the relay | relay `models.py` `Record`, `Token`, `PushToken` |
| Identifiers, **User ID** | **Yes** (A7, decided) | No user or account id of a person; but the space id is the unit of the subscription, of deletion and of identity on the relay. | [protocol](protocol.md) section 1; relay `models.py` `Space`, `entitlement/models.py` |
| Purchases, **Purchase History** | **Yes** | The relay keeps which product a space bought, its expiry and state | relay `entitlement/models.py` |
| Search History | No (A5, decided for Apple) | Barcode lookups go from the phone to Open Products Facts, not to the developer | [ADR 0015](adr/0015-barcode-lookup.md) |
| Usage Data (all) | No (A4, decided) | No analytics; the relay only keeps the times and sizes of what it stores | [threat model](threat-model.md#what-the-project-commits-to) |
| Diagnostics: Crash Data, Performance Data | No | No crash reporting, no performance measurement | [threat model](threat-model.md#what-the-project-commits-to) |
| Diagnostics, **Other Diagnostic Data** | **Yes** (A3, decided) | The IP address in the request log of the reverse proxy, 90 days | privacy policy, "What the hosted relay receives", "How long" |
| Other Data Types | No | | |

### For each selected type

The same answers for **Device ID** and **Purchase History** (and for User ID and Other
Diagnostic Data if the maintainer selects them, A7 and A3):

| Question | Answer | Source |
| --- | --- | --- |
| How is this data used? | **App Functionality** only. Not Third-Party Advertising, Developer's Advertising or Marketing, Analytics, Product Personalization, Other Purposes. | Device id and push token: authenticate the phone to its space and wake it ([protocol](protocol.md) 3.1, 3.5). Space id: address the family's data and subscription. Purchase: decide whether the space may upload ([ADR 0006](adr/0006-subscription.md)). |
| Is this data linked to the user's identity? | **Yes** (A2, decided) | Apple: "'Personal Information' and 'Personal Data', as defined under relevant privacy laws, are considered linked to the user." The privacy policy treats these data as personal data under the GDPR. |
| Do you or your third-party partners use this data for tracking purposes? | **No** | No data is combined with third-party data for advertising, none goes to a data broker; the stores never learn the space (no `appAccountToken`, no `obfuscatedAccountId`). [ADR 0006](adr/0006-subscription.md); [threat model](threat-model.md#store-apple-google-and-push-services) |

The resulting labels: **Data Linked to You**: Identifiers, Purchases (and Diagnostics if A3 is
answered yes). **Data Used to Track You**: none. **Data Not Linked to You**: none.

### Tracking and App Tracking Transparency

The app does not track: no ATT prompt, no `NSUserTrackingUsageDescription`, no advertising
identifier read.

## Google Play Console: Data safety

Play Console, **App content**, **Data safety**, **Start**. One form per package name covers
every build Google Play distributes (the `play` Android build; `foss` is not on Google Play,
[ADR 0019](adr/0019-wake-up-push.md)).

### Data collection and security

| Question | Answer | Source |
| --- | --- | --- |
| Does your app collect or share any of the required user data types? | **Yes** | The relay keeps device ids, push tokens and the state of the subscription; the Firebase SDK of the `play` build sends a Firebase installation ID. |
| Is all of the user data collected by your app encrypted in transit? | **Yes** | HTTPS to the hosted relay, refused without valid TLS ([threat model](threat-model.md#a-person-on-the-network)); FCM is reached by the Firebase SDK over TLS; barcode lookups are HTTPS ([ADR 0015](adr/0015-barcode-lookup.md)). Plain HTTP exists only to a server the person runs on a private address (third way, [protocol](protocol.md) 2.10) or to `localhost` in debug builds: neither is data the developer collects. |
| Do you provide a way for users to request that their data is deleted? | **Yes** | In the app: each phone leaves the family (its token and push token are deleted, relay `views.py`, `push_routes.py`), an admin phone removes the others; by writing to the contact address of the privacy policy ("Your rights"); and the relay deletes a space and its files 30 days after the subscription ends, or 30 days after creation if never paid (relay `entitlement/access.py` `purge`). See **A6** for the gaps. |

### Account creation and deletion questions

| Question | Answer | Source |
| --- | --- | --- |
| Does your app allow users to create an account? | **No** (**Ambiguous, A6**) | No username, e-mail, password or sign-in with the developer; a phone joins a family space with its own keys. Google (deletion requirements, FAQ "What is an app account?") defines an app account as "a unique user identity that developers provide as a user-facing feature to serve the user across applications and/or devices". |
| Delete account URL | Not asked if the answer above is No. If A6 is answered Yes: `https://housecairn.app/privacy/` (see A6). | |

### Data types

Everything below is collected only when the person turns on Family sync on the hosted relay
(or, for the FID, when the `play` build falls back to FCM): **optional** for every type, since
the app works alone and with a self-hosted relay ([ADR 0010](adr/0010-three-ways-to-use-the-app.md)).
Google ("Data handling"): "You can declare that your app collects certain data optionally only
if all users ... can either optionally provide information, opt-out, or opt-in".

| Category, data type | Collected | Shared | Processed ephemerally | Required or optional | Purposes | Source |
| --- | --- | --- | --- | --- | --- | --- |
| Device or other IDs, **Device or other IDs** | **Yes** | **No** | No | Optional | **App functionality** | Device id, push token, UnifiedPush endpoint, and the space id that goes with them: relay `models.py`. FID: Firebase data disclosure, "Installations". Google receives the FCM token and FID as the push service, a service provider: Google lists "service providers" among the transfers that are not "sharing" ("Data sharing"; FAQ "What kinds of activities can 'service providers' perform?"). |
| Financial info, **Purchase history** | **Yes** | **No** | No | Optional | **App functionality** | relay `entitlement/models.py`, `docs/subscription.md` |
| Financial info, User payment info | No | No | | | | Google: no need to declare what Google Play's billing system collects when the app never accesses it (FAQ "My app uses an external payment service to enable financial transactions. Does my app need to disclose financial information like credit card info in its Data safety section?"). |
| Personal info (all, User IDs included) | No | No | | | | No account, no name, e-mail, address or phone number. The space id is not a User ID: Google's "User IDs" are "Identifiers that relate to an identifiable person" ("Data types"), and its FAQ "How should I disclose the collection and sharing of other kinds of identifiers?" gives "an account name associated with an identifiable person" as the example of a "Personal identifier" (the former name of User IDs). See A7. |
| Photos and videos, Files and docs, App activity, Messages | No (end to end) | No | | | | Google ("Data collection"): "User data that is sent off device, but that is unreadable by you or anyone other than the sender and recipient as a result of end-to-end encryption does not need to be disclosed." [protocol](protocol.md) 2.3, 2.9; [ADR 0004](adr/0004-encryption-and-family-keys.md) |
| App activity, In-app search history | **Ambiguous, A5** | | | | | Barcode lookups, [ADR 0015](adr/0015-barcode-lookup.md) |
| App activity, Other actions; App interactions | No (**Ambiguous, A4**) | | | | | Times and sizes kept by the relay |
| App info and performance: Crash logs, Other app performance data | No | | | | | No crash reporting, no performance data |
| App info and performance, Diagnostics | **Ambiguous, A3** | | | | | IP address in the request log of the reverse proxy |
| Location (approximate, precise) | No | | | | | The IP address is never used to locate anyone (Google FAQ, "How should I treat the collection and use of IP addresses?") |
| Calendar, Contacts, Health and fitness, Audio, Web browsing | No | | | | | Not read |

Not declared either: the Android system backup, which the person turns on for their own Google
account. Google: when data goes to the user's own cloud storage under the provider's terms and
the app never accesses it, "your app does not need to declare the collection of this data"
(FAQ, "My app enables users to upload their data directly to Google Drive or Dropbox").

### Security practices shown on the listing

- **Data is encrypted in transit**: yes (above).
- **You can request that data be deleted**: yes (above, and A6).
- **Independent security review**: no (the MASA review is a paid, separate process; the
  external review of the crypto planned in [plan](plan.md) lot 8 is not it).
- **Committed to follow the Play Families Policy**: not applicable (not aimed at children).

## Ambiguous cases

Seven cases, each with the options and a proposal; the maintainer decides, then this file
records the decision.

**Decided by the maintainer on 2026-12-13, for App Store Connect**: A1 (a), no User Content,
with one line in the App Review notes saying the content is end-to-end encrypted; A2 Linked;
A3 (a), Other Diagnostic Data; A4 (a), nothing declared; A5 (a) on Apple; A7 (b), User ID. The
resulting label: **Data Linked to You**: Identifiers, Purchases, Diagnostics. A6 and the Google
Play answers of A3 and A5 are still open.

**A1. End-to-end encrypted content on Apple.** Google exempts end-to-end encrypted data
explicitly ("Data collection"). Apple has no such sentence: its definition of collecting
speaks of data the developer can "access", and of "storing it in a readable form". The relay stores the
ciphertext and cannot read it ([threat model](threat-model.md#compromised-or-curious-relay-the-operator-an-intruder-a-court-order)).
Options: (a) declare nothing, on Apple's "readable form"; (b) declare Photos or Videos and
Other User Content, App Functionality, not linked. Proposal: (a), with one line in the App
Review notes saying the content is end-to-end encrypted.

**A2. "Linked to the user" on Apple.** The relay knows no name, e-mail or store account; the
device id is random, the purchase id is hashed. But Apple counts personal data under privacy
law as linked, and pseudonymous identifiers are personal data under the GDPR (the privacy
policy treats them so). Options: Linked, or Not linked. Proposal: **Linked**, the reading that
cannot be wrong against Apple's note.

**A3. The IP address.** The relay keeps hourly counts per address for rate limiting, deleted
by the daily clean-up once the hour is over (relay `src/housecairn_relay/throttling.py`,
`retention.py`); the reverse proxy of the hosted
service logs every request with the address for 90 days (privacy policy). Neither use is
location. The relay also counts requests per hour per device, under the key
`d:<space>:<device>` (`throttling.py` `DeviceThrottle`), and the push gateway keeps hourly
counts under a SHA-256 hash of the platform and push token and under the address of the
calling relay (`push_routes.py` `WakeView`, `GatewayRelayThrottle`; relay
`docs/self-hosting.md` "What a gateway receives and keeps"). Those keys are data already
declared as Device ID (space id, device id, push token) or the address of a relay, not of a
phone, and they go the same way (the hour over, the daily clean-up). Apple: "Declare the
relevant data types based on how you use IP address, such as precise location, coarse
location, device ID, or diagnostics." Google has no IP data type and asks to declare by use
(FAQ "How should I treat the collection and use of IP addresses?"). Options: (a) Apple,
Diagnostics, Other Diagnostic Data; Google, App info and performance, Diagnostics; purposes App Functionality (Apple) and Fraud prevention,
security, and compliance (Google); (b) declare nothing, the address being used for neither
location, identification nor performance. Proposal: (a), since the proxy log is kept 90 days,
far beyond the real-time handling of a request.

**A4. Times and sizes of uploads and downloads.** The relay stores, with each encrypted batch
and file, its padded size and the time it arrived: the rhythm of a household's activity is
visible to it ([threat model](threat-model.md#compromised-or-curious-relay-the-operator-an-intruder-a-court-order)).
This is the metadata of storing the encrypted data, not an observation of how the person uses
the app. Options: (a) declare nothing; (b) Apple, Usage Data, Other Usage Data; Google, App
activity, Other actions; App Functionality. Proposal: (a); revisit if the relay ever uses
these times for anything but storage and retention.

**A5. Barcode lookups.** After consent at the first scan, the phone sends the scanned code
straight to Open Products Facts, then Open Food Facts ([ADR 0015](adr/0015-barcode-lookup.md)).
They are not the developer, and not a third-party SDK in the app. Apple counts only the
developer and its "third-party partners" (code added to the app). Google counts any data
"transmitting ... off a user's device" ("Data collection"), and does not count as sharing a
transfer made on "a prominent in-app disclosure and consent" ("Data sharing"). Options:
(a) declare nothing on either store; (b) Google only, App activity, In-app search history, collected, not shared, optional, App
functionality. Proposal: (b) on Google, (a) on Apple.

**A6. Account, and a way to delete everything.** Neither store sees a family space as an
account in the usual sense (no credentials of a person), and the proposal above answers "no
account". Two gaps remain, whichever the answer:
- The relay offers `DELETE /v1/spaces/{s}` to an admin phone (relay `views.py` `SpaceView`,
  `lib/sync/family/relay_transport.dart` `deleteSpace`), but no screen of the app calls it:
  a family cannot delete its space at once from the app; it waits for the deletion 30 days
  after the end of the subscription, or writes to the contact address.
- If the maintainer answers that a family space is an account (Google's policy and Apple's
  5.1.1(v) then ask for deletion inside the app and, on Google, a web resource), the privacy
  policy has no anchor for its "Your rights" section to link to.
Proposal: answer "no account" now, and add a "Delete the family space" action for an admin
phone before the public release.

**A7. The identifier of the family space as a User ID on Apple.** Every phone of a family
sends the space id (`Space.id`, 16 random bytes, [protocol](protocol.md) section 1) with its
requests. It is the unit of the subscription (relay `entitlement/models.py`, one entitlement
per space), of deletion (`DELETE /v1/spaces/{s}`, relay `views.py` `SpaceView`, and the purge
30 days after the subscription ends) and of identity on the relay (every record, batch, file
and device hangs from it). Apple defines User ID as "screen name, handle, account ID,
assigned user ID, customer number, or other user- or account-level ID that can be used to
identify a particular user or account" ([App privacy details](https://developer.apple.com/app-store/app-privacy-details/),
"Types of data"). Options:
- (a) **No**: a random id of a group of phones, with no person, name, e-mail or credential
  behind it, and no account (A6);
- (b) **Yes**, Identifiers, User ID: App Functionality, linked, not used for tracking. The
  resulting label: **Data Linked to You**: Identifiers, Purchases (unchanged: Identifiers is
  already there for Device ID).

Proposal: **(b)**. The space id does for the relay what a customer number does: the
subscription, the data and the deletion all hang from it, which is an "account-level ID"
in Apple's words even without a person behind it. Selecting it leaves the summary of the
product page as it is (Identifiers is already linked) and adds one line to its details,
while leaving it out is the reading that can be wrong. It does not
decide A6: Apple's data types describe what is collected, not whether the app creates
accounts (5.1.1(v)). On Google, the space id stays out of Personal info, User IDs, which
covers only identifiers of an identifiable person; it is declared with the device ids it
travels with, under Device or other IDs.

## Not covered here

- The privacy manifest of the iOS app (`PrivacyInfo.xcprivacy`, required-reason APIs): a
  separate file, checked by Xcode at upload, not part of these answers.
- The App Review notes on the self-hosted relay ([ADR 0006](adr/0006-subscription.md)).
