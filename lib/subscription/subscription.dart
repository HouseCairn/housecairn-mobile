// SPDX-License-Identifier: AGPL-3.0-only

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/notifier.dart';
import '../data/repository.dart';
import '../l10n/app_localizations.dart';
import '../sync/family/entitlement.dart';
import '../sync/family/family_sync.dart' show FamilySyncResult;
import '../sync/family/relay_transport.dart' show RelayRateLimited;
import '../sync/family/space_relay.dart' show RelayRefused;
import '../sync/server_http.dart' show ServerHttpException;
import 'billing.dart';

/// Where a purchase is sent: the relay of this phone's family and the space.
typedef SubscriptionTarget = ({Uint8List space, EntitlementRelay relay});

/// What the subscription screen tells the person of what just happened.
enum SubscriptionMessage {
  /// The relay took the purchase: the space is paid.
  subscribed,

  /// The store holds the purchase (a parent must approve it, a payment is
  /// slow): it counts once the store confirms.
  pending,

  /// The person closed the store's sheet.
  canceled,

  /// Nothing to restore for this store account.
  nothingToRestore,

  /// The purchase is attached to another family space (`409`): this space
  /// is not paid by it.
  conflict,

  /// The relay does not accept the purchase (`400`).
  rejected,

  /// The relay could not be reached: the purchase is kept by the store and
  /// is sent again at the next opening.
  offline,

  /// The store or the app failed for another reason.
  failed,

  /// There is no family space on this phone to attach the purchase to.
  needsFamily,
}

/// The subscription of Family sync as the app lives it (lot 7,
/// docs/adr/0006-subscription.md): what the relay says of the space after
/// each round, the purchase and the restoring through the store, and the
/// notices of the end of a subscription.
///
/// The relay decides: the app sends the proof of a purchase and shows what
/// the relay answers (the answer of `POST …/entitlement`, then `entitlement`
/// of the head at each round). A transaction is finished at the store only
/// after the relay's `200`; until then the store gives it again at each
/// opening, which is how a purchase the relay did not confirm is taken up
/// again. The phone's own data is never touched by any state.
class SubscriptionController extends ChangeNotifier {
  SubscriptionController({
    required this.repository,
    required this.target,
    required this.syncNow,
    required this.now,
    this.billing,
    this.notifier,
    this.words,
    this.settle = const Duration(seconds: 3),
  });

  final Repository repository;

  /// The store of the phone; `null` where there is none (the `foss` build,
  /// tests that buy nothing).
  final StoreBilling? billing;

  /// The relay and the space of this phone's family; `null` outside one.
  final Future<SubscriptionTarget?> Function() target;

  /// Runs a round of the family sync, to send what waited for the payment.
  final Future<void> Function() syncNow;

  final DateTime Function() now;
  final Notifier? notifier;

  /// The words of the notifications, in the language of the phone.
  final AppLocalizations? Function()? words;

  /// How long a restoring waits for the store to answer before it says there
  /// was nothing to restore.
  final Duration settle;

  /// What the relay last said of the space, kept between two openings;
  /// `null` before any round.
  Entitlement? entitlement;

  /// Whether the person is shown the way to pay: the relay asks for payment.
  /// On a relay that asks for none (a family that hosts its own), nothing of
  /// the subscription is shown.
  bool get asked => entitlement?.required ?? false;

  /// Whether this build can buy: a store is there. The `foss` build has none.
  bool get canBuy => billing != null;

  List<SubscriptionOffer> offers = const [];
  bool storeAvailable = false;
  bool loadingOffers = false;

  /// A purchase or a restoring is under way.
  bool busy = false;

  SubscriptionMessage? message;

  StreamSubscription<List<StorePurchase>>? _listening;
  bool _asked = false;
  bool _handled = false;

  /// Completed by the first purchase the store reports while a restoring
  /// waits.
  Completer<void>? _answer;

  /// The purchases being sent to the relay, one batch after the other.
  Future<void>? _handling;

