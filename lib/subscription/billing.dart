// SPDX-License-Identifier: AGPL-3.0-only

import '../sync/family/entitlement.dart';

// The store side of the subscription of docs/adr/0006-subscription.md, behind
// an interface so that the app and its tests never touch a store: the real
// one is `InAppBilling` (`in_app_billing.dart`, the `in_app_purchase` package
// of docs/adr/0001-flutter-stack-and-packages.md), the tests give a fake. The
// `foss` Android build has no store at all (no Play Billing, see
// docs/adr/0006): it gets no `StoreBilling`.

/// The products the maintainer creates in the stores
/// (docs/adr/0006-subscription.md, "Products").
abstract final class FamilySyncProducts {
  /// Apple: one subscription group, "Family sync", two products.
  static const appleMonthly = 'app.housecairn.mobile.familysync.monthly';
  static const appleYearly = 'app.housecairn.mobile.familysync.yearly';
  static const apple = {appleMonthly, appleYearly};

  /// Google: one subscription product, two base plans.
  static const google = 'familysync';
  static const googleMonthly = 'monthly';
  static const googleYearly = 'yearly';
}

/// Which store sold the purchase.
enum StoreKind { apple, google }

enum PeriodUnit { day, week, month, year }

/// A length of time as a store gives it (`P1M`, `P1Y`, `P14D`: ISO 8601; or
/// the unit and the number of StoreKit). The app never computes with it:
/// it is only written in words.
class StorePeriod {
  const StorePeriod(this.count, this.unit);

  final int count;
  final PeriodUnit unit;

  /// `P1M`, `P1Y`, `P7D`, `P2W`; `null` for anything else (a period of
  /// several units, such as `P1Y6M`, is not one a store sells here).
  static StorePeriod? parse(String? iso) {
    final match = RegExp(r'^P(\d+)([DWMY])$').firstMatch(iso ?? '');
    if (match == null) return null;
    final count = int.parse(match[1]!);
    if (count < 1) return null;
    return StorePeriod(count, switch (match[2]) {
      'D' => PeriodUnit.day,
      'W' => PeriodUnit.week,
      'M' => PeriodUnit.month,
      _ => PeriodUnit.year,
    });
  }

  /// The same length in the unit the stores use for a trial of whole
  /// weeks (`P2W` is 14 days): days stay days.
  StorePeriod get normalized =>
      unit == PeriodUnit.week ? StorePeriod(count * 7, PeriodUnit.day) : this;

  @override
  bool operator ==(Object other) =>
      other is StorePeriod && other.count == count && other.unit == unit;

  @override
  int get hashCode => Object.hash(count, unit);

  @override
  String toString() => 'StorePeriod($count, ${unit.name})';
}

/// One way to subscribe, as the store describes it: its price, the length
/// of a period, and the free trial it gives, when it gives one. Price,
/// period and trial are the store's: nothing of them is written in the app
/// (docs/adr/0006-subscription.md; the maintainer fixes them in the stores).
class SubscriptionOffer {
  const SubscriptionOffer({
    required this.id,
    required this.store,
    required this.period,
    required this.price,
    required this.handle,
    this.trial,
  });

  /// The product (Apple) or the base plan (Google).
  final String id;
  final StoreKind store;

  /// The length of one paid period: a month or a year.
  final StorePeriod period;

  /// The price of one period, written by the store in the currency and the
  /// language of the person ("0,99 €").
  final String price;

  /// The free trial this person gets, as the store says it (14 days), or
  /// `null` when there is none for them (not offered, or already used).
  final StorePeriod? trial;

  /// What the implementation needs to buy this offer.
  final Object handle;

  bool get monthly => period.unit == PeriodUnit.month && period.count == 1;
  bool get yearly =>
      (period.unit == PeriodUnit.year && period.count == 1) ||
      (period.unit == PeriodUnit.month && period.count == 12);
}

enum PurchaseState { pending, purchased, restored, canceled, error }

/// A purchase the store reports, with what the relay needs to check it.
class StorePurchase {
  const StorePurchase({
    required this.state,
    required this.handle,
    this.proof,
    this.error,
  });

  final PurchaseState state;

  /// The proof the relay verifies (the signed transaction of Apple, the
  /// token of Google); `null` for a purchase that has none to give (pending,
  /// cancelled, failed).
  final EntitlementProof? proof;

  /// The store's own word on a failure; never shown as it is.
  final String? error;

  /// What the implementation needs to finish the transaction.
  final Object handle;
}

/// The store of the phone. The app sends the proofs to the relay, then
/// [complete]s the transaction: a transaction not completed is given again by
/// the store at the next opening, which is how a purchase the relay did not
/// confirm is taken up again.
abstract interface class StoreBilling {
  /// Whether this build can buy: `false` where the store is not reachable
  /// (a phone with no store account, a simulator).
  Future<bool> available();

  /// The offers of the store, monthly and yearly, with their prices and
  /// trial; empty when the store knows none.
  Future<List<SubscriptionOffer>> offers();

  /// The purchases the store reports: the person's own, the ones restored,
  /// and the ones left unfinished by an earlier opening.
  Stream<List<StorePurchase>> get purchases;

  /// Starts the purchase of [offer]; the result comes by [purchases].
  Future<void> buy(SubscriptionOffer offer);

  /// Asks the store for the purchases of this account again, on the person's
  /// gesture; they come by [purchases].
  Future<void> restore();

  /// Takes up what the store left unfinished, without asking the person
  /// anything: the purchases come by [purchases].
  Future<void> resume();

  /// Tells the store the transaction is done (after the relay's `200`).
  Future<void> complete(StorePurchase purchase);

  /// Where the person manages or cancels the subscription: a page of the
  /// store, opened in the system.
  Uri get manageAddress;
}
