// SPDX-License-Identifier: AGPL-3.0-only

import 'dart:async';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../design/icons.dart';
import '../design/info.dart';
import '../design/theme.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import '../domain/scanned_code.dart';
import '../l10n/app_localizations.dart';
import '../sync/family/family_space.dart';
import '../sync/family/family_link.dart' show NoFamilyRelay;
import '../sync/push/push_wake.dart';
import '../sync/server_address.dart';
import '../sync/server_http.dart';
import 'family_screens.dart';
import 'relay_sees.dart';
import 'scanner.dart';
import 'state.dart';
import 'subscription_screen.dart';
import 'ways.dart' show FilesRow, WaysRows;

// The way into the family (lot 6e3): the relay of the build is checked by
// `GET /v1/info`; when it asks for a subscription, the plans come first
// (lot 7); then start a space, join one with an invitation, or recover one
// with the recovery code; "Who are you?" ends each of them when this phone
// has no member yet. The address of the relay is fixed in the build
// (`hostedRelayAddress`): no screen shows it or lets the person change it.
// In the second way, Settings shows the sync with the family, "Sync now",
// the invitation of a phone and the phones of the family.

/// The words of why the relay of Family sync cannot be used now. None of
/// them names its address.
String relayProblem(AppLocalizations l10n, Object error) => switch (error) {
  NoFamilyRelay() => l10n.familyRelayNotInBuild,
  ServerHttpException(failure: ServerHttpFailure.certificate) =>
    l10n.familyRelayNotAnswering,
  ServerHttpException(failure: ServerHttpFailure.unreachable) =>
    l10n.familyRelayUnreachable,
  _ => l10n.familyRelayNotAnswering,
};

/// Family sync: the relay of the build checked, the plans when it asks for
/// a subscription, then the three ways into a family.
class FamilySyncScreen extends StatefulWidget {
  const FamilySyncScreen({super.key});

  @override
  State<FamilySyncScreen> createState() => _FamilySyncScreenState();
}

