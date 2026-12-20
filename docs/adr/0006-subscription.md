# 0006. Subscription: purchases checked by the relay, minimal data, no link to content

- Status: accepted. The price, the free trial and the end of a subscription are the maintainer's
  decisions of 2026-12-07 and 2026-12-09; amended by 0008; the one relay of the app and the
  plans before the family space are the maintainer's decision of 2026-12-13
- Date: 2026-11-14, accepted with lot 7

## Context

The app is free; family sync on the hosted relay is paid by an auto-renewable subscription
bought in the App Store or Google Play. The relay must know that a space is paid, and nothing
more: not who paid, not what the family stores. A family that wants to host everything itself
uses its own Housecairn server, the third way ([ADR 0010](0010-three-ways-to-use-the-app.md)),
not a relay.

## Decision

**One subscription product, "Family sync"**, monthly and yearly, on both stores, bought through
`in_app_purchase` ([ADR 0001](0001-flutter-stack-and-packages.md)). One purchase covers one
space, that is one family and **every home** of it
([ADR 0008](0008-several-homes-one-family-space.md)), whatever the number of phones and homes
within the quota.

**The relay verifies the purchase, never the app alone.**

- **Apple**: the phone sends the signed transaction (JWS) of StoreKit. The relay verifies it with
  Apple's App Store Server Library (signature chain to Apple's root, bundle id, environment)
  and later reads its state through the App Store Server API (*Get All Subscription Statuses*,
  <https://developer.apple.com/documentation/appstoreserverapi>). Renewals, refunds and expiries
  arrive by App Store Server Notifications V2.
- **Google**: the phone sends the purchase token. The relay reads
  `purchases.subscriptionsv2.get` and acknowledges the purchase. Changes arrive by Real-time
  developer notifications through Cloud Pub/Sub, which only say that something changed: the
  relay then calls the API again, as Google requires
  (<https://developer.android.com/google/play/billing/rtdn-reference>).

**Data kept by the relay, per space**: store (`apple` or `google`), a SHA-256 of the original
transaction id or of the purchase token chain, product, expiry, state (active, grace, expired,
refunded), date of last check. **Not kept**: price, currency, country or storefront, Apple or
Google account, e-mail, receipt bodies after verification.

**No link from the purchase to the content, and none from the store to the family**: the
content is ciphertext the relay cannot read, so no purchase can be tied to a title or an
amount. The app sets neither `appAccountToken` (Apple) nor `obfuscatedAccountId` (Google), so
the stores never learn the space id. The one link that exists, transaction to space, is held by
the relay only, as a hash. Unlinkable tokens (blind signatures) would remove it too; not in v1.

**Products** (created by the maintainer in the stores, written as they are in the code):

| Store | Group or product | Plans |
| --- | --- | --- |
| Apple | subscription group "Family sync" | `app.housecairn.mobile.familysync.monthly`, `app.housecairn.mobile.familysync.yearly` |
| Google Play | subscription `familysync` | base plans `monthly` and `yearly` |

**Price and trial** (decided by the maintainer, 2026-12-07): 0.99 € a month or 9.99 € a year, and
a free trial of 14 days, which is the introductory offer of the stores. These figures live in the
stores and in these documents, never in the code of the app: the app shows the price, the
period and the trial **as the store returns them** (in the currency and the language of the
person), and the relay knows none of them. A change of price is made in the stores, with no
release of the app.

**End of a subscription** (decided by the maintainer, 2026-12-09). When a subscription ends
(expiry, or a refund), the space stays **readable for 30 days**: the phones can download, they
cannot upload (`402`, see below). The app tells the person, in a banner that stays on screen and
in a local notification, **at 7 days and at 1 day before the deletion**; then the relay deletes
the space. A space that never was paid for, on a relay that asks for payment, has the same 30
days from its creation, which is the time to subscribe. **The data on the phones is never
touched, whatever the state of the subscription**: the app says so in the banner and on the
screen of the subscription, and what a phone could not send waits in its queue and goes once the
space is paid again.

**In the app** (lot 7):

- The relay decides. After a purchase or a restore the phone sends the proof (Apple: the signed
  transaction; Google: the purchase token with the product) to
  `POST /v1/spaces/{s}/entitlement`, and shows the state the relay answers. A transaction is
  finished at the store **only after the relay's `200`**; until then the store gives it again at
  each opening, which is how a purchase the relay did not confirm is taken up again. Restoring
  sends the same proof again: the relay answers `200` for the same space (idempotent). A
  purchase attached to another space is answered `409`: the app says so and changes nothing.
- **What the person reads.** The app never names the relay nor a code. A purchase the relay has
  not activated yet (unreachable, any `5xx` with or without JSON, rate limit, network) reads
  "Thank you! Your subscription will be active within a few minutes." in the normal colour; a purchase it refuses (`400`,
  `403`, `409`) reads "This purchase could not be activated. Tap Restore, or contact us.", with a link
  that writes to the support address. In both cases the plans are hidden, the purchase being held
  at the store: only Restore and the store's page stay. A purchase that waits is sent again by
  itself while the app is open, after 30 s, 1 min, 2 min, then every 5 min, and at once when the
  app comes back to the front; it stops when the relay activates or refuses it. A refused
  purchase is not sent again by the clock; Restore sends it again.
- The head of the space (`entitlement` of `GET …/head`) is read at each round of the sync.
  `required` false: no screen of purchase and no banner. `active` and `grace`: nothing to tell.
  `expired`, `refunded` or `none`: the banner "read only". A `402` on what the phone sends is not
  an error of the sync: the queue is kept as it is (batches, photos), reading goes on.
- **The plans come first.** When the relay asks for a subscription (`entitlement_required` of
  `GET /v1/info`), choosing Family sync, in Settings or at the first start, opens the plans
  directly, then the start, the join or the recovery of the family space; a relay that asks for
  none goes straight to them. A purchase made before the space exists stays unfinished at the
  store, is kept in memory, and goes to the relay once the phone is in its space; an app closed
  before gets it again from the store at its next opening. Whoever joins a family that already
  pays goes on without buying. Every state of the screen shows the plans or what stops them with
  an action: the store out of reach or listing no plan has *Try again*.
- The `foss` Android build has **no store**: no Play Billing is in it (the CI proves it from the
  APK); a family there syncs through a Housecairn server, or joins on the relay a space paid from
  another phone. The `play` build and iOS buy through `in_app_purchase`.

**One relay, the hosted one** (maintainer's decision, 2026-12-13). The relay is the paid service
of Family sync; the app speaks to no other. Its address is a build setting of the maintainer
(`HC_HOSTED_RELAY`, `lib/version.dart`), not written in the code, and **no screen shows it or
lets the person change it**: no address field, no line of Settings, no error message names it. It
comes from the repository variable `HC_HOSTED_RELAY` of GitHub Actions, given to the distributed
builds only (the TestFlight upload, [ADR 0009](0009-early-testflight-builds.md)), which fail when
it is empty or not a plain `https://` address; pull request builds and tests carry none, and
there Family sync says it is not available in this build. The relay stays open source and runs
without an entitlement check (`RELAY_REQUIRE_ENTITLEMENT=false`, its default) for development
and tests: a development build names such a relay through the same build setting, and the tests
give their own to `AppState`. This is not an option offered to the person: to host everything
themselves, people use a Housecairn server.

## Consequences

- Store credentials (App Store Connect API key, Google service account) are secrets of the
  hosted relay only; they are not in either repository.
- Restoring a purchase on a new phone re-sends the transaction; the relay recognises the hash
  and attaches the same space.
- The products are created by the maintainer in App Store Connect and Google Play Console
  ([plan](../plan.md#lot-7-subscription)); the app buys nothing until they exist.
- **The App Store rules** (checked on 2026-12-10 against the App Review Guidelines, last updated
  2026-10-16). Rule 3.1.1: "If you want to unlock features or functionality within your app, (by
  way of example: subscriptions, in-game currencies, game levels, access to premium content, or
  unlocking a full version), you must use in-app purchase." What the app sells on the hosted
  relay is sold by in-app purchase, as the rule asks, with a restore (3.1.1) and the subscription
  conditions of 3.1.2 (ongoing value, at least seven days, every device of the person); the app
  has no purchase outside the in-app purchase and no call to action for one (3.1.3 and 3.1.1(a):
  the "manage the subscription" link goes to the page of the store itself). Until 2026-12-13 the
  app also had a field for the address of a self-hosted relay, which a reviewer might have read
  as a way around the in-app purchase; the field is gone, so that question no longer arises.
  Rule 3.1.2(c) also asks the subscription screen to describe
  what the person gets for the price, and the Apple developer licence asks for links to the
  terms of use and the privacy policy on that screen: the links come with the policy of lot 8.
  They are there since lot 8, under the offers with the sentence on the automatic renewal
  (`lib/ui/legal_links.dart`); the store declarations are in
  [store-privacy.md](../store-privacy.md).