  /// Reads what the phone kept of the subscription and listens to the store.
  /// At the opening of the app.
  Future<void> load() async {
    entitlement = await repository.entitlementSeen();
    notifyListeners();
    final store = billing;
    if (store != null && _listening == null) {
      _listening = store.purchases.listen(
        // One batch of purchases after the other, so that a restoring can
        // wait for what the relay answers to them.
        (purchases) => _handling = (_handling ?? Future<void>.value()).then(
          (_) => _receive(purchases),
        ),
        onError: (Object _) {
          message = SubscriptionMessage.failed;
          busy = false;
          notifyListeners();
        },
      );
      // What the store left unfinished (a purchase the relay did not confirm
      // before the app closed) is taken up again, while the space needs it.
      if (entitlement == null || !(entitlement!.paid)) {
        try {
          await store.resume();
        } on Object {
          // The store is out of reach: the next opening tries again.
        }
      }
    }
    await rescheduleNotices();
  }

  @override
  void dispose() {
    unawaited(_listening?.cancel());
    super.dispose();
  }

  /// A round of the sync ended: what the head said of the space is shown
  /// and kept.
  Future<void> noteRound(FamilySyncResult result) async {
    final seen = result.entitlement;
    if (seen == null) return;
    await note(seen);
  }

  /// Keeps [seen] as the state of the space.
  Future<void> note(Entitlement seen) async {
    final changed = entitlement != seen;
    entitlement = seen;
    await repository.setEntitlementSeen(seen);
    if (changed) notifyListeners();
    await rescheduleNotices();
  }

  /// The phone left its family: nothing of the space's subscription is kept
  /// or shown, and no notice stays scheduled. A purchase stays the store
  /// account's.
  Future<void> forget() async {
    entitlement = null;
    message = null;
    busy = false;
    notifyListeners();
    await rescheduleNotices();
  }

  /// Loads the offers of the store, for the screen.
  Future<void> loadOffers() async {
    final store = billing;
    if (store == null || loadingOffers) return;
    loadingOffers = true;
    notifyListeners();
    try {
      storeAvailable = await store.available();
      offers = storeAvailable ? await store.offers() : const [];
    } on Object {
      storeAvailable = false;
      offers = const [];
    } finally {
      loadingOffers = false;
      notifyListeners();
    }
  }

  /// Starts the purchase of [offer]; the store's sheet is shown over the app
  /// and the result comes back through the stream of purchases.
  Future<void> buy(SubscriptionOffer offer) async {
    final store = billing;
    if (store == null || busy) return;
    busy = true;
    _asked = true;
    message = null;
    notifyListeners();
    try {
      await store.buy(offer);
    } on Object {
      busy = false;
      message = SubscriptionMessage.failed;
      notifyListeners();
    }
  }

  /// Restores the purchases of the store account: each one is sent to the
  /// relay, which attaches it to this space or refuses it.
  Future<void> restore() async {
    final store = billing;
    if (store == null || busy) return;
    busy = true;
    _asked = true;
    _handled = false;
    message = null;
    notifyListeners();
    try {
      final answered = Completer<void>();
      _answer = answered;
      await store.restore();
      // The purchases come by the stream; none by the end of the wait is
      // nothing to restore.
      await Future.any([answered.future, Future<void>.delayed(settle)]);
      await _handling;
      if (!_handled) message = SubscriptionMessage.nothingToRestore;
    } on Object {
      message = SubscriptionMessage.failed;
    } finally {
      busy = false;
      _asked = false;
      notifyListeners();
    }
  }

  Future<void> _receive(List<StorePurchase> purchases) async {
    for (final purchase in purchases) {
      _handled = true;
      if (_answer case final waiting? when !waiting.isCompleted) {
        waiting.complete();
      }
      switch (purchase.state) {
        case PurchaseState.pending:
          message = SubscriptionMessage.pending;
          busy = false;
        case PurchaseState.canceled:
          if (_asked) message = SubscriptionMessage.canceled;
          busy = false;
          await _finish(purchase);
        case PurchaseState.error:
          if (_asked) message = SubscriptionMessage.failed;
          busy = false;
          await _finish(purchase);
        case PurchaseState.purchased:
        case PurchaseState.restored:
          await _attach(purchase);
      }
      notifyListeners();
    }
  }

