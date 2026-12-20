// SPDX-License-Identifier: AGPL-3.0-only

import 'dart:async';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../design/theme.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import '../l10n/app_localizations.dart';
import '../subscription/billing.dart';
import '../subscription/subscription.dart';
import '../sync/family/entitlement.dart';
import '../sync/mode.dart';
import '../version.dart';
import 'legal_links.dart';
import 'state.dart';

// The subscription to Family sync in the app (lot 7,
// docs/adr/0006-subscription.md): the screen where it is bought and
// restored, the banner that says a space is read only, and the line of
// Settings that leads to the screen. Prices, periods and the free trial are
// the store's words; the app writes none of them.

/// A length of one period after "per": "month", "3 months".
String periodUnitText(AppLocalizations l10n, StorePeriod period) =>
    switch (period.unit) {
      PeriodUnit.day => l10n.periodUnitDay(period.count),
      PeriodUnit.week => l10n.periodUnitWeek(period.count),
      PeriodUnit.month => l10n.periodUnitMonth(period.count),
      PeriodUnit.year => l10n.periodUnitYear(period.count),
    };

/// A length of time in words: "14 days".
String periodLengthText(AppLocalizations l10n, StorePeriod period) =>
    switch (period.unit) {
      PeriodUnit.day => l10n.periodLengthDay(period.count),
      PeriodUnit.week => l10n.periodLengthWeek(period.count),
      PeriodUnit.month => l10n.periodLengthMonth(period.count),
      PeriodUnit.year => l10n.periodLengthYear(period.count),
    };

/// "€0.99 per month", from what the store gave.
String offerLine(AppLocalizations l10n, SubscriptionOffer offer) =>
    l10n.subscriptionPer(offer.price, periodUnitText(l10n, offer.period));

/// What the state of the subscription says, in one sentence.
String entitlementText(AppLocalizations l10n, Entitlement seen) {
  String date(DateTime d) =>
      DateFormat.yMMMd(l10n.localeName).format(d.toLocal());
  return switch (seen.state) {
    EntitlementState.active =>
      seen.expires == null
          ? l10n.subscriptionStateActiveNoDate
          : l10n.subscriptionStateActive(date(seen.expires!)),
    EntitlementState.grace => l10n.subscriptionStateGrace,
    EntitlementState.expired => l10n.subscriptionStateExpired,
    EntitlementState.refunded => l10n.subscriptionStateRefunded,
    EntitlementState.none => l10n.subscriptionStateNone,
  };
}

/// The words of what just happened to a purchase.
String subscriptionMessageText(
  AppLocalizations l10n,
  SubscriptionMessage message,
) => switch (message) {
  SubscriptionMessage.subscribed => l10n.subscriptionMessageSubscribed,
  SubscriptionMessage.pending => l10n.subscriptionMessagePending,
  SubscriptionMessage.canceled => l10n.subscriptionMessageCanceled,
  SubscriptionMessage.nothingToRestore =>
    l10n.subscriptionMessageNothingToRestore,
  SubscriptionMessage.conflict => l10n.subscriptionMessageConflict,
  SubscriptionMessage.rejected => l10n.subscriptionMessageRejected,
  SubscriptionMessage.offline => l10n.subscriptionMessageOffline,
  SubscriptionMessage.failed => l10n.subscriptionMessageFailed,
  SubscriptionMessage.needsFamily => l10n.subscriptionMessageNeedsFamily,
};

/// The line of the deletion of a read-only space, with the days left; `null`
/// when the relay gave no date.
String? deletionText(AppLocalizations l10n, Entitlement seen, DateTime now) {
  final days = seen.daysLeft(now);
  return days == null ? null : l10n.subscriptionDeleteIn(days);
}

