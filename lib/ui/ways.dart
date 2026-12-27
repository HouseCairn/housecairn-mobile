// SPDX-License-Identifier: AGPL-3.0-only

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/repository.dart';
import '../design/adaptive.dart';
import '../design/brand.dart';
import '../design/icons.dart';
import '../design/info.dart';
import '../design/theme.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import '../l10n/app_localizations.dart';
import '../sync/mode.dart';
import '../sync/operation.dart';
import '../sync/server_transport.dart';
import '../sync/transport.dart';
import 'server_screens.dart';
import 'server_sync.dart';
import 'barcode_field.dart' show BarcodeLookupRow;
import 'family_setup.dart';
import 'guide_screens.dart';
import 'parts.dart' show runChange;
import 'state.dart';

/// The words of one way to use the app (docs/adr/0010), from the ARB files:
/// its title, its line, and the help sheet of its ⓘ (docs/writing.md).
({String title, String text, String info}) wayWords(
  AppLocalizations l10n,
  SyncMode way,
) => switch (way) {
  SyncMode.alone => (
    title: l10n.wayAloneTitle,
    text: l10n.wayAloneText,
    info: l10n.wayAloneInfo,
  ),
  SyncMode.relay => (
    title: l10n.wayFamilyTitle,
    text: l10n.wayFamilyText,
    info: l10n.wayFamilyInfo,
  ),
  SyncMode.server => (
    title: l10n.wayServerTitle,
    text: l10n.wayServerText,
    info: l10n.wayServerInfo,
  ),
};

/// The first step of the first start: the name of the first home, one field
/// that starts with the default name in the language of the phone. Continue
/// makes the home, with the phone alone as every phone starts; the three ways
/// to use the app come next ([WaysScreen], docs/adr/0022), once the person has
/// something to keep.
class FirstHomeScreen extends StatefulWidget {
  const FirstHomeScreen({super.key});

  @override
  State<FirstHomeScreen> createState() => _FirstHomeScreenState();
}

class _FirstHomeScreenState extends State<FirstHomeScreen> {
  final _form = GlobalKey<FormState>();
  TextEditingController? _name;

