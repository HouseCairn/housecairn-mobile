// SPDX-License-Identifier: AGPL-3.0-only

// The optional lock of the app (lot 8, docs/adr/0020-app-lock.md): off unless
// turned on, asked after the delay and not before, nothing to turn on without
// a biometric or a code, the content of the app hidden from the list of recent
// apps only while the lock is on, and an update from a build that had no lock.

import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housecairn_mobile/core/app_lock.dart';
import 'package:housecairn_mobile/design/widgets.dart';
import 'package:housecairn_mobile/l10n/app_localizations_en.dart';
import 'package:housecairn_mobile/ui/app_lock_screens.dart';
import 'package:material_ui/material_ui.dart';

import 'support/app.dart';
import 'support/app_lock_fakes.dart';
import 'support/server_fake.dart' show MemoryStore;

const _paused = AppLifecycleState.paused;
const _resumed = AppLifecycleState.resumed;

Future<AppLock> _lock(
  MemoryStore store,
  FakeAuth auth,
  FakePrivacy privacy,
  TestClock clock,
) async {
  final lock = AppLock(
    store: store,
    auth: auth,
    privacy: privacy,
    now: clock.call,
  );
  await lock.load();
  return lock;
}

Uint8List _stored(String value) => Uint8List.fromList(utf8.encode(value));

