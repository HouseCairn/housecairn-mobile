// SPDX-License-Identifier: AGPL-3.0-only

import 'package:material_ui/material_ui.dart';

import '../core/app_lock.dart';
import '../design/adaptive.dart';
import '../design/icons.dart';
import '../design/info.dart';
import '../design/theme.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import '../l10n/app_localizations.dart';

// The optional lock of the app (lot 8, docs/adr/0020-app-lock.md): its
// settings, the screen shown while the app is locked, and the gate that
// puts both the lock screen and the cover over the whole app.

String _delayLabel(AppLocalizations l10n, LockDelay delay) => switch (delay) {
  LockDelay.immediately => l10n.appLockDelayImmediately,
  LockDelay.oneMinute => l10n.appLockDelayOneMinute,
  LockDelay.fiveMinutes => l10n.appLockDelayFiveMinutes,
};

/// App lock in More: the switch, and how long the app may be away before it
/// asks again. The switch is greyed, with the reason, on a phone that has
/// neither a biometric nor a code.
class AppLockScreen extends StatefulWidget {
  const AppLockScreen({super.key, required this.lock});

  final AppLock lock;

  @override
  State<AppLockScreen> createState() => _AppLockScreenState();
}

class _AppLockScreenState extends State<AppLockScreen> {
  @override
  void initState() {
    super.initState();
    // The person may have set a code in the settings of the phone.
    widget.lock.refreshAvailability();
  }

  Future<void> _switch(bool on) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final ok = await widget.lock.setEnabled(
      on,
      on ? l10n.appLockOnReason : l10n.appLockOffReason,
    );
    if (!ok && mounted) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              on ? l10n.appLockNotTurnedOn : l10n.appLockNotTurnedOff,
            ),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: widget.lock,
      builder: (context, _) {
        final lock = widget.lock;
        // A lock that is on can always be turned off; one that is off
        // needs a phone that can check the person.
        final canSwitch = lock.enabled || lock.available;
        return HcScaffold(
          title: l10n.appLockTitle,
          icon: HcIcons.lock,
          body: HcScreenList(
            children: [
              const SizedBox(height: HcSpace.s2),
              HcCardList(
                children: [
                  HcRow(
                    key: const Key('app-lock-row'),
                    leading: const HcIcon(
                      HcIcons.lock,
                      color: HcColors.primary,
                    ),
                    title: l10n.appLockSwitch,
                    trailing: Semantics(
                      label: l10n.appLockSwitch,
                      child: HcSwitch(
                        key: const Key('app-lock-switch'),
                        value: lock.enabled,
                        onChanged: canSwitch ? _switch : null,
                      ),
                    ),
                  ),
                ],
              ),
              // One line; when it asks, the cover in the recent apps and
              // the absence of a code of its own are in the ⓘ.
              Padding(
                padding: const EdgeInsets.only(top: HcSpace.s2),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(l10n.appLockExplain, style: HcText.body),
                    ),
                    HcInfoButton(
                      key: const Key('app-lock-info'),
                      subject: l10n.appLockTitle,
                      text: l10n.appLockInfo,
                    ),
                  ],
                ),
              ),
              if (!lock.available)
                Padding(
                  padding: const EdgeInsets.only(top: HcSpace.s3),
                  child: Text(
                    l10n.appLockUnavailable,
                    key: const Key('app-lock-unavailable'),
                    style: HcText.body.copyWith(color: HcColors.textMuted),
                  ),
                ),
              HcSectionHeading(l10n.appLockDelayHeading),
              HcCardList(
                children: [
                  for (final delay in LockDelay.values)
                    HcRow(
                      key: Key('app-lock-delay-${delay.name}'),
                      title: _delayLabel(l10n, delay),
                      trailing: delay == lock.delay
                          ? const HcIcon(HcIcons.check, color: HcColors.primary)
                          : const SizedBox(width: HcComponent.iconSize),
                      onTap: lock.active ? () => lock.setDelay(delay) : null,
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

/// What the app shows while it is locked: nothing of the homes, and a
/// button that asks the system. It asks once by itself when it comes up.
class AppLockedScreen extends StatefulWidget {
  const AppLockedScreen({super.key, required this.lock});

  final AppLock lock;

  @override
  State<AppLockedScreen> createState() => _AppLockedScreenState();
}

class _AppLockedScreenState extends State<AppLockedScreen> {
  bool _refused = false;
  bool _asked = false;

  Future<void> _unlock() async {
    final reason = AppLocalizations.of(context).appLockUnlockReason;
    final ok = await widget.lock.unlock(reason);
    if (!ok && mounted) setState(() => _refused = true);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_asked) return;
    _asked = true;
    // After the first frame, so that the screen is up behind the prompt.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _unlock();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      key: const Key('app-locked'),
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(HcSpace.s4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const HcIcon(
                  HcIcons.lock,
                  size: HcSpace.s12,
                  color: HcColors.primary,
                ),
                const SizedBox(height: HcSpace.s4),
                Text(
                  l10n.appLockLocked,
                  style: HcText.cardTitle,
                  textAlign: TextAlign.center,
                ),
                if (_refused) ...[
                  const SizedBox(height: HcSpace.s3),
                  Text(
                    l10n.appLockRefused,
                    key: const Key('app-lock-refused'),
                    style: HcText.body.copyWith(color: HcColors.danger),
                    textAlign: TextAlign.center,
                  ),
                ],
                const SizedBox(height: HcSpace.s4),
                FilledButton(
                  key: const Key('app-lock-unlock'),
                  onPressed: _unlock,
                  child: Text(l10n.appLockUnlock),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Over the whole app, routes included: the cover while the app is not in
/// front and the lock is on (the list of recent apps then shows nothing),
/// and the lock screen while the app is locked. It passes the changes of
/// the app's place in the system to [AppLock].
class AppLockGate extends StatefulWidget {
  const AppLockGate({super.key, required this.lock, required this.child});

  final AppLock? lock;
  final Widget child;

  @override
  State<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends State<AppLockGate> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Read before the first frame is shown (the cover below holds it): a
    // lock that is on starts locked.
    widget.lock?.load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) =>
      widget.lock?.lifecycle(state);

  @override
  Widget build(BuildContext context) {
    final lock = widget.lock;
    if (lock == null) return widget.child;
    return ListenableBuilder(
      listenable: lock,
      builder: (context, _) {
        // The app stays built under the lock (a state in a form is not
        // lost) but is neither drawn nor reachable. While the setting is
        // being read it is covered too, so that a lock that is on never
        // shows the homes for one frame.
        return Stack(
          children: [
            ExcludeFocus(
              excluding: lock.locked || !lock.loaded,
              child: Offstage(offstage: lock.locked, child: widget.child),
            ),
            if (!lock.loaded)
              const Positioned.fill(
                child: ColoredBox(
                  key: Key('app-loading'),
                  color: HcColors.surface,
                ),
              )
            else if (lock.locked)
              Positioned.fill(child: AppLockedScreen(lock: lock))
            else if (lock.covered)
              const Positioned.fill(
                child: ColoredBox(
                  key: Key('app-cover'),
                  color: HcColors.surface,
                ),
              ),
          ],
        );
      },
    );
  }
}