  /// Set while the first home is being made: Continue does nothing more
  /// until then, so that two quick taps make one home.
  bool _starting = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _name ??= TextEditingController(
      text: AppLocalizations.of(context).firstHomeName,
    );
  }

  @override
  void dispose() {
    _name?.dispose();
    super.dispose();
  }

  Future<void> _continue(AppState state) async {
    if (_starting || !(_form.currentState?.validate() ?? false)) return;
    setState(() => _starting = true);
    try {
      await state.startFirstHome(_name!.text.trim());
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  /// Makes the example home of the guide, filled with all its scenarios
  /// (once: a phone has one), and opens the guide on it. No home of its own
  /// is made: Back leads here, to make it.
  Future<void> _example(AppState state) async {
    if (_starting) return;
    setState(() => _starting = true);
    try {
      final content = await state.guideContent();
      if (!mounted) return;
      final language = guideLanguage(context, content.guide);
      final done = await runChange(context, (r) async {
        final home =
            (await r.exampleHome())?.id ??
            await r.createExampleHome(content.guide, language: language);
        await r.fillExample(
          content.guide,
          home,
          // Scenario 5 (the project) included: rows of stage < upTo.
          upTo: content.guide.scenarios.length + 1,
          language: language,
        );
      });
      if (done && mounted) openGuide(context);
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = AppScope.of(context);
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              // Not a lazy list: the form of the name must exist whatever the
              // text size, or Create my home, outside the list, would find
              // no form to check when the field is out of view.
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  HcSpace.s4,
                  HcSpace.s6,
                  HcSpace.s4,
                  HcSpace.s2,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: HcBrand(key: Key('first-home-brand')),
                    ),
                    const SizedBox(height: HcSpace.s4),
                    Center(
                      child: const HcCairnArt(key: Key('first-home-mark')),
                    ),
                    const SizedBox(height: HcSpace.s4),
                    Text(
                      l10n.welcomeKicker,
                      style: HcText.body.copyWith(color: HcColors.textMuted),
                    ),
                    // The promise of the app, the title of the page.
                    Semantics(
                      header: true,
                      // A word of the title is never cut in two at twice the
                      // text size: it comes down until it fits.
                      child: HcWholeWords(
                        l10n.promiseTitle,
                        key: const Key('first-home-title'),
                        style: HcText.pageTitle,
                      ),
                    ),
                    const SizedBox(height: HcSpace.s4),
                    for (final line in [
                      l10n.promiseWhat,
                      l10n.promiseOneTap,
                      l10n.promiseBuy,
                    ])
                      Padding(
                        padding: const EdgeInsets.only(bottom: HcSpace.s2),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const HcIcon(
                              HcIcons.check,
                              color: HcColors.success,
                            ),
                            const SizedBox(width: HcSpace.s3),
                            Expanded(child: Text(line, style: HcText.body)),
                          ],
                        ),
                      ),
                    const SizedBox(height: HcSpace.s4),
                    Form(
                      key: _form,
                      child: HcField(
                        label: l10n.firstHomeField,
                        child: TextFormField(
                          key: const Key('first-home-name'),
                          controller: _name,
                          textInputAction: TextInputAction.done,
                          onFieldSubmitted: (_) => _continue(state),
                          validator: (value) => (value ?? '').trim().isEmpty
                              ? l10n.errTitleRequired
                              : null,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // Always in reach, whatever the text size: outside the list.
            Padding(
              padding: const EdgeInsets.all(HcSpace.s4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FilledButton(
                    key: const Key('first-home-continue'),
                    onPressed: _starting ? null : () => _continue(state),
                    child: Text(l10n.createMyHome),
                  ),
                  const SizedBox(height: HcSpace.s2),
                  // The example home of the guide, to look around before
                  // making one's own (the mock-up's second button).
                  OutlinedButton(
                    key: const Key('first-home-example'),
                    onPressed: _starting ? null : () => _example(state),
                    child: Text(l10n.seeExampleHome),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The second step of the first start: the three ways to use the app as
/// three choices of equal weight, "Alone on this phone" selected
/// (docs/adr/0010, "What the screen says"), offered once the first home
/// exists (docs/adr/0022). Alone keeps going; Household sync opens its setup
/// over the app; My HouseCairn server opens the address of the server. Going
/// back from either leaves the phone alone, with its home, as Plus does.
class WaysScreen extends StatefulWidget {
  const WaysScreen({super.key});

  @override
  State<WaysScreen> createState() => _WaysScreenState();
}

class _WaysScreenState extends State<WaysScreen> {
  /// The way selected; Alone until another available one is tapped.
  SyncMode _selected = SyncMode.alone;

  Future<void> _continue(AppState state) async {
    if (_selected == SyncMode.server) {
      // The address, the sign-in and the confirmation (lot 4b), as the move
      // of Plus does it: the way is taken only at the confirmation, and the
      // homes of the phone are named there. Going back returns here.
      await Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const ServerAddressScreen()),
      );
      return;
    }
    // The family on a relay (lot 7): the phone is alone with its first home,
    // which is never lost whatever the person does next; Family sync opens
    // over the app (the plans, when the relay asks for a subscription), and
    // the way is taken only when a family is started, joined or recovered.
    // Going back from there leaves the phone alone, as Settings does.
    final navigator = Navigator.of(context);
    final family = _selected == SyncMode.relay;
    state.waysDone();
    if (family) {
      unawaited(navigator.push(hcRouteOf<void>(const FamilySyncScreen())));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = AppScope.of(context);
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  HcSpace.s4,
                  HcSpace.s6,
                  HcSpace.s4,
                  HcSpace.s2,
                ),
                children: [
                  // The page of a first visit of the web
                  // (`allauth/layouts/entrance.html`): the logo, then the
                  // title, centred.
                  const Center(child: HcBrand(key: Key('ways-brand'))),
                  const SizedBox(height: HcSpace.s4),
                  Semantics(
                    header: true,
                    child: Text(
                      l10n.waysTitle,
                      key: const Key('ways-title'),
                      textAlign: TextAlign.center,
                      style: HcText.pageTitle,
                    ),
                  ),
                  const SizedBox(height: HcSpace.s4),
                  for (final way in SyncMode.values) ...[
                    WayCard(
                      key: Key('way-${way.name}'),
                      way: way,
                      selected: way == _selected,
                      onTap: wayAtFirstStart(way)
                          ? () => setState(() => _selected = way)
                          : null,
                    ),
                    const SizedBox(height: HcSpace.s3),
                  ],
                ],
              ),
            ),
            // Always in reach, whatever the text size: outside the list.
            Padding(
              padding: const EdgeInsets.all(HcSpace.s4),
              child: FilledButton(
                key: const Key('ways-continue'),
                onPressed: () => _continue(state),
                child: Text(l10n.waysContinue),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One way as a choice (a radio of a group): a card, selected with the
/// border of the primary colour, and the ⓘ of its help sheet beside it. A way
/// that is not available has no action and says "Coming later"; its ⓘ still
/// opens.
class WayCard extends StatelessWidget {
  const WayCard({
    super.key,
    required this.way,
    required this.selected,
    required this.onTap,
  });

  final SyncMode way;
  final bool selected;

  /// `null`: the way is not available.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final words = wayWords(l10n, way);
    final enabled = onTap != null;
    TextStyle muted(TextStyle style) =>
        enabled ? style : style.copyWith(color: HcColors.textMuted);
    // One node for the radio, read as its title and its line; the ⓘ inside
    // is a button of its own, which does not choose the way
    // (docs/writing.md, principle 3).
    return Semantics(
      container: true,
      inMutuallyExclusiveGroup: true,
      checked: selected,
      enabled: enabled,
      label: [
        words.title,
        words.text,
        if (!enabled) l10n.wayComingLater,
      ].join('\n'),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: enabled ? HcColors.surface : HcColors.background,
          border: Border.all(
            color: selected ? HcColors.primary : HcColors.border,
            width: selected
                ? HcComponent.borderWidth * 2
                : HcComponent.borderWidth,
          ),
          borderRadius: BorderRadius.circular(HcRadius.lg),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(HcRadius.lg),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: HcLayout.touchTargetLg,
              ),
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  HcSpace.s4,
                  HcSpace.s4,
                  HcSpace.s2,
                  HcSpace.s4,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Indicator(selected: selected, enabled: enabled),
                    const SizedBox(width: HcSpace.s3),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Muted when it cannot be chosen, as a disabled
                          // choice of the web. The title keeps the whole
                          // width, the ⓘ is beside the line under it, and
                          // both come down in size before a word is cut
                          // ("Synchronisation" at 320 px, text x2).
                          ExcludeSemantics(
                            child: HcWholeWords(
                              words.title,
                              style: muted(HcText.cardTitle),
                            ),
                          ),
                          Row(
                            children: [
                              Expanded(
                                child: ExcludeSemantics(
                                  child: HcWholeWords(
                                    words.text,
                                    style: muted(HcText.body),
                                  ),
                                ),
                              ),
                              HcInfoButton(
                                key: Key('way-${way.name}-info'),
                                subject: words.title,
                                text: words.info,
                              ),
                            ],
                          ),
                          if (!enabled)
                            ExcludeSemantics(
                              child: HcPill(
                                l10n.wayComingLater,
                                tone: HcPillTone.ghost,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The round mark of a radio: a ring, with a dot when selected; a ring of
/// the light border, on the muted fill, when it cannot be chosen.
class _Indicator extends StatelessWidget {
  const _Indicator({required this.selected, required this.enabled});

  final bool selected;
  final bool enabled;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Padding(
      padding: const EdgeInsets.only(top: HcSpace.s1),
      child: DecoratedBox(
        key: enabled ? null : const Key('way-indicator-off'),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: enabled ? null : HcColors.surfaceMuted,
          border: Border.all(
            color: selected
                ? HcColors.primary
                : enabled
                ? HcColors.borderStrong
                : HcColors.border,
            width: HcComponent.borderWidth * 2,
          ),
        ),
        child: SizedBox(
          width: HcSpace.s5,
          height: HcSpace.s5,
          child: selected
              ? const Padding(
                  padding: EdgeInsets.all(HcSpace.s1),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: HcColors.primary,
                    ),
                  ),
                )
              : null,
        ),
      ),
    ),
  );
}

/// The rows of More that show the way in use, the way that is coming later
/// disabled with "Coming later" (docs/plan.md, lot 2c), and the moves of
/// lots 4b and 4c: server → alone, and alone → server, the homes of the
/// phone kept or not as the confirmation of the server asks.
class WaysRows extends StatelessWidget {
  const WaysRows({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = AppScope.of(context);
    final inUse = state.syncMode;
    final rows = HcCardList(
      children: [
        // The state of the sync, "Sync now" and the changes refused, in
        // the third way (lot 4b).
        if (inUse == SyncMode.server)
          HcRow(
            key: const Key('way-row-sync'),
            title: l10n.syncTitle,
            text: syncProblem(l10n, state.serverSync),
            pills: [
              if (state.serverSync.refused.isNotEmpty)
                HcPill(
                  l10n.syncRefusedCount(state.serverSync.refused.length),
                  tone: HcPillTone.warning,
                ),
            ],
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const ServerSyncScreen()),
            ),
          ),
        for (final way in SyncMode.values)
          Semantics(
            key: Key('way-row-${way.name}'),
            enabled: way == inUse || wayAvailable(way),
            child: HcRow(
              title: wayWords(l10n, way).title,
              text: wayWords(l10n, way).text,
              pills: [
                if (way == inUse)
                  HcPill(l10n.wayInUse, tone: HcPillTone.success)
                else if (!wayAvailable(way))
                  HcPill(l10n.wayComingLater, tone: HcPillTone.ghost),
              ],
              onTap: way != inUse && wayAvailable(way)
                  ? () => _move(context, state, way)
                  : null,
            ),
          ),
      ],
    );
    // Alone, the lookup of scanned barcodes, which sends the code to the
    // open databases only once allowed (docs/adr/0015-barcode-lookup.md).
    if (inUse == SyncMode.alone) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          rows,
          const SizedBox(height: HcSpace.s3),
          HcCardList(children: const [BarcodeLookupRow()]),
        ],
      );
    }
    if (inUse == SyncMode.relay) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const FamilySettingsRows(),
          const SizedBox(height: HcSpace.s3),
          rows,
        ],
      );
    }
    if (inUse != SyncMode.server) return rows;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const ServerSettingsRows(),
        const SizedBox(height: HcSpace.s3),
        rows,
      ],
    );
  }

  /// The move to [to] as a tap on its row starts it, for the tests of a
  /// state the rows do not offer to tap.
  @visibleForTesting
  static Future<void> moveForTest(
    BuildContext context,
    AppState state,
    SyncMode to,
  ) => _move(context, state, to);

  static Future<void> _move(
    BuildContext context,
    AppState state,
    SyncMode to,
  ) async {
    if (to == SyncMode.relay) {
      final l10n = AppLocalizations.of(context);
      if (state.syncMode != SyncMode.alone) {
        // One way at a time (docs/adr/0010): through the first way.
        await _tell(
          context,
          l10n.wayFamilyTitle,
          l10n.familyLeaveOtherWayFirst,
        );
        return;
      }
      await Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => const FamilySyncScreen()));
      return;
    }
    if (to == SyncMode.server) {
      if (!state.canMoveToServer) {
        // One way at a time (docs/adr/0010): through the first way.
        final l10n = AppLocalizations.of(context);
        await _tell(
          context,
          l10n.wayServerTitle,
          l10n.familyLeaveOtherWayFirst,
        );
        return;
      }
      await Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const ServerAddressScreen()),
      );
      return;
    }
    if (state.syncMode == SyncMode.relay && to == SyncMode.alone) {
      await leaveFamily(context, state);
      return;
    }
    if (state.syncMode == SyncMode.server && to == SyncMode.alone) {
      final l10n = AppLocalizations.of(context);
      await leaveServer(
        context,
        state,
        title: l10n.wayLeaveServerTitle,
        action: l10n.wayLeaveServerConfirm,
      );
    }
  }

  /// A message with OK: the alert of iOS on an iPhone, the dialog of
  /// Material on Android (ADR 0011).
  static Future<void> _tell(BuildContext context, String title, String text) =>
      showHcDialog<void>(
        context,
        (context) => HcDialog(
          key: const Key('way-message'),
          title: title,
          content: Text(text),
          actions: [
            HcDialogAction(
              key: const Key('way-message-ok'),
              label: MaterialLocalizations.of(context).okButtonLabel,
              kind: HcDialogKind.cancel,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      );

  /// A confirmation of [lines] with Cancel and [action] (ADR 0011).
  static Future<bool> _confirm(
    BuildContext context, {
    required Key key,
    required String title,
    required List<String> lines,
    required String action,
  }) async {
    final l10n = AppLocalizations.of(context);
    final ok = await showHcDialog<bool>(
      context,
      (context) => HcDialog(
        key: key,
        scrollable: true,
        title: title,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final line in lines)
              Padding(
                padding: const EdgeInsets.only(bottom: HcSpace.s2),
                child: Text(line),
              ),
          ],
        ),
        actions: [
          HcDialogAction(
            key: const Key('way-cancel'),
            label: l10n.cancel,
            kind: HcDialogKind.cancel,
            onPressed: () => Navigator.of(context).pop(false),
          ),
          HcDialogAction(
            key: const Key('way-confirm'),
            label: action,
            onPressed: () => Navigator.of(context).pop(true),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  /// Family → alone, from the row of the first way or from Settings: a
  /// confirmation that says what stays and what goes, then the phone is
  /// alone again, with its data. Works whether the relay answers or not,
  /// and for a phone the family removed.
  static Future<void> leaveFamily(BuildContext context, AppState state) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final waiting = (await state.unsentChanges()).length;
    if (!context.mounted) return;
    final go = await _confirm(
      context,
      key: const Key('family-leave'),
      title: l10n.familyLeaveTitle,
      lines: [
        l10n.familyLeaveText,
        if (waiting > 0) l10n.familySyncWaiting(waiting),
        l10n.familyLeaveKeys,
      ],
      action: l10n.familyLeaveConfirm,
    );
    if (!go) return;
    try {
      await state.leaveFamily();
    } on Object {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.familyFailed)));
    }
  }

  /// Server → alone, from the row of the first way or from Disconnect in
  /// Settings: a confirmation titled [title] that counts the changes not
  /// sent, with the button [action]; if the server cannot be reached, a
  /// second one that names them. The access is revoked and deleted, the
  /// homes stay, and the phone is back to the choice of the ways, alone.
  static Future<void> leaveServer(
    BuildContext context,
    AppState state, {
    required String title,
    required String action,
  }) async {
    final l10n = AppLocalizations.of(context);
    final unsent = await state.unsentChanges();
    if (!context.mounted) return;
    final go = await _confirm(
      context,
      key: const Key('way-leave-server'),
      title: title,
      lines: [
        l10n.wayLeaveServerText,
        if (unsent.isNotEmpty) l10n.wayLeaveServerUnsent(unsent.length),
      ],
      action: action,
    );
    if (!go) return;
    final left = await state.leaveServer();
    if (left.isEmpty || !context.mounted) return;
    final names = unsentNames(left);
    final drop = await _confirm(
      context,
      key: const Key('way-leave-server-unsent'),
      title: title,
      lines: [
        l10n.wayLeaveServerUnreachable,
        for (final name in names.named) '• $name',
        if (names.others > 0) l10n.wayLeaveServerOther(names.others),
      ],
      action: l10n.wayLeaveServerDrop,
    );
    if (drop) await state.leaveServer(keepUnsent: true);
  }
}