void main() {
  final l10n = AppLocalizationsEn();
  late MemoryStore store;
  late FakeAuth auth;
  late FakePrivacy privacy;
  late TestClock clock;

  setUp(() {
    store = MemoryStore();
    auth = FakeAuth();
    privacy = FakePrivacy();
    clock = TestClock();
  });

  group('the lock', () {
    test(
      'is off by default: nothing stored, nothing asked, nothing hidden',
      () async {
        final lock = await _lock(store, auth, privacy, clock);
        expect(lock.enabled, isFalse);
        expect(lock.active, isFalse);
        expect(lock.locked, isFalse);
        lock.lifecycle(_paused);
        clock.advance(const Duration(hours: 3));
        lock.lifecycle(_resumed);
        expect(lock.locked, isFalse);
        expect(auth.asked, isEmpty);
        // Never flagged, not even once: the window stays as it was.
        expect(privacy.calls.where((on) => on), isEmpty);
        expect(store.values, isEmpty);
      },
    );

    test(
      'turning it on asks the system once; a refusal leaves it off',
      () async {
        final lock = await _lock(store, auth, privacy, clock);
        auth.accepts = false;
        expect(await lock.setEnabled(true, 'turn on'), isFalse);
        expect(lock.enabled, isFalse);
        expect(store.values, isEmpty);
        expect(privacy.hidden, isFalse);
        auth.accepts = true;
        expect(await lock.setEnabled(true, 'turn on'), isTrue);
        expect(auth.asked, ['turn on', 'turn on']);
        expect(lock.enabled, isTrue);
        expect(lock.delay, LockDelay.oneMinute, reason: 'the default is 1 min');
        expect(privacy.hidden, isTrue);
        // Turned on from the app, in front: it is not locked behind the person.
        expect(lock.locked, isFalse);
        expect(utf8.decode(store.values[AppLock.storeKey]!), '1;oneMinute');
      },
    );

    test(
      'turning it off asks the system too, and stops hiding the content',
      () async {
        final lock = await _lock(store, auth, privacy, clock);
        await lock.setEnabled(true, 'on');
        auth.accepts = false;
        expect(await lock.setEnabled(false, 'off'), isFalse);
        expect(lock.enabled, isTrue);
        expect(privacy.hidden, isTrue);
        auth.accepts = true;
        expect(await lock.setEnabled(false, 'off'), isTrue);
        expect(lock.enabled, isFalse);
        expect(privacy.hidden, isFalse);
      },
    );

    test('is asked after the delay, and not before', () async {
      for (final (delay, before, at) in [
        (LockDelay.immediately, null, Duration.zero),
        (
          LockDelay.oneMinute,
          const Duration(seconds: 59),
          const Duration(minutes: 1),
        ),
        (
          LockDelay.fiveMinutes,
          const Duration(minutes: 4, seconds: 59),
          const Duration(minutes: 5),
        ),
      ]) {
        final lock = await _lock(MemoryStore(), auth, privacy, clock);
        await lock.setEnabled(true, 'on');
        await lock.setDelay(delay);
        if (before != null) {
          lock.lifecycle(_paused);
          clock.advance(before);
          lock.lifecycle(_resumed);
          expect(lock.locked, isFalse, reason: '$delay: back before $before');
        }
        lock.lifecycle(_paused);
        clock.advance(at);
        lock.lifecycle(_resumed);
        expect(lock.locked, isTrue, reason: '$delay: back after $at');
      }
    });

    test(
      'a look at the list of recent apps does not lock, and covers',
      () async {
        final lock = await _lock(store, auth, privacy, clock);
        await lock.setEnabled(true, 'on');
        await lock.setDelay(LockDelay.immediately);
        lock.lifecycle(AppLifecycleState.inactive);
        expect(lock.covered, isTrue);
        lock.lifecycle(_resumed);
        expect(lock.covered, isFalse);
        expect(lock.locked, isFalse, reason: 'the app never left the front');
      },
    );

    test('the cover is only for an app that has the lock on', () async {
      final lock = await _lock(store, auth, privacy, clock);
      lock.lifecycle(AppLifecycleState.inactive);
      expect(lock.covered, isFalse);
      await lock.setEnabled(true, 'on');
      expect(lock.covered, isTrue);
      lock.lifecycle(_resumed);
      expect(lock.covered, isFalse);
    });

    test('unlocking asks the system, and a refusal keeps it locked', () async {
      final lock = await _lock(store, auth, privacy, clock);
      await lock.setEnabled(true, 'on');
      lock.lifecycle(_paused);
      clock.advance(const Duration(minutes: 2));
      lock.lifecycle(_resumed);
      expect(lock.locked, isTrue);
      auth.accepts = false;
      expect(await lock.unlock('open'), isFalse);
      expect(lock.locked, isTrue);
      auth.accepts = true;
      expect(await lock.unlock('open'), isTrue);
      expect(lock.locked, isFalse);
    });

    test('the prompt of the system, which sends the app to the background '
        'on some phones, does not lock it again', () async {
      store.values[AppLock.storeKey] = _stored('1;immediately');
      final prompt = _BackgroundingAuth(clock);
      final lock = AppLock(
        store: store,
        auth: prompt,
        privacy: privacy,
        now: clock.call,
      );
      prompt.lock = lock;
      await lock.load();
      expect(lock.locked, isTrue, reason: 'a cold start with the lock on');
      expect(await lock.unlock('open'), isTrue);
      expect(lock.locked, isFalse);
      // The same for a check made for the recovery code.
      expect(await lock.confirm('see the code'), isTrue);
      expect(lock.locked, isFalse);
    });

    test('leaving the app during the prompt, which the system then cancels, '
        'still locks it after the delay', () async {
      final slow = _SlowAuth();
      final lock = AppLock(
        store: store,
        auth: slow,
        privacy: privacy,
        now: clock.call,
      );
      await lock.load();
      await lock.setEnabled(true, 'on');
      slow.pending = Completer<bool>();
      final asked = lock.confirm('see the code');
      await Future<void>.delayed(Duration.zero);
      lock.lifecycle(AppLifecycleState.inactive);
      lock.lifecycle(AppLifecycleState.hidden);
      lock.lifecycle(_paused);
      // The system cancels the prompt: the app is still in the background.
      slow.pending!.complete(false);
      expect(await asked, isFalse);
      clock.advance(const Duration(hours: 2));
      lock.lifecycle(_resumed);
      expect(lock.locked, isTrue, reason: 'two hours away is not a prompt');
    });

    test('a prompt that ends with the app in front forgets its own '
        'trip to the background', () async {
      final slow = _SlowAuth();
      final lock = AppLock(
        store: store,
        auth: slow,
        privacy: privacy,
        now: clock.call,
      );
      await lock.load();
      await lock.setEnabled(true, 'on');
      await lock.setDelay(LockDelay.immediately);
      slow.pending = Completer<bool>();
      final asked = lock.confirm('see the code');
      await Future<void>.delayed(Duration.zero);
      lock.lifecycle(_paused);
      lock.lifecycle(_resumed);
      slow.pending!.complete(true);
      expect(await asked, isTrue);
      lock.lifecycle(_resumed);
      expect(lock.locked, isFalse);
    });

    for (final kind in ['unlock', 'confirm']) {
      test('a prompt that ends while the app is inactive, then resumed, '
          'with no delay: $kind does not lock it again', () async {
        final slow = _SlowAuth();
        final lock = AppLock(
          store: store,
          auth: slow,
          privacy: privacy,
          now: clock.call,
        );
        await lock.load();
        await lock.setEnabled(true, 'on');
        await lock.setDelay(LockDelay.immediately);
        if (kind == 'unlock') {
          lock.lifecycle(_paused);
          lock.lifecycle(_resumed);
          expect(lock.locked, isTrue);
        }
        slow.pending = Completer<bool>();
        final asked = kind == 'unlock'
            ? lock.unlock('open')
            : lock.confirm('see the code');
        await Future<void>.delayed(Duration.zero);
        // Face ID on iOS: inactive while the prompt is up, the answer comes,
        // then the app is resumed.
        lock.lifecycle(AppLifecycleState.inactive);
        slow.pending!.complete(true);
        expect(await asked, isTrue);
        lock.lifecycle(_resumed);
        expect(lock.locked, isFalse, reason: 'inactive alone is not leaving');
      });
    }

    test('a cold start with the lock on is locked', () async {
      store.values[AppLock.storeKey] = _stored('1;fiveMinutes');
      final lock = await _lock(store, auth, privacy, clock);
      expect(lock.locked, isTrue);
      expect(lock.delay, LockDelay.fiveMinutes);
      expect(privacy.hidden, isTrue);
    });

    test('a store that holds nothing of ours, or garbage, is off', () async {
      store.values[AppLock.storeKey] = _stored('what is this');
      final lock = await _lock(store, auth, privacy, clock);
      expect(lock.enabled, isFalse);
      expect(lock.locked, isFalse);
    });

    test('a phone with no biometric and no code cannot turn it on', () async {
      auth.hasAuth = false;
      final lock = await _lock(store, auth, privacy, clock);
      expect(lock.available, isFalse);
      expect(await lock.setEnabled(true, 'on'), isFalse);
      expect(auth.asked, isEmpty, reason: 'nothing to ask');
      expect(lock.enabled, isFalse);
      expect(privacy.hidden, isFalse);
    });

    test('a phone that lost its code stops asking, rather than lock the '
        'person out', () async {
      store.values[AppLock.storeKey] = _stored('1;oneMinute');
      auth.hasAuth = false;
      final lock = await _lock(store, auth, privacy, clock);
      expect(lock.enabled, isTrue);
      expect(lock.active, isFalse);
      expect(lock.locked, isFalse);
      expect(privacy.hidden, isFalse);
      // It is the system that comes back: the lock is on again.
      auth.hasAuth = true;
      await lock.refreshAvailability();
      expect(lock.active, isTrue);
      expect(privacy.hidden, isTrue);
    });

    test(
      'confirm: nothing asked while off, the system decides while on',
      () async {
        final lock = await _lock(store, auth, privacy, clock);
        expect(await lock.confirm('see the code'), isTrue);
        expect(auth.asked, isEmpty);
        await lock.setEnabled(true, 'on');
        auth.asked.clear();
        auth.accepts = false;
        expect(await lock.confirm('see the code'), isFalse);
        expect(auth.asked, ['see the code']);
        auth.accepts = true;
        expect(await lock.confirm('see the code'), isTrue);
      },
    );
  });

  group('the Android window', () {
    final calls = <MethodCall>[];
    setUp(() {
      calls.clear();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('app.housecairn.mobile/screen_privacy'),
            (call) async {
              calls.add(call);
              return null;
            },
          );
    });
    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('app.housecairn.mobile/screen_privacy'),
            null,
          );
    });

    test('is flagged secret only while the lock is on', () async {
      final lock = AppLock(
        store: store,
        auth: auth,
        privacy: const ChannelScreenPrivacy(),
        now: clock.call,
      );
      await lock.load();
      expect(calls.map((c) => c.arguments), [false]);
      await lock.setEnabled(true, 'on');
      expect(calls.last.method, 'secure');
      expect(calls.last.arguments, true);
      await lock.setEnabled(false, 'off');
      expect(calls.last.arguments, false);
    });
  });

  group('the app', () {
    testWidgets('an update from a build without the lock: the homes are '
        'there, nothing is asked, the row is in More', (tester) async {
      await onPhone(tester, height: 1400);
      // The phone has secrets of the earlier build, and no lock among them.
      store.values['some-key-of-an-earlier-build'] = _stored('x');
      final lock = AppLock(
        store: store,
        auth: auth,
        privacy: privacy,
        now: clock.call,
      );
      await pumpApp(tester, store: store, appLock: lock);
      expect(find.byKey(const Key('app-locked')), findsNothing);
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(auth.asked, isEmpty);
      expect(lock.enabled, isFalse);
      await tester.tap(destination('More'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('more-app-lock')), findsOneWidget);
    });

    testWidgets('locked: nothing of the app is shown until the system '
        'says it is you', (tester) async {
      await onPhone(tester, height: 1400);
      store.values[AppLock.storeKey] = _stored('1;oneMinute');
      auth.accepts = false;
      final lock = AppLock(
        store: store,
        auth: auth,
        privacy: privacy,
        now: clock.call,
      );
      await pumpApp(tester, store: store, appLock: lock);
      expect(find.byKey(const Key('app-locked')), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.text(l10n.appLockLocked), findsOneWidget);
      // The system asked by itself, and was refused: the person may retry.
      expect(auth.asked, [l10n.appLockUnlockReason]);
      expect(find.byKey(const Key('app-lock-refused')), findsOneWidget);
      auth.accepts = true;
      await tester.tap(find.byKey(const Key('app-lock-unlock')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('app-locked')), findsNothing);
      expect(find.byType(NavigationBar), findsOneWidget);
    });

    testWidgets('back from the background after the delay: asked again; '
        'before: not', (tester) async {
      await onPhone(tester, height: 1400);
      store.values[AppLock.storeKey] = _stored('1;oneMinute');
      final lock = AppLock(
        store: store,
        auth: auth,
        privacy: privacy,
        now: clock.call,
      );
      await pumpApp(tester, store: store, appLock: lock);
      expect(find.byType(NavigationBar), findsOneWidget, reason: 'unlocked');
      auth.asked.clear();
      // Away 30 seconds: back in front, no question.
      final binding = tester.binding;
      binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      clock.advance(const Duration(seconds: 30));
      binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('app-locked')), findsNothing);
      expect(auth.asked, isEmpty);
      // Away two minutes: the lock screen, and the system is asked.
      binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      clock.advance(const Duration(minutes: 2));
      binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(auth.asked, [l10n.appLockUnlockReason]);
      // The fake system said yes at once: the app is back.
      expect(find.byKey(const Key('app-locked')), findsNothing);
    });

    testWidgets('the preview of the recent apps shows a cover while the '
        'lock is on, and the content when it is off', (tester) async {
      await onPhone(tester, height: 1400);
      final off = AppLock(
        store: store,
        auth: auth,
        privacy: privacy,
        now: clock.call,
      );
      await pumpApp(tester, store: store, appLock: off);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      expect(find.byKey(const Key('app-cover')), findsNothing);
      expect(find.byType(NavigationBar), findsOneWidget);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      await off.setEnabled(true, 'on');
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      expect(find.byKey(const Key('app-cover')), findsOneWidget);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(find.byKey(const Key('app-cover')), findsNothing);
    });

    testWidgets('the screen of the lock: off, turned on after the system '
        'says yes, the delay chosen, then off again', (tester) async {
      await onPhone(tester, height: 1400);
      final lock = AppLock(
        store: store,
        auth: auth,
        privacy: privacy,
        now: clock.call,
      );
      await pumpApp(tester, store: store, appLock: lock);
      await tester.tap(destination('More'));
      await tester.pumpAndSettle();
      // The row of More shows the state of the lock, nothing else.
      String? rowText() => tester
          .widget<HcRow>(
            find.byKey(const Key('more-app-lock'), skipOffstage: false),
          )
          .text;
      expect(rowText(), l10n.appLockOff);
      await tester.tap(find.byKey(const Key('more-app-lock')));
      await tester.pumpAndSettle();
      expect(find.byType(AppLockScreen), findsOneWidget);
      // One line on the screen; the rest in the sheet of its ⓘ.
      expect(find.text(l10n.appLockExplain), findsOneWidget);
      await tester.tap(find.byKey(const Key('app-lock-info')));
      await tester.pumpAndSettle();
      expect(find.text(l10n.appLockInfo), findsOneWidget);
      await tester.tap(find.byKey(const Key('info-sheet-close')));
      await tester.pumpAndSettle();
      Switch? theSwitch() =>
          tester.widgetList<Switch>(find.byType(Switch)).first;
      expect(theSwitch()!.value, isFalse);
      // The choice of delay waits for the lock to be on.
      await tester.tap(find.byKey(const Key('app-lock-delay-fiveMinutes')));
      await tester.pump();
      expect(lock.delay, LockDelay.oneMinute);
      auth.accepts = false;
      await tester.tap(find.byType(Switch).first);
      await tester.pumpAndSettle();
      expect(lock.enabled, isFalse);
      expect(find.text(l10n.appLockNotTurnedOn), findsOneWidget);
      auth.accepts = true;
      await tester.pump(const Duration(seconds: 5));
      await tester.tap(find.byType(Switch).first);
      await tester.pumpAndSettle();
      expect(lock.enabled, isTrue);
      expect(privacy.hidden, isTrue);
      expect(rowText(), l10n.appLockOn);
      await tester.tap(find.byKey(const Key('app-lock-delay-fiveMinutes')));
      await tester.pumpAndSettle();
      expect(lock.delay, LockDelay.fiveMinutes);
      expect(utf8.decode(store.values[AppLock.storeKey]!), '1;fiveMinutes');
      // A refused turning off says the lock stays ON, not off.
      auth.accepts = false;
      await tester.tap(find.byType(Switch).first);
      await tester.pumpAndSettle();
      expect(lock.enabled, isTrue);
      expect(find.text(l10n.appLockNotTurnedOff), findsOneWidget);
      expect(find.text(l10n.appLockNotTurnedOn), findsNothing);
      auth.accepts = true;
      await tester.pump(const Duration(seconds: 5));
      await tester.tap(find.byType(Switch).first);
      await tester.pumpAndSettle();
      expect(lock.enabled, isFalse);
      expect(privacy.hidden, isFalse);
    });

    testWidgets('the screen of the lock on a phone with no biometric and no '
        'code: the switch is greyed, and says why', (tester) async {
      await onPhone(tester, height: 1400);
      auth.hasAuth = false;
      final lock = AppLock(
        store: store,
        auth: auth,
        privacy: privacy,
        now: clock.call,
      );
      await pumpApp(tester, store: store, appLock: lock);
      await tester.tap(destination('More'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('more-app-lock')));
      await tester.pumpAndSettle();
      final theSwitch = tester.widget<Switch>(find.byType(Switch).first);
      expect(theSwitch.onChanged, isNull);
      expect(find.text(l10n.appLockUnavailable), findsOneWidget);
      await tester.tap(find.byType(Switch).first, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(lock.enabled, isFalse);
      expect(auth.asked, isEmpty);
    });

    testWidgets('meets the guidelines of accessibility: the screen of the '
        'lock, and the lock screen', (tester) async {
      final semantics = tester.ensureSemantics();
      await onPhone(tester, height: 1400);
      final lock = AppLock(
        store: store,
        auth: auth,
        privacy: privacy,
        now: clock.call,
      );
      await pumpApp(tester, store: store, appLock: lock);
      await tester.tap(destination('More'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('more-app-lock')));
      await tester.pumpAndSettle();
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      semantics.dispose();
    });
  });
}

/// A system whose prompt takes the app out of the front and brings it back,
/// after a long time, as some phones do.
class _BackgroundingAuth implements SystemAuth {
  _BackgroundingAuth(this.clock);

  final TestClock clock;
  late AppLock lock;

  @override
  Future<bool> available() async => true;

  @override
  Future<bool> authenticate(String reason) async {
    lock.lifecycle(AppLifecycleState.paused);
    clock.advance(const Duration(minutes: 10));
    lock.lifecycle(AppLifecycleState.resumed);
    return true;
  }
}

/// A system prompt the test ends by hand.
class _SlowAuth implements SystemAuth {
  Completer<bool>? pending;

  @override
  Future<bool> available() async => true;

  @override
  Future<bool> authenticate(String reason) =>
      pending?.future ?? Future.value(true);
}