class _FamilySyncScreenState extends State<FamilySyncScreen> {
  String? _error;
  bool _busy = true;
  bool _plansShown = false;
  ServerAddress? _address;
  FamilyContext? _family;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_check()));
  }

  Future<void> _check() async {
    final l10n = AppLocalizations.of(context);
    final state = AppScope.of(context);
    final navigator = Navigator.of(context);
    setState(() {
      _error = null;
      _busy = true;
    });
    try {
      final info = await state.checkFamilyRelay();
      final address = state.familyRelayAddress!;
      final family = await state.familyContext(address);
      if (!mounted) return;
      setState(() {
        _address = address;
        _family = family;
      });
      if (info.entitlementRequired && !_plansShown) {
        _plansShown = true;
        // The plans first; going back from them leaves Family sync.
        final route = ModalRoute.of(context);
        final went = await navigator.push<bool>(
          hcRouteOf<bool>(
            SubscriptionScreen(onContinue: () => navigator.pop(true)),
          ),
        );
        if (went != true && mounted) {
          navigator.popUntil((r) => r == route);
          if (navigator.canPop()) navigator.pop();
        }
      }
    } on Object catch (e) {
      if (mounted) setState(() => _error = relayProblem(l10n, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// The end of a way in: this phone is in the space, "Who are you?" when
  /// it has no member, then back to Settings.
  Future<void> _entered(
    NavigatorState navigator,
    FamilyDevice device, {
    bool entered = false,
  }) async {
    final state = AppScope.of(context);
    final route = ModalRoute.of(context);
    if (!entered) await state.enterFamily(_address!, device);
    void back() {
      navigator.popUntil((r) => r == route);
      if (navigator.canPop()) navigator.pop();
    }

    if (await _family!.needsOwnMember()) {
      await navigator.push(
        hcRouteOf<void>(
          WhoAreYouScreen(
            repo: state.repository,
            onChosen: (_) {
              unawaited(state.refresh());
              back();
            },
          ),
        ),
      );
    } else {
      back();
    }
  }

  Future<void> _start() async {
    final l10n = AppLocalizations.of(context);
    final navigator = Navigator.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final state = AppScope.of(context);
      final (device, code) = await _family!.start();
      final text = code.text(_family!.crypto);
      // In the secure store before it is shown: closing the app before
      // "I wrote it down" must not lose the only time it is shown.
      await state.keepRecoveryCode(text);
      await state.enterFamily(_address!, device);
      if (!mounted) return;
      await navigator.push(
        hcRouteOf<void>(
          RecoveryCodeScreen(
            text: text,
            onWritten: () => unawaited(_written(state, navigator, device)),
          ),
        ),
      );
    } on Object catch (e) {
      if (mounted) setState(() => _error = familyProblem(l10n, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// "I wrote it down": the code is deleted from the phone, then the way
  /// goes on. A store that cannot delete it only means the code is shown
  /// once more at the next opening.
  Future<void> _written(
    AppState state,
    NavigatorState navigator,
    FamilyDevice device,
  ) async {
    try {
      await state.confirmRecoveryCode();
    } on Object {
      // Shown again at the next opening.
    }
    if (mounted) await _entered(navigator, device, entered: true);
  }

  Future<String?> Function()? _scanOf(AppState state, AppLocalizations l10n) {
    final cameraOf = state.codeCamera;
    if (cameraOf == null) return null;
    return () async {
      final scanned = await Navigator.of(context).push(
        hcRouteOf<ScannedCode>(
          CodeScannerScreen(
            camera: cameraOf(),
            formats: const {CodeFormat.qr},
            title: l10n.familyJoinScan,
            hint: l10n.familyJoinHelp,
          ),
        ),
      );
      return scanned?.text;
    };
  }

  void _join() {
    final state = AppScope.of(context);
    final l10n = AppLocalizations.of(context);
    final navigator = Navigator.of(context);
    navigator.push(
      hcRouteOf<void>(
        FamilyJoinScreen(
          family: _family!,
          name: l10n.serverDeviceName,
          scan: _scanOf(state, l10n),
          onJoined: (device) => _entered(navigator, device),
        ),
      ),
    );
  }

  void _recover() {
    final navigator = Navigator.of(context);
    navigator.push(
      hcRouteOf<void>(
        RecoverFamilyScreen(
          family: _family!,
          onRecovered: (device) => _entered(navigator, device),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final checked = _family != null;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.wayFamilyTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(HcSpace.s4),
          children: [
            // What the relay sees, before the person chooses (lot 8): the
            // one place of this screen that speaks of privacy, on demand.
            HcCardList(
              children: [
                HcRow(
                  key: const Key('relay-sees-link'),
                  title: l10n.relaySeesTitle,
                  onTap: () =>
                      Navigator.of(context)
                          .push(hcRouteOf<void>(const RelaySeesScreen())),
                ),
              ],
            ),
            const SizedBox(height: HcSpace.s4),
            if (!checked) ...[
              Semantics(
                liveRegion: true,
                child: Text(
                  _busy ? l10n.familyRelayConnecting : (_error ?? ''),
                  key: Key(_busy ? 'relay-connecting' : 'relay-error'),
                  style: _busy
                      ? HcText.body
                      : HcText.body.copyWith(color: HcColors.danger),
                ),
              ),
              if (!_busy) ...[
                const SizedBox(height: HcSpace.s3),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: OutlinedButton(
                    key: const Key('relay-retry'),
                    onPressed: _check,
                    child: Text(l10n.subscriptionRetry),
                  ),
                ),
              ],
            ] else ...[
              HcCardList(
                children: [
                  HcRow(
                    key: const Key('family-start'),
                    title: l10n.familyStartTitle,
                    text: l10n.familyStartText,
                    onTap: _busy ? null : _start,
                  ),
                  HcRow(
                    key: const Key('family-join'),
                    title: l10n.familyJoinTitle,
                    text: l10n.familyJoinRowText,
                    onTap: _busy ? null : _join,
                  ),
                  HcRow(
                    key: const Key('family-recover'),
                    title: l10n.recoverTitle,
                    text: l10n.familyRecoverRowText,
                    onTap: _busy ? null : _recover,
                  ),
                ],
              ),
              if (_error case final error?)
                Padding(
                  padding: const EdgeInsets.only(top: HcSpace.s3),
                  child: Text(
                    error,
                    key: const Key('family-error'),
                    style: HcText.body.copyWith(color: HcColors.danger),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

/// "Who are you?" over [navigator], for a phone in the family that has no
/// member yet: at the opening of the app and from Settings. The person may
/// go back without choosing; it is offered again at the next opening.
Future<void> offerWhoAreYou(NavigatorState navigator, AppState state) =>
    navigator.push(
      hcRouteOf<void>(
        WhoAreYouScreen(
          repo: state.repository,
          skippable: true,
          onChosen: (_) {
            unawaited(state.refresh());
            navigator.pop();
          },
        ),
      ),
    );

/// The state of the sync with the family in one line, without jargon.
String familySyncText(
  AppLocalizations l10n,
  FamilySyncStatus status, {
  int waiting = 0,
}) {
  if (status.running) return l10n.syncRunning;
  if (status.removed) return l10n.familySyncRemoved;
  if (status.paymentRequired) return l10n.familySyncReadOnly;
  if (status.quotaFull) return l10n.familySyncQuotaFull;
  if (status.unreachable) return l10n.familySyncUnreachable;
  if (status.pausedFor != null) return l10n.familySyncPaused;
  if (status.failed) return l10n.syncFailed;
  final last = status.lastSync;
  final when = last == null
      ? l10n.syncNever
      : l10n.syncLast(
          DateFormat.yMMMd(l10n.localeName).add_Hm().format(last.toLocal()),
        );
  return waiting == 0 ? when : '$when ${l10n.familySyncWaiting(waiting)}';
}

/// Settings in the second way: the sync with "Sync now", the
/// photos not synced, the invitation of a phone (an admin) and the phones
/// of the family.
class FamilySettingsRows extends StatefulWidget {
  const FamilySettingsRows({super.key});

  @override
  State<FamilySettingsRows> createState() => _FamilySettingsRowsState();
}

class _FamilySettingsRowsState extends State<FamilySettingsRows> {
  Future<int>? _waiting;
  Future<bool>? _needsMember;
  int? _for;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = AppScope.of(context);
    if (_for == state.revision) return;
    _for = state.revision;
    _waiting = state.unsentChanges().then((o) => o.length);
    _needsMember = state.needsOwnMember();
  }

  /// "Who are you?", for a phone in the family with no member yet.
  Future<void> _whoAreYou() async {
    final state = AppScope.of(context);
    final navigator = Navigator.of(context);
    await offerWhoAreYou(navigator, state);
  }

  Future<void> _open(
    Widget Function(FamilyContext family, FamilyDevice device) page,
  ) async {
    final state = AppScope.of(context);
    final l10n = AppLocalizations.of(context);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final link = await state.familyLink();
      if (link == null) return;
      final device = await link.device();
      final family = await state.familyContext(link.address);
      await navigator.push(hcRouteOf<void>(page(family, device)));
      unawaited(state.syncWithFamily());
    } on Object catch (e) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              e is ServerHttpException
                  ? l10n.familySyncUnreachable
                  : familyProblem(l10n, e),
            ),
          ),
        );
    }
  }

  /// A new recovery code, from Settings (lot 8): the one written down at
  /// the start is not kept on the phone, so it cannot be shown again; this
  /// makes another (ADR 0004: an admin phone, the old code stops working),
  /// behind the check of the system when the app lock is on, and shows it
  /// with the same step as the first, which cannot be left before it is
  /// written down.
  Future<void> _newRecoveryCode() async {
    final state = AppScope.of(context);
    final l10n = AppLocalizations.of(context);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    void say(String text) => messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
    try {
      final link = await state.familyLink();
      if (link == null) return;
      final device = await link.device();
      if (!device.isAdmin) {
        say(l10n.recoveryCodeAdminOnly);
        return;
      }
      if (!mounted) return;
      final go = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(l10n.recoveryCodeNewTitle),
          content: Text(l10n.recoveryCodeNewText),
          actions: [
            TextButton(
              key: const Key('recovery-new-cancel'),
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              key: const Key('recovery-new-go'),
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(l10n.recoveryCodeNewAction),
            ),
          ],
        ),
      );
      if (go != true) return;
      // The lock of the system, when the app lock is on.
      if (!await (state.appLock?.confirm(l10n.recoveryCodeReason) ??
          Future.value(true))) {
        say(l10n.recoveryCodeNotConfirmed);
        return;
      }
      final code = await device.newRecoveryCode();
      final text = code.text(device.crypto);
      // In the secure store before it is shown, as at the start of a space:
      // closing the app before it is written down must not lose it.
      await state.keepRecoveryCode(text);
      await navigator.push(
        hcRouteOf<void>(
          RecoveryCodeScreen(
            text: text,
            onWritten: () async {
              try {
                await state.confirmRecoveryCode();
              } on Object {
                // Shown again at the next opening.
              }
              navigator.pop();
              unawaited(state.syncWithFamily());
            },
          ),
        ),
      );
    } on Object catch (e) {
      say(
        e is ServerHttpException
            ? l10n.familySyncUnreachable
            : familyProblem(l10n, e),
      );
    }
  }

  /// The UnifiedPush distributors installed: the one chosen is registered
  /// with the relay's key and replaces the target of this phone (lot 6e4b).
  Future<void> _chooseDistributor(AppState state) async {
    final l10n = AppLocalizations.of(context);
    final chosen = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(l10n.pushChooseDistributor),
        children: [
          for (final d in state.pushStatus.distributors)
            SimpleDialogOption(
              key: Key('distributor-$d'),
              onPressed: () => Navigator.of(context).pop(d),
              child: Text(d),
            ),
        ],
      ),
    );
    if (chosen == null) return;
    await state.refreshPush(distributor: chosen);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = AppScope.of(context);
    final status = state.familySync;
    // The row of the subscription comes and goes with what the relay says
    // of the space: a list in a card puts a line between its rows, so the row
    // is left out, not hidden, when the relay asks for no subscription.
    return ListenableBuilder(
      listenable: state.subscription,
      builder: (context, _) => _rows(context, l10n, state, status),
    );
  }

  Widget _rows(
    BuildContext context,
    AppLocalizations l10n,
    AppState state,
    FamilySyncStatus status,
  ) {
    return HcCardList(
      children: [
        FutureBuilder<int>(
          future: _waiting,
          builder: (context, snapshot) => HcRow(
            key: const Key('family-sync'),
            title: l10n.familySyncTitle,
            text: familySyncText(l10n, status, waiting: snapshot.data ?? 0),
          ),
        ),
        Padding(
          padding: const EdgeInsetsDirectional.only(
            start: HcSpace.s4,
            end: HcSpace.s4,
            bottom: HcSpace.s3,
          ),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton(
              key: const Key('family-sync-now'),
              onPressed: status.running ? null : state.syncWithFamily,
              child: Text(l10n.syncNow),
            ),
          ),
        ),
        HcRow(
          key: const Key('family-wake-row'),
          title: l10n.pushWakeTitle,
          text: pushWakeText(l10n, state.pushStatus),
          // What wakes the phone, and the sync without it, on demand; the
          // chevron stays when the row opens the choice of a distributor.
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              HcInfoButton(
                key: const Key('family-wake-info'),
                subject: l10n.pushWakeTitle,
                text: l10n.pushWakeInfo,
              ),
              if (state.pushStatus.distributors.isNotEmpty)
                const HcIcon(
                  HcIcons.chevron,
                  size: HcComponent.chevronSize,
                  color: HcColors.textMuted,
                ),
            ],
          ),
          onTap: state.pushStatus.distributors.isEmpty
              ? null
              : () => _chooseDistributor(state),
        ),
        const FilesRow(),
        // The subscription, on a relay that asks for one (lot 7).
        if (state.subscription.asked) const SubscriptionRow(),
        HcRow(
          key: const Key('family-invite-row'),
          title: l10n.familyInviteTitle,
          onTap: () => _open(
            (family, device) =>
                FamilyInviteScreen(family: family, device: device),
          ),
        ),
        HcRow(
          key: const Key('family-devices-row'),
          title: l10n.familyDevicesTitle,
          onTap: () => _open(
            (family, device) =>
                FamilyDevicesScreen(family: family, device: device),
          ),
        ),
        FutureBuilder<bool>(
          future: _needsMember,
          builder: (context, snapshot) => snapshot.data == true
              ? HcRow(
                  key: const Key('family-who-row'),
                  title: l10n.whoAreYouTitle,
                  onTap: _whoAreYou,
                )
              : const SizedBox.shrink(),
        ),
        HcRow(
          key: const Key('family-recovery-row'),
          title: l10n.recoveryCodeTitle,
          onTap: _newRecoveryCode,
        ),
        HcRow(
          key: const Key('family-relay-sees-row'),
          title: l10n.relaySeesTitle,
          onTap: () =>
              Navigator.of(context)
                  .push(hcRouteOf<void>(const RelaySeesScreen())),
        ),
        HcRow(
          key: const Key('family-leave-row'),
          title: l10n.familyLeaveTitle,
          onTap: () => WaysRows.leaveFamily(context, state),
        ),
      ],
    );
  }
}

/// What the Instant sync row says of [status] (lot 6e4b).
String pushWakeText(AppLocalizations l10n, PushStatus status) =>
    switch (status.channel) {
      PushChannel.unifiedPush => l10n.pushWakeUnifiedPush(
        status.distributor ?? '',
      ),
      PushChannel.fcm => l10n.pushWakeFcm,
      PushChannel.apns => l10n.pushWakeApns,
      PushChannel.none => l10n.pushWakeNone,
    };