/// Settings in the third way (docs/adr/0010, "What the screen says"): the
/// address of the server in use, read only, with the sentence of the
/// confirmation next to it for as long as the phone is connected; "Sign in
/// again" when the server revoked or expired the access; and Disconnect,
/// which revokes the access, deletes it from the phone and goes back to the
/// first way with the homes kept (the move server → alone).
class ServerSettingsRows extends StatefulWidget {
  const ServerSettingsRows({super.key});

  @override
  State<ServerSettingsRows> createState() => _ServerSettingsRowsState();
}

class _ServerSettingsRowsState extends State<ServerSettingsRows> {
  /// Set while a sign-in or a disconnection runs: a second tap does nothing.
  bool _busy = false;

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _disconnect(AppState state) {
    final l10n = AppLocalizations.of(context);
    return WaysRows.leaveServer(
      context,
      state,
      title: l10n.settingsServerDisconnectTitle,
      action: l10n.settingsServerDisconnect,
    );
  }

  /// A new sign-in to the same server in the browser, then the
  /// confirmation, which names the homes that would leave the phone. The
  /// new access stays in memory until Connect; leaving the confirmation in
  /// any other way (Cancel, the system back, the back gesture) drops it.
  Future<void> _signInAgain(AppState state) async {
    final l10n = AppLocalizations.of(context);
    final navigator = Navigator.of(context);
    final address = await state.serverAddress();
    if (address == null) return;
    try {
      final homes = await state.signInAgain(address);
      if (!mounted) {
        unawaited(state.dropSignInAgain());
        return;
      }
      await navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => ServerConfirmScreen(
            address: address,
            homes: homes,
            reconnect: true,
          ),
        ),
      );
      // Connect took the new access already; otherwise it is dropped.
      unawaited(state.dropSignInAgain());
    } on Object catch (e) {
      if (!mounted) return;
      await WaysRows._tell(
        context,
        l10n.settingsServerSignInAgain,
        serverProblem(l10n, e),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = AppScope.of(context);
    return HcCardList(
      children: [
        HcRow(
          key: const Key('settings-server-address'),
          title: l10n.settingsServerAddress,
          text: state.serverAddressShown ?? '',
          moreText: l10n.serverSeesEverything,
        ),
        if (state.serverSync.stopped == ServerStop.disconnected)
          HcRow(
            key: const Key('settings-server-sign-in-again'),
            title: l10n.settingsServerSignInAgain,
            text: l10n.serverDisconnected,
            onTap: _busy ? null : () => _run(() => _signInAgain(state)),
          ),
        const FilesRow(),
        HcRow(
          key: const Key('settings-server-disconnect'),
          title: l10n.settingsServerDisconnect,
          text: l10n.settingsServerDisconnectText,
          onTap: _busy ? null : () => _run(() => _disconnect(state)),
        ),
      ],
    );
  }
}