  /// Sends the proof of [purchase] to the relay and finishes the transaction
  /// at the store once the relay said `200`.
  Future<void> _attach(StorePurchase purchase) async {
    final asked = _asked;
    void say(SubscriptionMessage m) {
      // A purchase taken up silently at the opening says nothing when it
      // fails again: the person did not ask.
      if (asked || m == SubscriptionMessage.subscribed) message = m;
    }

    try {
      final proof = purchase.proof;
      if (proof == null) {
        say(SubscriptionMessage.failed);
        return;
      }
      final to = await target();
      if (to == null) {
        // The purchase waits at the store until this phone is in a family.
        say(SubscriptionMessage.needsFamily);
        return;
      }
      final EntitlementAnswer answer;
      try {
        answer = await to.relay.sendEntitlement(to.space, proof);
      } on RelayRateLimited {
        say(SubscriptionMessage.offline);
        return;
      } on RelayRefused catch (e) {
        say(switch (e.code) {
          'conflict' => SubscriptionMessage.conflict,
          'bad_request' => SubscriptionMessage.rejected,
          'unavailable' => SubscriptionMessage.offline,
          _ => SubscriptionMessage.failed,
        });
        return;
      } on ServerHttpException {
        say(SubscriptionMessage.offline);
        return;
      }
      // The relay took it: shown now, confirmed by the head at the next
      // round, and the transaction is finished at the store.
      await note(
        Entitlement(
          required: true,
          state: answer.state,
          expires: answer.expires,
        ),
      );
      await _finish(purchase);
      say(SubscriptionMessage.subscribed);
      // What waited for the payment goes now.
      unawaited(syncNow());
    } finally {
      busy = false;
    }
  }

  /// Finishes the transaction at the store. A store that refuses leaves it
  /// for the next opening: the relay answers a purchase it already has with
  /// the same `200`.
  Future<void> _finish(StorePurchase purchase) async {
    try {
      await billing?.complete(purchase);
    } on Object {
      // Given again at the next opening.
    }
  }

  // ---------- the notices of the end of a subscription ----------

  /// The ids of the two local notifications of the end of a subscription,
  /// above any id the reminders take.
  @visibleForTesting
  static const sevenDaysId = 2147480001;
  @visibleForTesting
  static const oneDayId = 2147480002;

  /// What the banner says now.
  EntitlementNotice get notice =>
      entitlement?.notice(now()) ?? EntitlementNotice.none;

  /// Schedules the notices at seven days and at one day before the deletion
  /// of a space that is read only, and cancels them otherwise. The banner
  /// is the other half: it does not depend on the permission to notify.
  /// Called after each round and each rescheduling of the reminders (which
  /// cancel every notification before they set theirs).
  Future<void> rescheduleNotices() async {
    final n = notifier;
    final text = words?.call();
    if (n == null) return;
    try {
      await n.cancel(sevenDaysId);
      await n.cancel(oneDayId);
      final seen = entitlement;
      final end = seen?.deleteAfter;
      if (text == null || seen == null || !seen.readOnly || end == null) return;
      if (!await n.permitted()) return;
      final at7 = end.subtract(const Duration(days: 7));
      final at1 = end.subtract(const Duration(days: 1));
      final current = now();
      if (at7.isAfter(current)) {
        await n.schedule(
          id: sevenDaysId,
          title: text.subscriptionNoticeTitle,
          body: text.subscriptionNoticeSevenDays,
          at: at7.toLocal(),
          channel: text.remindersChannel,
        );
      }
      if (at1.isAfter(current)) {
        await n.schedule(
          id: oneDayId,
          title: text.subscriptionNoticeTitle,
          body: text.subscriptionNoticeOneDay,
          at: at1.toLocal(),
          channel: text.remindersChannel,
        );
      }
    } on Object {
      // A phone that refuses notifications keeps the banner.
    }
  }
}
