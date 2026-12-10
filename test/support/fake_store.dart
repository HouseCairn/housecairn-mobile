// SPDX-License-Identifier: AGPL-3.0-only

// A fake store for the tests of the subscription (lot 7): the offers it
// lists, the purchases it reports, the transactions the app finishes. It
// plays the part of the App Store or Google Play; nothing of a real store
// is reached.

import 'dart:async';

import 'package:housecairn_mobile/subscription/billing.dart';
import 'package:housecairn_mobile/sync/family/entitlement.dart';

class FakeStore implements StoreBilling {
  FakeStore({this.kind = StoreKind.apple});

  final StoreKind kind;

  bool isAvailable = true;

  /// The offers listed, as a store describes them (its words, its price).
  List<SubscriptionOffer> listed = [
    const SubscriptionOffer(
      id: FamilySyncProducts.appleMonthly,
      store: StoreKind.apple,
      period: StorePeriod(1, PeriodUnit.month),
      price: '0,99 €',
      trial: StorePeriod(14, PeriodUnit.day),
      handle: 'monthly',
    ),
    const SubscriptionOffer(
      id: FamilySyncProducts.appleYearly,
      store: StoreKind.apple,
      period: StorePeriod(1, PeriodUnit.year),
      price: '9,99 €',
      trial: StorePeriod(14, PeriodUnit.day),
      handle: 'yearly',
    ),
  ];

  final _controller = StreamController<List<StorePurchase>>.broadcast();

  /// What a purchase of an offer makes: the purchases the store reports
  /// (`PurchaseState.purchased` with a proof, by default).
  List<StorePurchase> Function(SubscriptionOffer offer)? onBuy;

  /// What a restoring reports.
  List<StorePurchase> restored = const [];

  /// What the store left unfinished and gives again at an opening.
  List<StorePurchase> unfinished = const [];

  /// The calls, in order: `buy:<id>`, `restore`, `resume`, `complete:<proof>`.
  final calls = <String>[];

  /// The transactions the app finished.
  final completed = <StorePurchase>[];

  /// Makes the next `complete` fail, as a store that refuses.
  bool failComplete = false;

  /// Runs just before a transaction is finished.
  void Function()? beforeComplete;

  /// A proof of Apple, as a store would give it (three parts).
  static StorePurchase apple(
    String name, {
    PurchaseState state = PurchaseState.purchased,
  }) => StorePurchase(
    state: state,
    proof: AppleProof('header.$name.signature'),
    handle: name,
  );

  static StorePurchase google(
    String token, {
    PurchaseState state = PurchaseState.purchased,
  }) => StorePurchase(
    state: state,
    proof: GoogleProof(product: FamilySyncProducts.google, token: token),
    handle: token,
  );

  static StorePurchase without(PurchaseState state) =>
      StorePurchase(state: state, handle: state.name);

  void emit(List<StorePurchase> purchases) => _controller.add(purchases);

  @override
  Future<bool> available() async => isAvailable;

  @override
  Future<List<SubscriptionOffer>> offers() async => listed;

  @override
  Stream<List<StorePurchase>> get purchases => _controller.stream;

  @override
  Future<void> buy(SubscriptionOffer offer) async {
    calls.add('buy:${offer.id}');
    final made = onBuy?.call(offer) ?? [apple('bought-${offer.id}')];
    scheduleMicrotask(() => emit(made));
  }

  @override
  Future<void> restore() async {
    calls.add('restore');
    if (restored.isNotEmpty) scheduleMicrotask(() => emit(restored));
  }

  @override
  Future<void> resume() async {
    calls.add('resume');
    if (unfinished.isNotEmpty) scheduleMicrotask(() => emit(unfinished));
  }

  @override
  Future<void> complete(StorePurchase purchase) async {
    beforeComplete?.call();
    if (failComplete) throw StateError('the store refuses');
    completed.add(purchase);
    final proof = purchase.proof;
    calls.add('complete:${proof?.toJson()['jws'] ?? proof?.toJson()['token']}');
  }

  @override
  Uri get manageAddress => Uri.parse('https://example.com/manage');

  Future<void> close() => _controller.close();
}