/// Why the server refused files, in one line (codes of the web's
/// docs/api/sync.md, "Files").
String filesProblem(AppLocalizations l10n, Set<String> codes) {
  if (codes.length != 1) return l10n.filesRefusedSeveral;
  return switch (codes.single) {
    'too_large' => l10n.filesRefusedTooLarge,
    'quota_exceeded' => l10n.filesRefusedQuota,
    'unsupported_type' => l10n.filesRefusedType,
    'malformed' => l10n.filesRefusedMalformed,
    'forbidden' => l10n.filesRefusedForbidden,
    'file_conflict' => l10n.filesRefusedConflict,
    final code => l10n.filesRefusedOther(code),
  };
}

/// The photos and files that wait to go to the server, in Settings on a
/// server (lot 4c): how many, why the server refused some, and "Send now",
/// which tries them all at once with no wait.
class FilesRow extends StatefulWidget {
  const FilesRow({super.key});

  @override
  State<FilesRow> createState() => _FilesRowState();
}

class _FilesRowState extends State<FilesRow> {
  Future<FileQueue>? _queue;
  (int, bool)? _for;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = AppScope.of(context);
    final key = (state.revision, state.serverSync.running);
    if (_for == key) return;
    _for = key;
    _queue = state.repository.fileQueue();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = AppScope.of(context);
    return FutureBuilder<FileQueue>(
      future: _queue,
      builder: (context, snapshot) {
        final queue = snapshot.data ?? const FileQueue();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            HcRow(
              key: const Key('settings-files'),
              title: l10n.settingsFilesTitle,
              text: l10n.settingsFilesCount(queue.toSend),
              moreText: queue.failed > 0
                  ? filesProblem(l10n, queue.codes)
                  : null,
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
                  key: const Key('files-send-now'),
                  onPressed: state.serverSync.running ? null : state.retryFiles,
                  child: Text(l10n.settingsFilesSendNow),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// The names of the rows that [operations] change (their `name` or `title`
/// as the phone sends it), each once, and how many change a row without a
/// name in them.
({List<String> named, int others}) unsentNames(List<SyncOperation> operations) {
  final named = <String>{};
  final others = <String>{};
  for (final op in operations) {
    final fields = (op[Op.fields] as Map?) ?? const {};
    final name = fields['name'] ?? fields['title'];
    if (name is String && name.isNotEmpty) {
      named.add(name);
    } else {
      others.add('${op[Op.type]}:${op[Op.id]}');
    }
  }
  return (named: named.toList(), others: others.length);
}
