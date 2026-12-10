// SPDX-License-Identifier: AGPL-3.0-only

import 'dart:async';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, visibleForTesting;
import 'package:flutter/services.dart' show appFlavor;
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:in_app_purchase_storekit/in_app_purchase_storekit.dart';
import 'package:in_app_purchase_storekit/store_kit_2_wrappers.dart';

import '../sync/family/entitlement.dart';
import 'billing.dart';

/// The store of this build: the App Store on iOS, Google Play on the `play`
/// Android build; `null` on the `foss` build (no Play Billing in it, so
/// nothing to buy with: a family there uses a relay it hosts itself, or a
/// Housecairn server, docs/adr/0006-subscription.md) and on any other
/// platform.
StoreBilling? systemStoreBilling() {
  switch (defaultTargetPlatform) {
    case TargetPlatform.iOS:
      return InAppBilling();
    case TargetPlatform.android:
      return appFlavor == 'foss' ? null : InAppBilling();
    default:
      return null;
  }
}

/// [StoreBilling] over the `in_app_purchase` package: StoreKit 2 on iOS,
/// Play Billing on Android.
///
/// The app sets neither `appAccountToken` (Apple) nor `obfuscatedAccountId`
/// (Google): the purchase param carries no user name, so that the stores
/// never learn the id of the space (docs/adr/0006-subscription.md).
class InAppBilling implements StoreBilling {
  InAppBilling({this._store, TargetPlatform? platform})
    : _platform = platform ?? defaultTargetPlatform;

  InAppPurchase? _store;
  final TargetPlatform _platform;

  InAppPurchase get _iap => _store ??= InAppPurchase.instance;

  bool get _apple => _platform == TargetPlatform.iOS;

  Set<String> get _products =>
      _apple ? FamilySyncProducts.apple : const {FamilySyncProducts.google};

  @override
  Future<bool> available() async {
    try {
      return await _iap.isAvailable();
    } on Object {
      return false;
    }
  }

  @override
  Future<List<SubscriptionOffer>> offers() async {
    final response = await _iap.queryProductDetails(_products);
    return _apple
        ? await _appleOffers(response.productDetails)
        : _googleOffers(response.productDetails);
  }

  Future<List<SubscriptionOffer>> _appleOffers(
    List<ProductDetails> details,
  ) async {
    final offers = <SubscriptionOffer>[];
    for (final detail in details) {
      if (detail is! AppStoreProduct2Details) continue;
      final period = _appleOf(
        detail.sk2Product.subscription?.subscriptionPeriod,
      );
      if (period == null) continue;
      var trial = _appleTrial(detail.sk2Product.subscription);
      if (trial != null) {
        // Only a person who has not had it yet is offered the trial.
        try {
          if (!await SK2Product.isIntroductoryOfferEligible(detail.id)) {
            trial = null;
          }
        } on Object {
          trial = null;
        }
      }
      offers.add(
        SubscriptionOffer(
          id: detail.id,
          store: StoreKind.apple,
          period: period,
          price: detail.price,
          trial: trial,
          handle: detail,
        ),
      );
    }
    return _ordered(offers);
  }

  static StorePeriod? _appleOf(SK2SubscriptionPeriod? period) {
    if (period == null || period.value < 1) return null;
    return StorePeriod(period.value, switch (period.unit) {
      SK2SubscriptionPeriodUnit.day => PeriodUnit.day,
      SK2SubscriptionPeriodUnit.week => PeriodUnit.week,
      SK2SubscriptionPeriodUnit.month => PeriodUnit.month,
      SK2SubscriptionPeriodUnit.year => PeriodUnit.year,
    });
  }

  /// The free introductory offer of the product, as StoreKit describes it.
  static StorePeriod? _appleTrial(SK2SubscriptionInfo? info) {
    for (final offer
        in info?.promotionalOffers ?? const <SK2SubscriptionOffer>[]) {
      if (offer.type != SK2SubscriptionOfferType.introductory ||
          offer.paymentMode != SK2SubscriptionOfferPaymentMode.freeTrial) {
        continue;
      }
      final period = _appleOf(offer.period);
      if (period == null) continue;
      return StorePeriod(period.count * offer.periodCount, period.unit);
    }
    return null;
  }