/// The row of Settings in the family that opens the subscription; shown
/// only when the relay asks for one.
class SubscriptionRow extends StatelessWidget {
  const SubscriptionRow({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final l10n = AppLocalizations.of(context);
    final subscription = state.subscription;
    final seen = subscription.entitlement;
    if (seen == null || !seen.required) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: subscription,
      builder: (context, _) => HcRow(
        key: const Key('subscription-row'),
        title: l10n.subscriptionTitle,
        text: seen.paid
            ? l10n.subscriptionRowActive
            : seen.state == EntitlementState.none
            ? l10n.subscriptionRowNone
            : l10n.subscriptionRowReadOnly,
        onTap: () =>
            Navigator.of(context)
                .push(hcRouteOf<void>(const SubscriptionScreen())),
      ),
    );
  }
}

/// The line above the bar of sections when the family space is read only:
/// what it means, how long the relay keeps the space, and that the data of
/// the phone stays. At seven days and at one day before the deletion it
/// says so with the days left. It opens [SubscriptionScreen].
class SubscriptionBanner extends StatelessWidget {
  const SubscriptionBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final l10n = AppLocalizations.of(context);
    if (state.syncMode != SyncMode.relay) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: state.subscription,
      builder: (context, _) {
        final subscription = state.subscription;
        final seen = subscription.entitlement;
        final notice = subscription.notice;
        if (seen == null || notice == EntitlementNotice.none) {
          return const SizedBox.shrink();
        }
        final lines = [
          seen.state == EntitlementState.none
              ? l10n.subscriptionBannerNone
              : l10n.subscriptionBannerEnded,
          ?deletionText(l10n, seen, subscription.now()),
        ];
        final urgent =
            notice == EntitlementNotice.sevenDays ||
            notice == EntitlementNotice.oneDay;
        return Semantics(
          key: const Key('subscription-banner'),
          button: true,
          liveRegion: true,
          child: Material(
            color: urgent ? HcColors.dangerSoft : HcColors.warningSoft,
            child: InkWell(
              onTap: () =>
                  Navigator.of(context)
                      .push(hcRouteOf<void>(const SubscriptionScreen())),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: HcLayout.touchTarget,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: HcSpace.s4,
                    vertical: HcSpace.s2,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final line in lines)
                        Text(
                          line,
                          style: HcText.body.copyWith(
                            color: urgent ? HcColors.danger : HcColors.warning,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// The subscription to Family sync: its state, the offers of the store with
/// their price and trial, the purchase, the restoring, and the page of the
/// store where it is managed. Nothing here is a price of the app's own.
///
/// With [onContinue] it is the first step of Family sync, before the family
/// space is started or joined: the plans, then Continue. A purchase made
/// there waits for the space ([SubscriptionController.attachHeld]).
///
/// No state is a page with nothing to do: the plans, or what stops them
/// with the action that goes on (Try again, Restore, Continue).
class SubscriptionScreen extends StatefulWidget {
  const SubscriptionScreen({super.key, this.onContinue});

  /// Goes on to the start or the join of a family space.
  final VoidCallback? onContinue;

  @override
  State<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends State<SubscriptionScreen> {
  bool _offersAsked = false;

  bool get _setup => widget.onContinue != null;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _askOffers(AppScope.of(context).subscription);
  }

  /// Reads the offers of the store once the plans are to be shown: before
  /// the space ([_setup]), before the first word of the relay, or once the
  /// relay asks for a subscription, even after the screen opened.
  void _askOffers(SubscriptionController sub) {
    if (_offersAsked || !sub.canBuy) return;
    final seen = sub.entitlement;
    if (!_setup && seen != null && !seen.required) return;
    _offersAsked = true;
    // After this frame: loading tells the screen, which is being built.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => unawaited(sub.loadOffers()),
    );
  }

  Future<void> _manage(AppState state, SubscriptionController sub) async {
    final address = sub.billing?.manageAddress;
    if (address != null) await state.openUrl(address);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = AppScope.of(context);
    final sub = state.subscription;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.subscriptionTitle)),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: sub,
          builder: (context, _) {
            _askOffers(sub);
            final seen = sub.entitlement;
            final message = sub.message;
            final notAsked = !_setup && seen != null && !seen.required;
            final card = !_setup && seen != null;
            return ListView(
              padding: const EdgeInsets.all(HcSpace.s4),
              children: [
                Text(l10n.subscriptionIntro, style: HcText.body),
                const SizedBox(height: HcSpace.s4),
                if (notAsked) ...[
                  Text(
                    l10n.subscriptionNotAsked,
                    key: const Key('subscription-not-asked'),
                    style: HcText.body,
                  ),
                  const SizedBox(height: HcSpace.s3),
                  const LegalLinks(prefix: 'subscription'),
                ] else ...[
                  if (!_setup && seen != null)
                    _StateCard(seen: seen, now: sub.now()),
                  if (message != null) ...[
                    if (card) const SizedBox(height: HcSpace.s3),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        subscriptionMessageText(l10n, message),
                        key: const Key('subscription-message'),
                        style: HcText.body.copyWith(
                          color:
                              message == SubscriptionMessage.subscribed ||
                                  message == SubscriptionMessage.offline ||
                                  message == SubscriptionMessage.pending ||
                                  message == SubscriptionMessage.canceled ||
                                  message ==
                                      SubscriptionMessage.nothingToRestore ||
                                  message == SubscriptionMessage.needsFamily
                              ? HcColors.text
                              : HcColors.danger,
                        ),
                      ),
                    ),
                    if (message == SubscriptionMessage.rejected ||
                        message == SubscriptionMessage.conflict)
                      HcLink(
                        l10n.subscriptionContact,
                        key: const Key('subscription-contact'),
                        onTap: () => state.openUrl(supportUri),
                      ),
                  ],
                  if (card || message != null)
                    const SizedBox(height: HcSpace.s4),
                  if (!sub.canBuy) ...[
                    Text(
                      l10n.subscriptionNoStore,
                      key: const Key('subscription-no-store'),
                      style: HcText.body,
                    ),
                    const SizedBox(height: HcSpace.s3),
                    const LegalLinks(prefix: 'subscription'),
                  ] else
                    ..._store(context, l10n, state, sub, seen),
                ],
                if (_setup) ...[
                  const SizedBox(height: HcSpace.s5),
                  Text(l10n.subscriptionContinueHelp, style: HcText.body),
                  const SizedBox(height: HcSpace.s2),
                  FilledButton(
                    key: const Key('subscription-continue'),
                    onPressed: sub.busy ? null : widget.onContinue,
                    child: Text(l10n.subscriptionContinue),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  List<Widget> _store(
    BuildContext context,
    AppLocalizations l10n,
    AppState state,
    SubscriptionController sub,
    Entitlement? seen,
  ) {
    final paid = seen?.paid ?? false;
    // The person already bought and the store holds it: no offer, whether it
    // waits to be activated or was refused. Restoring and the store's page
    // stay.
    if (sub.unsettled && !paid) {
      return [
        OutlinedButton(
          key: const Key('subscription-restore'),
          onPressed: sub.busy ? null : sub.restore,
          child: Text(l10n.subscriptionRestore),
        ),
        const SizedBox(height: HcSpace.s3),
        HcLink(l10n.subscriptionManage, onTap: () => _manage(state, sub)),
      ];
    }
    if (sub.loadingOffers || !sub.offersRead) {
      return [
        Semantics(
          liveRegion: true,
          child: Text(
            l10n.subscriptionLoading,
            key: const Key('subscription-loading'),
            style: HcText.body,
          ),
        ),
        const SizedBox(height: HcSpace.s3),
        const LegalLinks(prefix: 'subscription'),
      ];
    }
    final offered = sub.storeAvailable && sub.offers.isNotEmpty && !paid;
    final missing = !sub.storeAvailable || sub.offers.isEmpty;
    return [
      if (!sub.storeAvailable)
        Text(
          l10n.subscriptionStoreUnavailable,
          key: const Key('subscription-store-unavailable'),
          style: HcText.body,
        )
      else if (sub.offers.isEmpty)
        Text(
          l10n.subscriptionNoOffers,
          key: const Key('subscription-no-offers'),
          style: HcText.body,
        )
      else if (!paid)
        for (final offer in sub.offers) ...[
          _OfferCard(offer: offer, busy: sub.busy, onBuy: () => sub.buy(offer)),
          const SizedBox(height: HcSpace.s3),
        ],
      // What stops the plans is said with the action that may bring them.
      if (missing) ...[
        const SizedBox(height: HcSpace.s2),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: OutlinedButton(
            key: const Key('subscription-retry'),
            onPressed: sub.busy ? null : sub.loadOffers,
            child: Text(l10n.subscriptionRetry),
          ),
        ),
        const SizedBox(height: HcSpace.s3),
      ],
      // What App Review Guideline 3.1.2 asks next to the offers, before the
      // purchase: that the subscription renews by itself until it is
      // cancelled in the store, and the privacy policy and the terms of use.
      if (offered) ...[
        Text(
          l10n.subscriptionRenewal,
          key: const Key('subscription-renewal'),
          style: HcText.body,
        ),
        const SizedBox(height: HcSpace.s2),
      ],
      const LegalLinks(prefix: 'subscription'),
      const SizedBox(height: HcSpace.s2),
      Text(l10n.subscriptionRestoreHelp, style: HcText.body),
      const SizedBox(height: HcSpace.s2),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: OutlinedButton(
          key: const Key('subscription-restore'),
          onPressed: sub.busy ? null : sub.restore,
          child: Text(l10n.subscriptionRestore),
        ),
      ),
      const SizedBox(height: HcSpace.s3),
      HcLink(l10n.subscriptionManage, onTap: () => _manage(state, sub)),
    ];
  }
}

/// The state of the space as the relay said it, with the days before the
/// deletion of a read-only space.
class _StateCard extends StatelessWidget {
  const _StateCard({required this.seen, required this.now});

  final Entitlement seen;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return HcCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            liveRegion: true,
            child: Text(
              entitlementText(l10n, seen),
              key: const Key('subscription-state'),
              style: HcText.cardTitle,
            ),
          ),
          if (deletionText(l10n, seen, now) case final line?) ...[
            const SizedBox(height: HcSpace.s2),
            Text(
              line,
              key: const Key('subscription-deletion'),
              style: HcText.body,
            ),
          ] else if (seen.readOnly) ...[
            const SizedBox(height: HcSpace.s2),
            Text(l10n.subscriptionLocalDataKept, style: HcText.body),
          ],
        ],
      ),
    );
  }
}

/// One offer: its price and period as the store gives them, the free trial
/// when the store gives one, and the button that buys it.
class _OfferCard extends StatelessWidget {
  const _OfferCard({
    required this.offer,
    required this.busy,
    required this.onBuy,
  });

  final SubscriptionOffer offer;
  final bool busy;
  final VoidCallback onBuy;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final line = offerLine(l10n, offer);
    return HcCard(
      key: Key('offer-${offer.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(line, style: HcText.cardTitle),
          if (offer.trial case final trial?) ...[
            const SizedBox(height: HcSpace.s1),
            Text(
              l10n.subscriptionTrial(periodLengthText(l10n, trial.normalized)),
              key: Key('offer-trial-${offer.id}'),
              style: HcText.body,
            ),
          ],
          const SizedBox(height: HcSpace.s3),
          Semantics(
            label: l10n.subscriptionBuyLabel(line),
            button: true,
            excludeSemantics: true,
            child: FilledButton(
              key: Key('buy-${offer.id}'),
              onPressed: busy ? null : onBuy,
              child: Text(l10n.subscriptionBuy),
            ),
          ),
        ],
      ),
    );
  }
}
