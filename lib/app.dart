// SPDX-License-Identifier: AGPL-3.0-only

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'design/theme.dart';
import 'l10n/app_localizations.dart';
import 'sync/mode.dart' show SyncMode;
import 'ui/app_lock_screens.dart' show AppLockGate;
import 'ui/family_screens.dart' show RecoveryCodeScreen;
import 'ui/family_setup.dart' show offerWhoAreYou;
import 'ui/shell.dart';
import 'ui/state.dart';
import 'ui/ways.dart';

/// The app: theme, languages, the homes of the phone and the shell with its
/// five sections.
class HousecairnApp extends StatelessWidget {
  const HousecairnApp({super.key, required this.state, this.locale});

  /// The homes of the phone and the repository that writes them.
  final AppState state;

  /// Language forced by a test; `null` follows the phone.
  final Locale? locale;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: state,
      child: MaterialApp(
        onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
        debugShowCheckedModeBanner: false,
        theme: housecairnTheme(),
        locale: locale,
        supportedLocales: AppLocalizations.supportedLocales,
        // The delegates of material_ui (Material, Cupertino, widgets): the ones
        // of the generated AppLocalizations.localizationsDelegates are those of
        // flutter_localizations, deprecated since Flutter 3.47 and not read by
        // the widgets of material_ui.
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        // Over every route: the lock screen and the cover of the list of
        // recent apps (lot 8).
        builder: (context, child) =>
            AppLockGate(lock: state.appLock, child: child!),
        home: const _FirstStart(child: Shell()),
      ),
    );
  }
}

/// Reads the homes once the language is known. At the first start it asks
/// the name of the first home, then shows the three ways to use the app
/// (docs/spec.md, "Homes"; ADR 0010, docs/adr/0022).
class _FirstStart extends StatefulWidget {
  const _FirstStart({required this.child});

  final Widget child;

  @override
  State<_FirstStart> createState() => _FirstStartState();
}

class _FirstStartState extends State<_FirstStart> {
  bool _started = false;
  AppLifecycleListener? _lifecycle;

  @override
  void dispose() {
    _lifecycle?.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = AppScope.of(context);
    final l10n = AppLocalizations.of(context);
    final languageChanged = state.l10n?.localeName != l10n.localeName;
    // The words of the reminders follow the language of the phone.
    state.l10n = l10n;
    if (!_started) {
      _started = true;
      // The homes, the reminder tapped, and a sync with the relay or the
      // server in the second or third way; another each time the app comes
      // back to the front.
      unawaited(state.open(firstHomeName: l10n.firstHomeName));
      unawaited(state.ready.then((_) => _offerWho(state)));
      // On screen or not: a wake-up push runs the round of the app, or
      // the one of the background task (lot 6e4b).
      state.onScreen =
          WidgetsBinding.instance.lifecycleState == null ||
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
      _lifecycle = AppLifecycleListener(
        onResume: () {
          state.onScreen = true;
          state.resumed();
        },
        onHide: () => state.onScreen = false,
        onShow: () => state.onScreen = true,
      );
    } else if (languageChanged) {
      state.reschedule();
    }
  }

  /// A phone in the family with no member yet (the app was closed before
  /// "Who are you?"): the screen is offered at the opening, after the
  /// recovery code if that is still to be written down. The person may go
  /// back; Settings offers it again.
  Future<void> _offerWho(AppState state) async {
    if (!mounted || state.recoveryCodeToShow != null) return;
    if (!await state.needsOwnMember() || !mounted) return;
    await offerWhoAreYou(Navigator.of(context), state);
  }

  Future<void> _codeWritten(AppState state) async {
    try {
      await state.confirmRecoveryCode();
    } on Object {
      // Shown again at the next opening.
    }
    await _offerWho(state);
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    if (!state.loaded || !state.opened) return const Scaffold();
    // The first start: the name of the first home, then the three ways to
    // use the app, once the home exists (docs/adr/0022).
    if (state.firstStart) return const FirstHomeScreen();
    if (state.waysToChoose && state.syncMode == SyncMode.alone) {
      return const WaysScreen();
    }
    // The recovery code of a family started on an earlier run, never
    // confirmed: shown again before anything else, until it is.
    if (state.recoveryCodeToShow case final code?
        when state.syncMode == SyncMode.relay) {
      return RecoveryCodeScreen(
        text: code,
        onWritten: () => unawaited(_codeWritten(state)),
      );
    }
    return widget.child;
  }
}