  List<SubscriptionOffer> _googleOffers(List<ProductDetails> details) {
    // One `GooglePlayProductDetails` per offer of the product: the base
    // plan alone, or the base plan with an offer (the free trial). The
    // price and the period are those of the recurring phase of the base
    // plan; the trial is a free phase of an offer, present only when the
    // store gives this person one.
    final plans = <String, _GooglePlan>{};
    for (final detail in details) {
      if (detail is! GooglePlayProductDetails) continue;
      final index = detail.subscriptionIndex;
      final listed = detail.productDetails.subscriptionOfferDetails;
      if (index == null || listed == null || index >= listed.length) continue;
      final offer = listed[index];
      final plan = plans.putIfAbsent(offer.basePlanId, _GooglePlan.new);
      if (offer.offerId == null) plan.base = detail;
      final trial = _googleTrial(offer);
      if (trial != null) {
        plan.withTrial = detail;
        plan.trial = trial;
      }
    }
    final offers = <SubscriptionOffer>[];
    for (final MapEntry(:key, :value) in plans.entries) {
      final detail = value.base ?? value.withTrial;
      if (detail == null) continue;
      final offer = detail
          .productDetails
          .subscriptionOfferDetails![detail.subscriptionIndex!];
      final recurring = offer.pricingPhases
          .where((p) => p.recurrenceMode == RecurrenceMode.infiniteRecurring)
          .lastOrNull;
      final period = StorePeriod.parse(recurring?.billingPeriod);
      if (recurring == null || period == null) continue;
      offers.add(
        SubscriptionOffer(
          id: key,
          store: StoreKind.google,
          period: period,
          price: recurring.formattedPrice,
          trial: value.trial,
          // The offer with the trial when there is one: buying it is the
          // trial, then the plan.
          handle: value.withTrial ?? detail,
        ),
      );
    }
    return _ordered(offers);
  }

  static StorePeriod? _googleTrial(SubscriptionOfferDetailsWrapper offer) {
    for (final phase in offer.pricingPhases) {
      if (phase.priceAmountMicros != 0 ||
          phase.recurrenceMode != RecurrenceMode.finiteRecurring) {
        continue;
      }
      final period = StorePeriod.parse(phase.billingPeriod);
      if (period == null) continue;
      return StorePeriod(period.count * phase.billingCycleCount, period.unit);
    }
    return null;
  }

  /// Monthly first, then yearly, then any other.
  static List<SubscriptionOffer> _ordered(List<SubscriptionOffer> offers) =>
      [...offers]..sort((a, b) => _rank(a).compareTo(_rank(b)));

  static int _rank(SubscriptionOffer o) => o.monthly ? 0 : (o.yearly ? 1 : 2);

  /// The param of a purchase of [details]: the product and nothing else, no
  /// name for the person's account (`applicationUserName` is the
  /// `appAccountToken` of Apple and the `obfuscatedAccountId` of Google).
  @visibleForTesting
  static PurchaseParam purchaseParamOf(ProductDetails details) =>
      details is GooglePlayProductDetails
      ? GooglePlayPurchaseParam(productDetails: details)
      : PurchaseParam(productDetails: details);

  @override
  Stream<List<StorePurchase>> get purchases => _iap.purchaseStream.map(
    (list) => [for (final details in list) _purchaseOf(details)],
  );

  StorePurchase _purchaseOf(PurchaseDetails details) {
    final state = switch (details.status) {
      PurchaseStatus.pending => PurchaseState.pending,
      PurchaseStatus.purchased => PurchaseState.purchased,
      PurchaseStatus.restored => PurchaseState.restored,
      PurchaseStatus.canceled => PurchaseState.canceled,
      PurchaseStatus.error => PurchaseState.error,
    };
    final data = details.verificationData.serverVerificationData;
    final EntitlementProof? proof;
    if (state != PurchaseState.purchased && state != PurchaseState.restored) {
      proof = null;
    } else if (_apple) {
      // StoreKit 2: the signed transaction (a JWS, three parts). A receipt
      // of StoreKit 1 is not one: the relay would refuse it.
      proof = RegExp(r'^[\w-]+\.[\w-]+\.[\w-]+$').hasMatch(data)
          ? AppleProof(data)
          : null;
    } else {
      proof = data.isEmpty
          ? null
          : GoogleProof(product: details.productID, token: data);
    }
    return StorePurchase(
      state: state,
      proof: proof,
      error: details.error?.code,
      handle: details,
    );
  }

  @override
  Future<void> buy(SubscriptionOffer offer) async {
    final details = offer.handle as ProductDetails;
    await _iap.buyNonConsumable(purchaseParam: purchaseParamOf(details));
  }

  @override
  Future<void> restore() => _iap.restorePurchases();

  @override
  Future<void> resume() async {
    // StoreKit gives the unfinished transactions by itself when the stream
    // is listened to, and `restorePurchases` there asks the person to sign
    // in: only Play Billing is asked, which never prompts.
    if (!_apple) await _iap.restorePurchases();
  }

  @override
  Future<void> complete(StorePurchase purchase) =>
      _iap.completePurchase(purchase.handle as PurchaseDetails);

  @override
  Uri get manageAddress => _apple
      ? Uri.parse('https://apps.apple.com/account/subscriptions')
      : Uri.https('play.google.com', '/store/account/subscriptions', {
          'sku': FamilySyncProducts.google,
          'package': 'app.housecairn.mobile',
        });
}

/// The offers of one base plan of Google Play, while they are read.
class _GooglePlan {
  GooglePlayProductDetails? base;
  GooglePlayProductDetails? withTrial;
  StorePeriod? trial;
}
