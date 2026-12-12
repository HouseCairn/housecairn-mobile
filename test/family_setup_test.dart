// SPDX-License-Identifier: AGPL-3.0-only

// The way into the family from Settings (lot 6e3), over the in-memory
// relay: the address checked, a space started (recovery code, "Who are
// you?"), joined by invitation, recovered by the recovery code, an address
// that is not a relay, a full space; and the blob keys that survive a
// restart of the app.

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:housecairn_mobile/sync/background_sync.dart';
import 'package:housecairn_mobile/sync/crypto/wire.dart';
import 'package:housecairn_mobile/sync/family/invitation.dart';
import 'package:housecairn_mobile/sync/server_http.dart';
import 'package:housecairn_mobile/data/repository.dart';
import 'package:housecairn_mobile/domain/photos.dart';
import 'package:housecairn_mobile/sync/family/recovery.dart';
import 'package:housecairn_mobile/sync/crypto/keys.dart';
import 'package:housecairn_mobile/sync/family/blob_keys.dart';
import 'package:housecairn_mobile/sync/family/family_space.dart';
import 'package:housecairn_mobile/sync/family/family_sync.dart';
import 'package:housecairn_mobile/sync/family/sealed_transport.dart';
import 'package:housecairn_mobile/sync/mode.dart';
import 'package:housecairn_mobile/sync/server_address.dart';
import 'package:housecairn_mobile/core/app_lock.dart';
import 'package:housecairn_mobile/l10n/app_localizations.dart';
import 'package:housecairn_mobile/ui/family_screens.dart';
import 'package:housecairn_mobile/ui/relay_sees.dart';
import 'package:housecairn_mobile/ui/family_setup.dart';
import 'package:housecairn_mobile/ui/state.dart';
import 'package:housecairn_mobile/l10n/app_localizations_en.dart';
import 'package:housecairn_mobile/sync/operation.dart' show Op, SyncSnapshot;
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import 'support/app.dart';
import 'support/app_lock_fakes.dart';
import 'support/family_fixture.dart';
import 'support/fakes.dart';
import 'support/fixture.dart';
import 'support/memory_relay.dart';
import 'support/relay_clients.dart';
import 'support/server_fake.dart' show MemoryStore;

const address = 'https://relay.example.com';

ServerAddress get relayAddress => ServerAddress.parse(address).$1!;

/// Another phone of the family, made through the services the screens
/// call: it starts the space, with a home of its own.
Future<(AppState, FamilyDevice, RecoveryCode)> admin(
  MemoryRelay relay, {
  int seed = 7,
}) async {
  final repository = await openRepository(seed: seed);
  addTearDown(repository.db.close);
  await repository.createHome(name: 'Cottage');
  final state = AppState(
    repository,
    store: MemoryStore(),
    relayClients: MemoryRelayClients(relay),
    syncDelay: const Duration(days: 1),
  );
  addTearDown(state.dispose);
  final context = await state.familyContext(relayAddress);
  final (device, code) = await context.start();
  await state.enterFamily(relayAddress, device);
  await state.syncWithFamily();
  return (state, device, code);
}

/// What the app asked of the background task: `true` scheduled, `false`
/// cancelled.
class RecordingScheduler implements BackgroundScheduler {
  final calls = <bool>[];

  @override
  Future<void> setInFamily(bool inFamily) async => calls.add(inFamily);
}

/// Settings, then the row of family sync.
Future<void> openFamily(WidgetTester tester) async {
  await tester.tap(destination('More'));
  await tester.pumpAndSettle();
  await tester.scrollUntilVisible(find.byKey(const Key('way-row-server')), 100);
  await tester.ensureVisible(find.byKey(const Key('way-row-relay')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('way-row-relay')));
  await tester.pumpAndSettle();
}

Future<void> typeAddress(WidgetTester tester, String text) async {
  await tester.enterText(find.byKey(const Key('relay-address')), text);
  await tester.tap(find.byKey(const Key('relay-check')));
  await tester.pumpAndSettle();
}

/// "Who are you?": a new member by first name.
Future<void> iAm(WidgetTester tester, String name) async {
  expect(find.byType(WhoAreYouScreen), findsOneWidget);
  await tester.enterText(find.byKey(const Key('who-new-name')), name);
  await tester.tap(find.byKey(const Key('who-add')));
  await tester.pumpAndSettle();
}

/// The sync a change asked for runs, so that no timer is left.
Future<void> settle(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 3));
  await tester.pumpAndSettle();
}

void main() {
  final l10n = AppLocalizationsEn();

  testWidgets('an address that is not a relay, or not https, is refused '
      'with a clear message, and nothing is stored', (tester) async {
    await onPhone(tester);
    final relay = MemoryRelay(crypto);
    final state = await pumpApp(
      tester,
      store: MemoryStore(),
      relayClients: MemoryRelayClients(relay),
    );
    await openFamily(tester);
    expect(find.byType(RelayAddressScreen), findsOneWidget);
    await typeAddress(tester, 'https://www.example.com');
    expect(find.text(l10n.relayNotARelay), findsOneWidget);
    await typeAddress(tester, 'http://relay.example.com');
    expect(
      find.textContaining('https://'),
      findsWidgets,
      reason: 'the refusal of plain HTTP names https://',
    );
    await typeAddress(tester, 'not an address');
    expect(find.text(l10n.serverAddressInvalid), findsOneWidget);
    expect(find.byKey(const Key('family-start')), findsNothing);
    expect(state.syncMode, SyncMode.alone);
    expect(await state.repository.relayAddress(), isNull);
  });

  testWidgets('start a space: the recovery code once, "Who are you?", then '
      'Settings in the family way, synced, and the invitation QR', (
    tester,
  ) async {
    await onPhone(tester, height: 1400);
    final relay = MemoryRelay(crypto);
    final clients = MemoryRelayClients(relay);
    final state = await pumpApp(
      tester,
      store: MemoryStore(),
      relayClients: clients,
    );
    await openFamily(tester);
    await typeAddress(tester, address);
    await tester.tap(find.byKey(const Key('family-start')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('recovery-code')), findsOneWidget);
    // The way is stored once the space exists: the code is shown after.
    expect(state.syncMode, SyncMode.relay);
    await writeCodeDown(tester);
    await iAm(tester, 'Robin');
    expect(find.byType(RelayAddressScreen), findsNothing);
    expect(find.byType(WhoAreYouScreen), findsNothing);
    expect(await state.repository.ownMember(), isNotNull);
    expect(await state.repository.relayAddress(), address);
    // One client per identity: this phone's, asked again for each step.
    expect(clients.asked.toSet(), hasLength(1));
    await settle(tester);
    await state.syncWithFamily();
    await tester.pumpAndSettle();
    expect(await state.unsentChanges(), isEmpty);
    expect(state.familySync.lastSync, isNotNull);
    // Settings: the relay, the state of the sync, the invitation.
    await tester.scrollUntilVisible(find.byKey(const Key('family-sync')), 100);
    expect(
      find.descendant(
        of: find.byKey(const Key('family-sync')),
        matching: find.textContaining(l10n.syncLast('').trim()),
      ),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(
      find.byKey(const Key('family-invite-row')),
      100,
    );
    // Whole, not only its top edge: the rows of More are shorter.
    await tester.ensureVisible(find.byKey(const Key('family-invite-row')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('family-invite-row')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('family-invite-qr')), findsOneWidget);
    await settle(tester);
  });

  testWidgets('join by invitation: the code typed on the other phone, "Who '
      'are you?", then the homes of the family come', (tester) async {
    await onPhone(tester, height: 1400);
    final relay = MemoryRelay(crypto);
    final (a, aDevice, _) = await admin(relay);
    final state = await pumpApp(
      tester,
      store: MemoryStore(),
      relayClients: MemoryRelayClients(relay),
    );
    await openFamily(tester);
    await typeAddress(tester, address);
    await tester.tap(find.byKey(const Key('family-join')));
    await tester.pumpAndSettle();
    final invitation = await aDevice.invite(address);
    await tester.enterText(
      find.byKey(const Key('family-join-text')),
      invitation.toText(),
    );
    await tester.tap(find.byKey(const Key('family-join-claim')));
    await tester.pumpAndSettle();
    // The other phone reads the claim and the person types the code there.
    final claim = (await aDevice.request(invitation))!;
    final shown = tester
        .widget<Text>(
          find.descendant(
            of: find.byKey(const Key('family-join-code')),
            matching: find.byType(Text),
          ),
        )
        .data!
        .replaceAll(' ', '');
    expect(shown, claim.code);
    await aDevice.admit(claim, typed: shown);
    await tester.tap(find.byKey(const Key('family-join-done')));
    await tester.pumpAndSettle();
    await iAm(tester, 'Sam');
    expect(state.syncMode, SyncMode.relay);
    await settle(tester);
    await state.syncWithFamily();
    await tester.pumpAndSettle();
    expect(state.homes.map((h) => h.name), contains('Cottage'));
    // And back: a home of this phone reaches the first one.
    await a.syncWithFamily();
    expect(a.homes.length, greaterThan(1));
  });

  testWidgets('recover with the recovery code: this phone is an admin of the '
      'family, after "Who are you?"', (tester) async {
    await onPhone(tester, height: 1400);
    final relay = MemoryRelay(crypto);
    final (_, _, code) = await admin(relay);
    final state = await pumpApp(
      tester,
      store: MemoryStore(),
      relayClients: MemoryRelayClients(relay),
    );
    await openFamily(tester);
    await typeAddress(tester, address);
    await tester.tap(find.byKey(const Key('family-recover')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('recover-code')),
      code.text(crypto),
    );
    await tester.tap(find.byKey(const Key('recover-continue')));
    await tester.pumpAndSettle();
    await iAm(tester, 'Robin');
    expect(state.syncMode, SyncMode.relay);
    final device = (await state.familyDevice())!;
    expect(device.isAdmin, isTrue);
    await settle(tester);
    await state.syncWithFamily();
    await tester.pumpAndSettle();
    expect(state.homes.map((h) => h.name), contains('Cottage'));
  });

  test('a full space is said without jargon, and the photo waits on '
      'the phone until there is room', () async {
    final relay = MemoryRelay(crypto);
    final (a, _, _) = await admin(relay);
    relay.full = true;
    final home = a.homes.first.id;
    final room = await a.repository.createRoom(home, name: 'Hall');
    await a.repository.addPhoto(
      home,
      processPhoto(jpegWithGps(width: 40, orientation: 1)),
      roomId: room,
    );
    await a.syncWithFamily();
    expect(a.familySync.quotaFull, isTrue);
    expect((await a.repository.fileQueue()).toSend, 1);
    expect(
      familySyncText(l10n, a.familySync, waiting: 1),
      l10n.familySyncQuotaFull,
    );
    relay.full = false;
    await a.retryFiles();
    expect(a.familySync.quotaFull, isFalse);
    expect((await a.repository.fileQueue()).toSend, 0);
  });

  test('the state of the sync in one line', () {
    final s = FamilySyncStatus();
    expect(familySyncText(l10n, s), l10n.syncNever);
    expect(
      familySyncText(l10n, s, waiting: 2),
      '${l10n.syncNever} ${l10n.familySyncWaiting(2)}',
    );
    s.unreachable = true;
    expect(familySyncText(l10n, s), l10n.familySyncUnreachable);
    s.quotaFull = true;
    expect(familySyncText(l10n, s), l10n.familySyncQuotaFull);
    s.removed = true;
    expect(familySyncText(l10n, s), l10n.familySyncRemoved);
    s.running = true;
    expect(familySyncText(l10n, s), l10n.syncRunning);
    s.reset();
    s.pausedFor = const Duration(seconds: 30);
    expect(familySyncText(l10n, s), l10n.familySyncPaused);
  });

  // ---------- after the app was closed, leaving, states (lot 6e3, follow-up)

  /// The app closed and opened again over the same phone: its database and
  /// its secure store stay, the rest is made again.
  Future<AppState> reopen(
    WidgetTester tester,
    AppState before, {
    required MemoryStore store,
    required InstallMark mark,
    required MemoryRelay relay,
  }) => pumpApp(
    tester,
    again: before.repository,
    store: store,
    installMark: mark,
    relayClients: MemoryRelayClients(relay),
  );

  String shownCode(WidgetTester tester) => shownRecoveryCode(tester);

  testWidgets('the recovery code of a new family is shown again at each '
      'opening until it is written down, then it is gone', (tester) async {
    await onPhone(tester, height: 1400);
    final relay = MemoryRelay(crypto);
    final store = MemoryStore();
    final mark = MemoryInstallMark();
    final first = await pumpApp(
      tester,
      store: store,
      installMark: mark,
      relayClients: MemoryRelayClients(relay),
    );
    await openFamily(tester);
    await typeAddress(tester, address);
    await tester.tap(find.byKey(const Key('family-start')));
    await tester.pumpAndSettle();
    final code = shownCode(tester);
    expect(store.values.keys, contains(SyncKeyStore.recoveryCodeKey));
    // The app is closed here, before "I wrote it down": twice.
    for (var run = 0; run < 2; run++) {
      await reopen(tester, first, store: store, mark: mark, relay: relay);
      expect(find.byKey(const Key('recovery-code')), findsOneWidget);
      expect(shownCode(tester), code);
      expect(find.byType(NavigationBar), findsNothing);
    }
    await writeCodeDown(tester);
    expect(store.values.keys, isNot(contains(SyncKeyStore.recoveryCodeKey)));
    expect(find.byKey(const Key('recovery-code')), findsNothing);
    // The phone has no member yet: "Who are you?" follows the code.
    expect(find.byType(WhoAreYouScreen), findsOneWidget);
    await reopen(tester, first, store: store, mark: mark, relay: relay);
    expect(find.byKey(const Key('recovery-code')), findsNothing);
    await settle(tester);
  });

  testWidgets('a phone closed before "Who are you?" is asked at the opening, '
      'may answer later, and finds the row in Settings', (tester) async {
    await onPhone(tester, height: 1400);
    final relay = MemoryRelay(crypto);
    final store = MemoryStore();
    final mark = MemoryInstallMark();
    final first = await pumpApp(
      tester,
      store: store,
      installMark: mark,
      relayClients: MemoryRelayClients(relay),
    );
    final context = await first.familyContext(relayAddress);
    final (device, _) = await context.start();
    await first.enterFamily(relayAddress, device);
    expect(await first.repository.ownMember(), isNull);
    await settle(tester);
    final second = await reopen(
      tester,
      first,
      store: store,
      mark: mark,
      relay: relay,
    );
    expect(find.byType(WhoAreYouScreen), findsOneWidget);
    // Not now: the app is there, and Settings offers it.
    await back(tester);
    expect(find.byType(WhoAreYouScreen), findsNothing);
    expect(find.byType(NavigationBar), findsOneWidget);
    await tester.tap(destination('More'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const Key('family-who-row')),
      100,
    );
    await tester.ensureVisible(find.byKey(const Key('family-who-row')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('family-who-row')));
    await tester.pumpAndSettle();
    await iAm(tester, 'Robin');
    expect(find.byType(WhoAreYouScreen), findsNothing);
    expect(await second.repository.ownMember(), isNotNull);
    expect(find.byKey(const Key('family-who-row')), findsNothing);
    // Answered: not asked again at the next opening.
    await reopen(tester, first, store: store, mark: mark, relay: relay);
    expect(find.byType(WhoAreYouScreen), findsNothing);
    await settle(tester);
  });

  /// A phone in the family: started through the services of the screens, a
  /// member chosen, a blob key and a recovery code kept in the secure store.
  Future<(AppState, MemoryStore)> familyPhone(WidgetTester tester) async {
    await onPhone(tester, height: 1400);
    final relay = MemoryRelay(crypto);
    final store = MemoryStore();
    final mark = MemoryInstallMark();
    final state = await pumpApp(
      tester,
      store: store,
      installMark: mark,
      relayClients: MemoryRelayClients(relay),
    );
    final context = await state.familyContext(relayAddress);
    final (device, _) = await context.start();
    await state.enterFamily(relayAddress, device);
    await state.repository.setOwnMember(
      await state.repository.addMember('Robin'),
    );
    final keys = SyncKeyStore(crypto, store, mark);
    await StoredBlobKeys(keys)
        .keep('f1', (key: Uint8List.fromList(List.filled(32, 7)), size: 9));
    await keys.putRecoveryCode('not-confirmed');
    await settle(tester);
    return (state, store);
  }

  Future<void> tapLeaveRow(WidgetTester tester) async {
    await tester.tap(destination('More'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const Key('family-leave-row')),
      100,
    );
    await tester.ensureVisible(find.byKey(const Key('family-leave-row')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('family-leave-row')));
    await tester.pumpAndSettle();
  }

  testWidgets('leave the family: asked first, then alone again with the data '
      'kept and the keys of the family forgotten', (tester) async {
    final (state, store) = await familyPhone(tester);
    final homes = state.homes.map((h) => h.id).toList();
    expect(store.values.keys.where((k) => k.startsWith('sync_')), isNotEmpty);
    await tapLeaveRow(tester);
    expect(find.byKey(const Key('family-leave')), findsOneWidget);
    expect(find.text(l10n.familyLeaveText), findsOneWidget);
    await tester.tap(find.byKey(const Key('way-cancel')));
    await tester.pumpAndSettle();
    // Cancelled: nothing changed.
    expect(state.syncMode, SyncMode.relay);
    expect(await state.repository.relayAddress(), address);
    await tester.tap(find.byKey(const Key('family-leave-row')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('way-confirm')));
    await tester.pumpAndSettle();
    expect(state.syncMode, SyncMode.alone);
    expect(await state.repository.storedSyncMode(), SyncMode.alone);
    expect(await state.repository.relayAddress(), isNull);
    expect(await state.repository.familySpace(), isNull);
    expect(await state.repository.familySending.read(), isNull);
    expect(await state.repository.syncCursor(), isNull);
    expect(await state.familyLink(), isNull);
    // The device keys, the epoch keys, the blob keys and the code.
    expect(store.values.keys.where((k) => k.startsWith('sync_')), isEmpty);
    // The data stays on the phone.
    expect(state.homes.map((h) => h.id).toList(), homes);
    expect(find.byKey(const Key('family-leave-row')), findsNothing);
    expect(find.byKey(const Key('family-sync')), findsNothing);
    await settle(tester);
  });

  testWidgets('the row of the first way leads out of the family too, and '
      'the server stays closed from it', (tester) async {
    final (state, _) = await familyPhone(tester);
    await tester.tap(destination('More'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const Key('way-row-server')),
      100,
    );
    await tester.ensureVisible(find.byKey(const Key('way-row-server')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('way-row-server')));
    await tester.pumpAndSettle();
    expect(find.text(l10n.familyLeaveOtherWayFirst), findsOneWidget);
    await tester.tap(find.byKey(const Key('way-message-ok')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('way-row-alone')));
    await tester.tap(find.byKey(const Key('way-row-alone')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('family-leave')), findsOneWidget);
    await tester.tap(find.byKey(const Key('way-confirm')));
    await tester.pumpAndSettle();
    expect(state.syncMode, SyncMode.alone);
    await settle(tester);
  });

  test('a phone the family no longer knows (restored without its keys) '
      'leaves all the same, with nothing to ask the relay', () async {
    final relay = MemoryRelay(crypto);
    final repository = await openRepository(seed: 7);
    addTearDown(repository.db.close);
    await repository.createHome(name: 'Cottage');
    final first = AppState(
      repository,
      store: MemoryStore(),
      relayClients: MemoryRelayClients(relay),
      syncDelay: const Duration(days: 1),
    );
    addTearDown(first.dispose);
    final (device, _) = await (await first.familyContext(relayAddress)).start();
    await first.enterFamily(relayAddress, device);
    await first.syncWithFamily();
    // The database comes back on another phone, the keys do not.
    final restored = AppState(
      repository,
      store: MemoryStore(),
      installMark: MemoryInstallMark(),
      relayClients: MemoryRelayClients(relay),
      syncDelay: const Duration(days: 1),
    );
    addTearDown(restored.dispose);
    await restored.refresh();
    expect(restored.syncMode, SyncMode.relay);
    await restored.syncWithFamily();
    expect(restored.familySync.removed, isTrue);
    expect(familySyncText(l10n, restored.familySync), l10n.familySyncRemoved);
    // The relay does not answer either: leaving does not depend on it.
    relay.down = const ServerHttpException(ServerHttpFailure.unreachable);
    await restored.leaveFamily();
    expect(restored.syncMode, SyncMode.alone);
    expect(await repository.relayAddress(), isNull);
    expect(await repository.familySpace(), isNull);
    expect(restored.familySync.removed, isFalse);
    expect((await repository.homes()).map((h) => h.name), ['Cottage']);
  });

  /// A phone with a database of its own, in no family yet.
  Future<AppState> freshPhone(MemoryRelay relay, {int seed = 11}) async {
    final repository = await openRepository(seed: seed);
    addTearDown(repository.db.close);
    await repository.createHome(name: 'Flat');
    final state = AppState(
      repository,
      store: MemoryStore(),
      relayClients: MemoryRelayClients(relay),
      syncDelay: const Duration(days: 1),
    );
    addTearDown(state.dispose);
    return state;
  }

  /// [state] joins the family of [host] by an invitation, through the
  /// services the screens call, and enters it.
  Future<void> joinBy(AppState state, FamilyDevice host) async {
    final context = await state.familyContext(relayAddress);
    final invitation = await host.invite(address);
    final joining = JoiningPhone(
      crypto,
      context.relay,
      Invitation.parse(invitation.toText()),
      id: context.deviceId,
      keys: context.keys,
      name: 'Sam',
    );
    final shown = await joining.claim();
    final claim = (await host.request(invitation))!;
    await host.admit(claim, typed: shown);
    final device = await joining.join(now: context.now);
    await state.enterFamily(relayAddress, device);
    await state.syncWithFamily();
  }

  test('a phone that left the family joins the same family again by a new '
      'invitation, under a new device id', () async {
    final relay = MemoryRelay(crypto);
    final (_, boss, _) = await admin(relay);
    final phone = await freshPhone(relay);
    await joinBy(phone, boss);
    final before = phone.repository.deviceB64;
    expect(phone.syncMode, SyncMode.relay);
    await phone.leaveFamily();
    expect(phone.syncMode, SyncMode.alone);
    expect(phone.repository.deviceB64, isNot(before));
    await joinBy(phone, boss);
    expect(phone.syncMode, SyncMode.relay);
    expect(phone.familySync.failed, isFalse);
    expect(phone.familySync.removed, isFalse);
    final device = (await phone.familyDevice())!;
    expect(b64(device.id), phone.repository.deviceB64);
  });

  test('a phone the admin removed leaves, then joins the same family again '
      'by a new invitation', () async {
    final relay = MemoryRelay(crypto);
    final (_, boss, _) = await admin(relay);
    final phone = await freshPhone(relay);
    await joinBy(phone, boss);
    final old = unb64(phone.repository.deviceB64, length: 16);
    await boss.remove(old);
    expect(boss.state.device(old)?.removed, isTrue);
    await phone.leaveFamily();
    await joinBy(phone, boss);
    expect(phone.familySync.removed, isFalse);
    expect(phone.familySync.failed, isFalse);
    expect(phone.syncMode, SyncMode.relay);
  });

  test(
    'a phone that left the family recovers it by the recovery code',
    () async {
      final relay = MemoryRelay(crypto);
      final (_, boss, code) = await admin(relay);
      final phone = await freshPhone(relay);
      await joinBy(phone, boss);
      final before = phone.repository.deviceB64;
      await phone.leaveFamily();
      final context = await phone.familyContext(relayAddress);
      expect(b64(context.deviceId), isNot(before));
      final device = await FamilyDevice.recover(
        crypto,
        context.relay,
        code,
        id: context.deviceId,
        keys: context.keys,
        now: context.now,
        relayOf: context.relayOf,
      );
      await phone.enterFamily(relayAddress, device);
      await phone.syncWithFamily();
      expect(device.isAdmin, isTrue);
      expect(phone.familySync.removed, isFalse);
      expect(phone.familySync.failed, isFalse);
    },
  );

  test('the new device id of a phone that left survives a restart: it is '
      'not taken for a restored database', () async {
    final relay = MemoryRelay(crypto);
    final (_, boss, _) = await admin(relay);
    final phone = await freshPhone(relay);
    await joinBy(phone, boss);
    await phone.leaveFamily();
    final store = phone.store as MemoryStore;
    expect(
      store.values[Repository.deviceMarkerKey],
      isNotNull,
      reason: 'the new id is bound in the secure store',
    );
    final marker = b64(store.values[Repository.deviceMarkerKey]!);
    expect(marker, phone.repository.deviceB64);
  });

  test('a round asked while the phone leaves is not run, and the one in '
      'flight ends before the keys are forgotten', () async {
    final relay = MemoryRelay(crypto);
    final (state, _, _) = await admin(relay);
    await state.repository.createRoom(state.homes.first.id, name: 'Hall');
    final gate = Completer<void>();
    relay.hold = gate;
    final inFlight = state.syncWithFamily();
    await Future<void>.delayed(Duration.zero);
    final leaving = state.leaveFamily();
    await Future<void>.delayed(Duration.zero);
    final seen = relay.calls.length;
    // A round asked now takes no link and asks nothing of the relay.
    expect(await state.syncWithFamily(), isNull);
    expect(await state.familyLink(), isNull);
    expect(relay.calls.length, seen);
    relay.hold = null;
    gate.complete();
    await inFlight;
    await leaving;
    expect(state.syncMode, SyncMode.alone);
    expect(await state.repository.syncCursor(), isNull);
    expect(await state.repository.familySending.read(), isNull);
    expect(await state.familyLink(), isNull);
    // Nothing was sent to the relay once the phone started to leave.
    expect(relay.calls.sublist(seen), isNot(contains('postBatch')));
  });

  test(
    'what waits to be sent for the family left is dropped: a room made '
    'offline in a home of A reaches neither A nor B, and stays here',
    () async {
      final relay = MemoryRelay(crypto);
      final (_, bossA, _) = await admin(relay);
      final (stateB, bossB, _) = await admin(relay, seed: 9);
      final phone = await freshPhone(relay);
      await joinBy(phone, bossA);
      final flat = phone.homes.firstWhere((h) => h.name == 'Flat').id;
      relay.down = const ServerHttpException(ServerHttpFailure.unreachable);
      await phone.repository.createRoom(flat, name: 'Attic');
      await phone.syncWithFamily();
      expect(phone.familySync.unreachable, isTrue);
      expect(await phone.repository.outgoing(), isNotEmpty);
      await phone.leaveFamily();
      relay.down = null;
      // Nothing waits; the data stays on the phone.
      expect(await phone.repository.outgoing(), isEmpty);
      expect(
        (await phone.repository.rooms(flat)).map((r) => r.name),
        contains('Attic'),
      );
      // Written while out of any family: kept here only too.
      await phone.repository.createRoom(flat, name: 'Cellar');
      expect(await phone.repository.outgoing(), isEmpty);
      await joinBy(phone, bossB);
      await phone.repository.createRoom(flat, name: 'Porch');
      await phone.syncWithFamily();
      await stateB.syncWithFamily();
      final namesB = [
        for (final h in await stateB.repository.homes()) ...[
          h.name,
          for (final r in await stateB.repository.rooms(h.id)) r.name,
        ],
      ];
      expect(namesB, isNot(contains('Flat')));
      expect(namesB, isNot(contains('Attic')));
      expect(namesB, isNot(contains('Cellar')));
      expect(namesB, isNot(contains('Porch')));
      // Nor would a snapshot this phone makes for B.
      final rows = (await phone.repository.snapshot(forFamily: true)).rows;
      expect(rows.where((r) => r.home == flat), isEmpty);
      // A backup keeps the home.
      final all = (await phone.repository.snapshot()).rows;
      expect(all.where((r) => r.home == flat), isNotEmpty);
    },
  );

  test('a phone back in the family it left syncs the homes of that family '
      'again', () async {
    final relay = MemoryRelay(crypto);
    final (_, boss, _) = await admin(relay);
    final phone = await freshPhone(relay);
    await joinBy(phone, boss);
    final flat = phone.homes.firstWhere((h) => h.name == 'Flat').id;
    await phone.leaveFamily();
    expect(await phone.repository.leftHomes(), contains(flat));
    await joinBy(phone, boss);
    expect(await phone.repository.leftHomes(), isNot(contains(flat)));
    await phone.repository.createRoom(flat, name: 'Attic');
    expect(await phone.repository.outgoing(), isNotEmpty);
  });

  test('the operations kept in pending for a home left stay out of a snapshot '
      'of a family, a backup keeps them', () async {
    final relay = MemoryRelay(crypto);
    final (_, boss, _) = await admin(relay);
    final phone = await freshPhone(relay);
    await joinBy(phone, boss);
    final flat = phone.homes.firstWhere((h) => h.name == 'Flat').id;
    await phone.leaveFamily();
    // A home made after leaving is not one of the homes left.
    final later = await phone.repository.createHome(name: 'Later');
    for (final (key, home) in [('k-left', flat), ('k-later', later)]) {
      await phone.repository.db.customStatement(
        'INSERT INTO pending (key, entity, home_id, body) VALUES (?, ?, ?, ?)',
        [
          key,
          'tasks.attachment',
          Uint8List.fromList(Uuid.parse(home)),
          jsonEncode({Op.type: 'tasks.attachment', Op.home: home, Op.id: key}),
        ],
      );
    }
    List<Object?> ids(SyncSnapshot s) => [for (final p in s.pending) p[Op.id]];
    expect(ids(await phone.repository.snapshot(forFamily: true)), ['k-later']);
    expect(
      ids(await phone.repository.snapshot()),
      unorderedEquals(['k-left', 'k-later']),
    );
  });

  test(
    'nothing of the family left goes to the next one: its members and '
    'what waits in pending stay out, and come back with the family',
    () async {
      final relay = MemoryRelay(crypto);
      final (_, bossA, _) = await admin(relay);
      final (_, bossB, _) = await admin(relay, seed: 9);
      final phone = await freshPhone(relay);
      await joinBy(phone, bossA);
      final old = await phone.repository.addMember('Sam');
      final oldOperation = (await phone.repository.outgoing())
          .map((o) => o.operation)
          .firstWhere((o) => o[Op.id] == old);
      await phone.syncWithFamily();
      Future<List<String>> familyRows() async => [
        for (final r in (await phone.repository.snapshot(forFamily: true)).rows)
          if (r.type.startsWith('family.')) r.id,
      ];
      expect(await familyRows(), contains(old));
      await phone.leaveFamily();
      expect(
        await phone.repository.leftFamilyRows(),
        contains('family.member|$old'),
      );
      await joinBy(phone, bossB);
      // A body for a row of the family left, kept in pending.
      await phone.repository.db.customStatement(
        'INSERT INTO pending (key, entity, home_id, body) VALUES (?, ?, ?, ?)',
        ['k-old', 'family.member', null, jsonEncode(oldOperation)],
      );
      final fresh = await phone.repository.addMember('Alex');
      expect(await phone.repository.outgoing(), isNotEmpty);
      final rows = await familyRows();
      expect(rows, isNot(contains(old)), reason: 'a member of the family left');
      expect(rows, contains(fresh), reason: 'a member made in this one');
      expect([
        for (final p in (await phone.repository.snapshot(
          forFamily: true,
        )).pending)
          p[Op.id],
      ], isNot(contains(old)));
      for (final o in await phone.repository.outgoing()) {
        expect(o.operation[Op.id], isNot(old));
      }
      // The backup keeps it all.
      expect([
        for (final p in (await phone.repository.snapshot()).pending) p[Op.id],
      ], contains(old));
      expect(
        (await phone.repository.snapshot()).rows.map((r) => r.id),
        contains(old),
      );
      // Back in the first family: its members are its again.
      await phone.leaveFamily();
      await joinBy(phone, bossA);
      expect(
        await phone.repository.leftFamilyRows(),
        isNot(contains('family.member|$old')),
      );
      expect(await familyRows(), contains(old));
    },
  );

  test('the members of the family left are no members of the next one: not '
      'listed, not assignable, not an assignee, nothing sent for them, and '
      'they are back with their family', () async {
    final relay = MemoryRelay(crypto);
    final (_, bossA, _) = await admin(relay);
    final (_, bossB, _) = await admin(relay, seed: 9);
    final phone = await freshPhone(relay);
    final repo = phone.repository;
    await joinBy(phone, bossA);
    final sam = await repo.addMember('Sam');
    final home = (await repo.homes()).first.id;
    final task = await repo.createTask(home, const TaskInput(title: 'Gutters'));
    await repo.assignTask(task, sam);
    expect((await repo.assigneeOf(task))?.name, 'Sam');
    await phone.syncWithFamily();
    await phone.leaveFamily();
    await joinBy(phone, bossB);
    final alex = await repo.addMember('Alex');
    expect([for (final m in await repo.members()) m.id], [alex]);
    expect(await repo.assigneeOf(task), isNull);
    await expectLater(
      repo.assignTask(task, sam),
      throwsA(
        isA<Refused>().having((r) => r.reason, 'reason', Refusal.notFound),
      ),
    );
    // On a home made in this family, where operations are written.
    final cottage = await repo.createHome(name: 'Cottage');
    final fresh = await repo.createTask(
      cottage,
      const TaskInput(title: 'Roof'),
    );
    await repo.assignTask(fresh, alex);
    final sent = await repo.outgoing();
    expect(sent, isNotEmpty);
    expect(sent.map((o) => jsonEncode(o.operation)), contains(contains(alex)));
    for (final o in sent) {
      expect(jsonEncode(o.operation), isNot(contains(sam)));
    }
    await phone.leaveFamily();
    await joinBy(phone, bossA);
    expect((await repo.members()).map((m) => m.id), contains(sam));
  });

  test('a round of an entry in the family writes neither a cursor nor a '
      'pause once the phone left, nor after it entered a family again, the '
      'same one included', () async {
    final relay = MemoryRelay(crypto);
    final (_, bossA, _) = await admin(relay);
    final (_, bossB, _) = await admin(relay, seed: 9);
    final phone = await freshPhone(relay);
    final repo = phone.repository;
    await joinBy(phone, bossA);
    final a = b64(bossA.space);
    final b = b64(bossB.space);
    final until = DateTime.utc(2030);
    final first = (await repo.familyEntry(a))!;
    expect(await repo.familyEntry(a), first, reason: 'read again, the same');
    expect(await repo.familyEntry(b), isNull, reason: 'not the space here');
    expect(await repo.advanceSyncCursor(5, entry: first), isTrue);
    await phone.leaveFamily();
    expect(await repo.familyEntry(a), isNull);
    expect(await repo.holdsFamilyEntry(first), isFalse);
    expect(await repo.advanceSyncCursor(7, entry: first), isFalse);
    expect(await repo.pauseSyncUntil(until, entry: first), isFalse);
    expect(await repo.syncCursor(), isNull);
    expect(await repo.syncPausedUntil(), isNull);
    // Back in the same family: a new entry, the round of the first one
    // still writes nothing.
    await joinBy(phone, bossA);
    final second = (await repo.familyEntry(a))!;
    expect(second, isNot(first));
    final cursor = await repo.syncCursor();
    expect(await repo.advanceSyncCursor(7, entry: first), isFalse);
    expect(await repo.pauseSyncUntil(until, entry: first), isFalse);
    expect(await repo.syncCursor(), cursor);
    expect(await repo.syncPausedUntil(), isNull);
    await phone.leaveFamily();
    await joinBy(phone, bossB);
    final third = (await repo.familyEntry(b))!;
    expect(await repo.advanceSyncCursor(7, entry: second), isFalse);
    expect(await repo.pauseSyncUntil(until, entry: second), isFalse);
    expect(await repo.syncPausedUntil(), isNull);
    expect(await repo.advanceSyncCursor(9, entry: third), isTrue);
    expect(await repo.syncCursor(), 9);
    expect(await repo.pauseSyncUntil(until, entry: third), isTrue);
    expect(await repo.syncPausedUntil(), until);
  });

  /// The probe of the review: a round of the family of [bossA] (the
  /// background task, in another isolate, or a round past the wait of the
  /// leave) held in its pull of a page that holds a room of A, while the
  /// phone leaves A and [enter]s a family; then that round goes on. A blob
  /// of A no row of the phone refers to is old enough to be swept, and the
  /// round sends a snapshot as soon as one batch came after the last.
  Future<({FamilySyncResult result, Uint8List orphan})> survivor(
    MemoryRelay relay,
    AppState phone,
    AppState bossState,
    FamilyDevice bossA,
    Future<void> Function() enter,
  ) async {
    final repo = phone.repository;
    await joinBy(phone, bossA);
    await bossState.repository.createRoom(
      bossState.homes.first.id,
      name: 'Attic of A',
    );
    await bossState.syncWithFamily();
    final orphan = Uint8List.fromList(List.filled(16, 7));
    await bossA.relay.putBlob(
      bossA.space,
      orphan,
      Uint8List.fromList([...'HCF1'.codeUnits, 0, 0, 0, 0]),
    );
    relay.ageBlob(bossA.space, orphan, const Duration(days: 8));
    final round = FamilySync(
      repo,
      SealedRelayTransport(
        (await phone.familyDevice())!,
        sending: repo.familySending,
      ),
      snapshotEvery: 1,
    );
    final held = Completer<void>();
    relay
      ..calls.clear()
      ..holdPage = held;
    final running = round.syncNow();
    for (var i = 0; i < 10000 && !relay.calls.contains('batches'); i++) {
      await Future<void>.delayed(Duration.zero);
    }
    expect(relay.calls, contains('batches'), reason: 'held in its pull');
    // Only that round waits, with the page it read: the relay answers the
    // others.
    relay.holdPage = null;
    await phone.leaveFamily();
    await enter();
    held.complete();
    return (result: await running, orphan: orphan);
  }

  Future<List<String>> roomNames(Repository repo) async => [
    for (final h in await repo.homes())
      for (final r in await repo.rooms(h.id)) r.name,
  ];

  test(
    'a round of the family left, going on after the phone joined another '
    'family, stops: no page of A applied, no snapshot nor deletion in A',
    () async {
      final relay = MemoryRelay(crypto);
      final (bossState, bossA, _) = await admin(relay);
      final (bossOfB, bossB, _) = await admin(relay, seed: 9);
      await bossOfB.repository.createHome(name: 'Secret of B');
      await bossOfB.syncWithFamily();
      final phone = await freshPhone(relay);
      final (:result, :orphan) = await survivor(
        relay,
        phone,
        bossState,
        bossA,
        () => joinBy(phone, bossB),
      );
      expect(result.aborted, isTrue);
      expect(result.snapshotSent, isFalse);
      expect(result.orphansDeleted, 0);
      expect(await relay.snapshot(bossA.space), isNull);
      expect(relay.allBlobs(bossA.space).keys, contains(b64(orphan)));
      expect(await roomNames(phone.repository), isNot(contains('Attic of A')));
      expect(
        (await phone.repository.homes()).map((h) => h.name),
        contains('Secret of B'),
        reason: 'the phone is in B',
      );
    },
  );

  test('a round of the family left, going on after the phone recovered '
      'another family, stops: no page of A applied, no snapshot nor deletion '
      'in A', () async {
    final relay = MemoryRelay(crypto);
    final (bossState, bossA, _) = await admin(relay);
    final (bossOfB, _, codeB) = await admin(relay, seed: 9);
    await bossOfB.repository.createHome(name: 'Secret of B');
    await bossOfB.syncWithFamily();
    final phone = await freshPhone(relay);
    final (:result, :orphan) = await survivor(
      relay,
      phone,
      bossState,
      bossA,
      () async {
        final context = await phone.familyContext(relayAddress);
        final device = await FamilyDevice.recover(
          crypto,
          context.relay,
          codeB,
          id: context.deviceId,
          keys: context.keys,
          now: context.now,
          relayOf: context.relayOf,
        );
        await phone.enterFamily(relayAddress, device);
        await phone.syncWithFamily();
      },
    );
    expect(result.aborted, isTrue);
    expect(result.snapshotSent, isFalse);
    expect(result.orphansDeleted, 0);
    expect(await relay.snapshot(bossA.space), isNull);
    expect(relay.allBlobs(bossA.space).keys, contains(b64(orphan)));
    expect(await roomNames(phone.repository), isNot(contains('Attic of A')));
    expect(
      (await phone.repository.homes()).map((h) => h.name),
      contains('Secret of B'),
      reason: 'the phone is in B',
    );
  });

  test('a round of the family left, going on after the phone came back in '
      'the same family, stops and does not write its old cursor', () async {
    final relay = MemoryRelay(crypto);
    final (bossState, bossA, _) = await admin(relay);
    final phone = await freshPhone(relay);
    int? cursor;
    final (:result, orphan: _) = await survivor(
      relay,
      phone,
      bossState,
      bossA,
      () async {
        await joinBy(phone, bossA);
        // The family goes on: the new entry reads past the page the old
        // round holds.
        await bossState.repository.createRoom(
          bossState.homes.first.id,
          name: 'Loft of A',
        );
        await bossState.syncWithFamily();
        await phone.syncWithFamily();
        cursor = await phone.repository.syncCursor();
      },
    );
    expect(result.aborted, isTrue);
    expect(await phone.repository.syncCursor(), cursor);
    expect(await roomNames(phone.repository), contains('Loft of A'));
  });

  test('a cursor and a pause left behind do not carry into the next family: '
      'its first operations are read', () async {
    final relay = MemoryRelay(crypto);
    final (_, bossA, _) = await admin(relay);
    final (boss, bossB, _) = await admin(relay, seed: 9);
    final phone = await freshPhone(relay);
    final repo = phone.repository;
    await joinBy(phone, bossA);
    await phone.leaveFamily();
    await boss.repository.createRoom(boss.homes.first.id, name: 'Larder');
    await boss.syncWithFamily();
    // What a round still running when the leave ended could have written.
    await repo.setSyncCursor(100000);
    await repo.setSyncPausedUntil(DateTime.now().add(const Duration(days: 1)));
    await joinBy(phone, bossB);
    expect(await repo.syncPausedUntil(), isNull);
    final rooms = [
      for (final h in phone.homes)
        for (final r in await repo.rooms(h.id)) r.name,
    ];
    expect(rooms, contains('Larder'));
    expect((await repo.syncCursor())!, lessThan(100000));
  });

  test('back in the same family, the next snapshot holds the whole local '
      'state of the home, what changed during the leave included, though '
      'none of it was sent as an operation', () async {
    final relay = MemoryRelay(crypto);
    final (_, boss, _) = await admin(relay);
    final phone = await freshPhone(relay);
    await joinBy(phone, boss);
    final flat = phone.homes.firstWhere((h) => h.name == 'Flat').id;
    await phone.leaveFamily();
    await phone.repository.createRoom(flat, name: 'Attic');
    bool hasAttic(SyncSnapshot s) =>
        s.rows.any((r) => r.home == flat && r.fields['name']?.first == 'Attic');
    // Still out: the home is left out of a snapshot of a family.
    expect(hasAttic(await phone.repository.snapshot(forFamily: true)), isFalse);
    await joinBy(phone, boss);
    await phone.syncWithFamily();
    expect(await phone.repository.leftHomes(), isNot(contains(flat)));
    expect(hasAttic(await phone.repository.snapshot(forFamily: true)), isTrue);
    // And it never went out as an operation.
    expect(await phone.repository.outgoing(), isEmpty);
    for (final entry in relay.calls) {
      expect(entry, isNot('putSnapshot:refused'));
    }
  });

  group('a phone stopped while it leaves', () {
    Future<void> stoppedAt(
      Future<void> Function(Repository repository) steps,
    ) async {
      final relay = MemoryRelay(crypto);
      final (_, boss, _) = await admin(relay);
      final phone = await freshPhone(relay);
      await joinBy(phone, boss);
      final old = phone.repository.deviceB64;
      // The app stops after these steps of the leave.
      await phone.repository.markLeavingFamily();
      await steps(phone.repository);
      final again = AppState(
        phone.repository,
        store: phone.store,
        installMark: phone.installMark,
        relayClients: MemoryRelayClients(relay),
        syncDelay: const Duration(days: 1),
      );
      addTearDown(again.dispose);
      // Until the opening ends the leave, the family is not read.
      expect(await again.familyLink(), isNull);
      await again.open();
      expect(again.syncMode, SyncMode.alone);
      expect(await phone.repository.isLeavingFamily(), isFalse);
      expect(await phone.repository.familySpace(), isNull);
      expect(phone.repository.deviceB64, isNot(old));
      // And it can go back to its family.
      await joinBy(again, boss);
      expect(again.syncMode, SyncMode.relay);
      expect(again.familySync.failed, isFalse);
      expect(again.familySync.removed, isFalse);
    }

    test('right after it started', () => stoppedAt((_) async {}));

    test('alone already, under the id the family knows', () {
      return stoppedAt((repository) => repository.forgetFamily());
    });
  });

  test('"Who are you?" is asked again in another family, not back in the '
      'same one', () async {
    final relay = MemoryRelay(crypto);
    final (_, bossA, _) = await admin(relay);
    final (_, bossB, _) = await admin(relay, seed: 9);
    final phone = await freshPhone(relay);
    await joinBy(phone, bossA);
    final me = await phone.repository.addMember('Sam');
    await phone.repository.setOwnMember(me);
    expect(await phone.needsOwnMember(), isFalse);
    // The family holds the member: it gives it back when the phone returns.
    await phone.syncWithFamily();
    await phone.leaveFamily();
    // Alone, the member chosen stays the one of this phone.
    expect(await phone.repository.ownMember(), me);
    await joinBy(phone, bossA);
    expect(await phone.repository.ownMember(), me);
    await phone.leaveFamily();
    await joinBy(phone, bossB);
    expect(await phone.repository.ownMember(), isNull);
    expect(await phone.needsOwnMember(), isTrue);
  });

  group('the sync in the background', () {
    /// The app of the same phone as [phone], as the background task opens
    /// it: the same database and secure store, another state.
    AppState task(AppState phone, MemoryRelay relay) {
      final state = AppState(
        phone.repository,
        store: phone.store,
        installMark: phone.installMark,
        relayClients: MemoryRelayClients(relay),
        syncDelay: const Duration(days: 1),
      );
      addTearDown(state.dispose);
      return state;
    }

    test('a change of another phone arrives with no screen, and the task '
        'does nothing outside a family', () async {
      final relay = MemoryRelay(crypto);
      final (boss, bossDevice, _) = await admin(relay);
      final phone = await freshPhone(relay);
      final seen = relay.calls.length;
      expect(await task(phone, relay).syncInBackground(), isTrue);
      expect(relay.calls.length, seen, reason: 'alone: nothing asked');
      await joinBy(phone, bossDevice);
      final cottage = boss.homes.first.id;
      await boss.repository.createRoom(cottage, name: 'Larder');
      await boss.syncWithFamily();
      expect(await task(phone, relay).syncInBackground(), isTrue);
      expect(
        (await phone.repository.rooms(cottage)).map((r) => r.name),
        contains('Larder'),
      );
    });

    test('the task does not run while the app syncs, and the app takes '
        'the lease back after it', () async {
      final relay = MemoryRelay(crypto);
      final (_, bossDevice, _) = await admin(relay);
      final phone = await freshPhone(relay);
      await joinBy(phone, bossDevice);
      final repository = phone.repository;
      expect(
        await repository.takeSyncLease('app', const Duration(minutes: 2)),
        isTrue,
      );
      final seen = relay.calls.length;
      expect(await task(phone, relay).syncInBackground(), isTrue);
      expect(relay.calls.length, seen, reason: 'nothing asked of the relay');
      await repository.releaseSyncLease('app');
      // The task holds it: the app does not take it until it is over.
      expect(
        await repository.takeSyncLease('background', const Duration(hours: 1)),
        isTrue,
      );
      expect(
        await repository.takeSyncLease('app', const Duration(minutes: 2)),
        isFalse,
      );
      await repository.releaseSyncLease('background');
      expect(
        await repository.takeSyncLease('app', const Duration(minutes: 2)),
        isTrue,
      );
    });

    test('a round of the task in flight when the phone leaves: the leave '
        'waits for it, and nothing of it is left after the keys are '
        'forgotten', () async {
      final relay = MemoryRelay(crypto);
      final (boss, bossDevice, _) = await admin(relay);
      final phone = await freshPhone(relay);
      await joinBy(phone, bossDevice);
      final flat = phone.homes.firstWhere((h) => h.name == 'Flat').id;
      final cottage = boss.homes.first.id;
      await boss.repository.createRoom(cottage, name: 'Larder');
      await boss.syncWithFamily();
      final gate = Completer<void>();
      relay.hold = gate;
      final seen = relay.calls.length;
      final inFlight = task(phone, relay).syncInBackground();
      for (var i = 0; i < 100 && relay.calls.length == seen; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(relay.calls.length, greaterThan(seen), reason: 'round in flight');
      var left = false;
      final leaving = phone.leaveFamily().then((_) => left = true);
      await Future<void>.delayed(const Duration(milliseconds: 600));
      expect(left, isFalse, reason: 'the leave waits for the round');
      expect(await phone.repository.isLeavingFamily(), isFalse);
      expect(phone.syncMode, SyncMode.relay);
      relay.hold = null;
      gate.complete();
      expect(await inFlight, isTrue);
      await leaving;
      expect(phone.syncMode, SyncMode.alone);
      expect(await phone.repository.syncCursor(), isNull);
      expect(await phone.repository.familySending.read(), isNull);
      expect(await phone.repository.outgoing(), isEmpty);
      expect(await phone.repository.leftHomes(), contains(flat));
      // The lease is given back: the app can sync again once back.
      expect(
        await phone.repository.takeSyncLease(
          foregroundHolder,
          const Duration(minutes: 1),
        ),
        isTrue,
      );
    });

    test('a task that starts while the phone leaves does nothing', () async {
      final relay = MemoryRelay(crypto);
      final (_, bossDevice, _) = await admin(relay);
      final phone = await freshPhone(relay);
      await joinBy(phone, bossDevice);
      expect(
        await phone.repository.takeSyncLease(
          leaveHolder,
          const Duration(minutes: 2),
        ),
        isTrue,
      );
      final seen = relay.calls.length;
      expect(await task(phone, relay).syncInBackground(), isTrue);
      expect(relay.calls.length, seen, reason: 'nothing asked of the relay');
    });

    test('a pause the relay asked the app for stops the task, and the '
        'other way round', () async {
      final relay = MemoryRelay(crypto);
      final (_, bossDevice, _) = await admin(relay);
      final phone = await freshPhone(relay);
      await joinBy(phone, bossDevice);
      relay.busyNext = 60;
      await phone.syncWithFamily();
      expect(phone.familySync.pausedFor, const Duration(seconds: 60));
      final seen = relay.calls.length;
      expect(await task(phone, relay).syncInBackground(), isTrue);
      expect(relay.calls.length, seen, reason: 'the task keeps to the pause');
      // The pause is in the database, so a state of another isolate has it.
      expect(await phone.repository.syncPausedUntil(), isNotNull);
      // Leaving the family ends it.
      await phone.leaveFamily();
      expect(await phone.repository.syncPausedUntil(), isNull);
    });

    test('a lease that is over is taken by the other', () async {
      final repository = await openRepository(seed: 3);
      addTearDown(repository.db.close);
      expect(
        await repository.takeSyncLease('background', Duration.zero),
        isTrue,
      );
      expect(
        await repository.takeSyncLease('app', const Duration(minutes: 1)),
        isTrue,
      );
    });

    test('a round longer than the budget is cut at the budget', () async {
      final relay = MemoryRelay(crypto);
      final (_, bossDevice, _) = await admin(relay);
      final phone = await freshPhone(relay);
      await joinBy(phone, bossDevice);
      final gate = Completer<void>();
      relay.hold = gate;
      final done = await task(
        phone,
        relay,
      ).syncInBackground(budget: const Duration(milliseconds: 50));
      expect(done, isTrue);
      relay.hold = null;
      gate.complete();
    });

    test('the system is asked to wake the app in a family only', () async {
      final relay = MemoryRelay(crypto);
      final (_, bossDevice, _) = await admin(relay);
      final repository = await openRepository(seed: 11);
      addTearDown(repository.db.close);
      await repository.createHome(name: 'Flat');
      final scheduler = RecordingScheduler();
      final phone = AppState(
        repository,
        store: MemoryStore(),
        relayClients: MemoryRelayClients(relay),
        syncDelay: const Duration(days: 1),
        background: scheduler,
      );
      addTearDown(phone.dispose);
      await phone.open();
      await joinBy(phone, bossDevice);
      await phone.leaveFamily();
      expect(scheduler.calls, [false, true, false]);
    });
  });

  test('a round asked at the very moment the phone leaves does not take the '
      'old link', () async {
    final relay = MemoryRelay(crypto);
    final (state, _, _) = await admin(relay);
    await state.repository.createRoom(state.homes.first.id, name: 'Hall');
    final seen = relay.calls.length;
    final leaving = state.leaveFamily();
    final late = state.syncWithFamily();
    await leaving;
    expect(await late, isNull);
    expect(relay.calls.length, seen);
    expect(await state.repository.syncCursor(), isNull);
    expect(await state.repository.familySending.read(), isNull);
    expect(state.syncMode, SyncMode.alone);
  });

  test('each round says its own state: a full space, then a relay that '
      'does not answer, shows "unreachable"', () async {
    final relay = MemoryRelay(crypto);
    final (a, _, _) = await admin(relay);
    relay.full = true;
    final home = a.homes.first.id;
    final room = await a.repository.createRoom(home, name: 'Hall');
    await a.repository.addPhoto(
      home,
      processPhoto(jpegWithGps(width: 40, orientation: 1)),
      roomId: room,
    );
    await a.syncWithFamily();
    expect(a.familySync.quotaFull, isTrue);
    relay.down = const ServerHttpException(ServerHttpFailure.unreachable);
    await a.syncWithFamily();
    expect(a.familySync.unreachable, isTrue);
    expect(a.familySync.quotaFull, isFalse);
    expect(
      familySyncText(l10n, a.familySync),
      l10n.familySyncUnreachable,
      reason: 'the full space of the round before is not said any more',
    );
    // And the other way: the relay answers, the space is still full.
    relay.down = null;
    await a.syncWithFamily();
    expect(a.familySync.unreachable, isFalse);
    expect(a.familySync.quotaFull, isTrue);
    relay.full = false;
    await a.retryFiles();
    for (final flag in [
      a.familySync.unreachable,
      a.familySync.quotaFull,
      a.familySync.removed,
      a.familySync.failed,
    ]) {
      expect(flag, isFalse);
    }
    expect(a.familySync.pausedFor, isNull);
  });

  test('the text of a paused sync says when it resumes', () {
    final s = FamilySyncStatus()..pausedFor = const Duration(seconds: 30);
    final text = familySyncText(l10n, s);
    expect(text, l10n.familySyncPaused);
    expect(text, isNot(contains('by itself')));
    expect(text, contains(l10n.syncNow));
  });

  test('two calls at the same time make one link and one sync', () async {
    final relay = MemoryRelay(crypto);
    final repository = await openRepository(seed: 7);
    addTearDown(repository.db.close);
    await repository.createHome(name: 'Cottage');
    final store = MemoryStore();
    final mark = MemoryInstallMark();
    AppState open() => AppState(
      repository,
      store: store,
      installMark: mark,
      relayClients: MemoryRelayClients(relay),
      syncDelay: const Duration(days: 1),
    );
    final first = open();
    addTearDown(first.dispose);
    final (device, _) = await (await first.familyContext(relayAddress)).start();
    await first.enterFamily(relayAddress, device);
    await first.syncWithFamily();
    // The app starts again: nothing is kept in memory, the link is read.
    final second = open();
    addTearDown(second.dispose);
    await second.refresh();
    final links = await Future.wait([second.familyLink(), second.familyLink()]);
    expect(links.first, isNotNull);
    expect(identical(links.first, links.last), isTrue);
    final syncs = await Future.wait([links.first!.sync(), links.first!.sync()]);
    expect(identical(syncs.first, syncs.last), isTrue);
    final devices = await Future.wait([
      links.first!.device(),
      links.first!.device(),
    ]);
    expect(identical(devices.first, devices.last), isTrue);
  });

  testWidgets('a relay that does not answer is said as such while starting, '
      'joining and recovering', (tester) async {
    await onPhone(tester, height: 1400);
    final relay = MemoryRelay(crypto);
    final (_, aDevice, code) = await admin(relay);
    final invitation = await aDevice.invite(address);
    final state = await pumpApp(
      tester,
      store: MemoryStore(),
      relayClients: MemoryRelayClients(relay),
    );
    await openFamily(tester);
    await typeAddress(tester, address);
    expect(find.byKey(const Key('family-start')), findsOneWidget);
    relay.down = const ServerHttpException(ServerHttpFailure.unreachable);
    await tester.tap(find.byKey(const Key('family-start')));
    await tester.pumpAndSettle();
    expect(find.text(l10n.familyRelayUnreachable), findsOneWidget);
    await tester.tap(find.byKey(const Key('family-join')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('family-join-text')),
      invitation.toText(),
    );
    await tester.tap(find.byKey(const Key('family-join-claim')));
    await tester.pumpAndSettle();
    expect(find.text(l10n.familyRelayUnreachable), findsOneWidget);
    await back(tester);
    await tester.tap(find.byKey(const Key('family-recover')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('recover-code')),
      code.text(crypto),
    );
    await tester.tap(find.byKey(const Key('recover-continue')));
    await tester.pumpAndSettle();
    expect(find.text(l10n.familyRelayUnreachable), findsOneWidget);
    expect(state.syncMode, SyncMode.alone);
    expect(await state.repository.relayAddress(), isNull);
  });

  testWidgets('an address that does not answer is said as such, not as '
      '"not a relay"', (tester) async {
    await onPhone(tester);
    final relay = MemoryRelay(crypto);
    final clients = MemoryRelayClients(relay)
      ..unreachable.add('https://down.example.com');
    await pumpApp(tester, store: MemoryStore(), relayClients: clients);
    await openFamily(tester);
    await typeAddress(tester, 'https://down.example.com');
    expect(find.text(l10n.familyRelayUnreachable), findsOneWidget);
    expect(find.text(l10n.relayNotARelay), findsNothing);
  });

  group('an invitation that cannot be used', () {
    Future<void> claimOnScreen(
      WidgetTester tester,
      Invitation invitation,
    ) async {
      await openFamily(tester);
      await typeAddress(tester, address);
      await tester.tap(find.byKey(const Key('family-join')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('family-join-text')),
        invitation.toText(),
      );
      await tester.tap(find.byKey(const Key('family-join-claim')));
      await tester.pumpAndSettle();
    }

    testWidgets('expired: said, no code shown, nothing stored', (tester) async {
      await onPhone(tester, height: 1400);
      final relay = MemoryRelay(crypto);
      final (_, aDevice, _) = await admin(relay);
      final invitation = await aDevice.invite(address);
      relay.expireInvites();
      final state = await pumpApp(
        tester,
        store: MemoryStore(),
        relayClients: MemoryRelayClients(relay),
      );
      await claimOnScreen(tester, invitation);
      expect(find.text(l10n.familyNotFound), findsOneWidget);
      expect(find.byKey(const Key('family-join-code')), findsNothing);
      expect(state.syncMode, SyncMode.alone);
      expect(await state.repository.relayAddress(), isNull);
    });

    testWidgets('already used by another phone: said, no code shown, '
        'nothing stored', (tester) async {
      await onPhone(tester, height: 1400);
      final relay = MemoryRelay(crypto);
      final (_, aDevice, _) = await admin(relay);
      final invitation = await aDevice.invite(address);
      // Another phone took it first.
      final other = await openRepository(seed: 9);
      addTearDown(other.db.close);
      final b = AppState(
        other,
        store: MemoryStore(),
        relayClients: MemoryRelayClients(relay),
        syncDelay: const Duration(days: 1),
      );
      addTearDown(b.dispose);
      final c = await b.familyContext(relayAddress);
      await JoiningPhone(
        c.crypto,
        c.relay,
        invitation,
        id: c.deviceId,
        keys: c.keys,
        name: 'Other',
      ).claim();
      final state = await pumpApp(
        tester,
        store: MemoryStore(),
        relayClients: MemoryRelayClients(relay),
      );
      await claimOnScreen(tester, invitation);
      expect(find.text(l10n.familyNotFound), findsOneWidget);
      expect(find.byKey(const Key('family-join-code')), findsNothing);
      expect(state.syncMode, SyncMode.alone);
      expect(await state.repository.relayAddress(), isNull);
    });
  });

  group('blob keys', () {
    test('survive a restart of the app, in the secure store', () async {
      final store = MemoryStore();
      final mark = MemoryInstallMark();
      final key = Uint8List.fromList(List.filled(32, 7));
      await StoredBlobKeys(SyncKeyStore(crypto, store, mark))
          .keep('f1', (key: key, size: 1234));
      expect(store.values.keys, contains(SyncKeyStore.blobKeysKey));
      // No key in clear next to the database: only in the secure store.
      final again = StoredBlobKeys(SyncKeyStore(crypto, store, mark));
      final secret = await again.of('f1');
      expect(secret!.key, key);
      expect(secret.size, 1234);
      expect(await again.of('f2'), isNull);
    });

    test('are gone with a new install, as the other keys', () async {
      final store = MemoryStore();
      final key = Uint8List.fromList(List.filled(32, 7));
      await StoredBlobKeys(SyncKeyStore(crypto, store, MemoryInstallMark()))
          .keep('f1', (key: key, size: 1));
      final other = StoredBlobKeys(
        SyncKeyStore(crypto, store, MemoryInstallMark()),
      );
      expect(await other.of('f1'), isNull);
    });

    test('a photo sent before a restart opens after it', () async {
      final relay = MemoryRelay(crypto);
      final store = MemoryStore();
      final mark = MemoryInstallMark();
      final repository = await openRepository(seed: 8);
      addTearDown(repository.db.close);
      final home = await repository.createHome(name: 'Cottage');
      final room = await repository.createRoom(home, name: 'Hall');
      final first = AppState(
        repository,
        store: store,
        installMark: mark,
        relayClients: MemoryRelayClients(relay),
        syncDelay: const Duration(days: 1),
      );
      final context = await first.familyContext(relayAddress);
      final (device, _) = await context.start();
      await first.enterFamily(relayAddress, device);
      await repository.addPhoto(
        home,
        processPhoto(jpegWithGps(width: 40, orientation: 1)),
        roomId: room,
      );
      await first.syncWithFamily();
      expect(first.familySync.failed, isFalse);
      first.dispose();
      // The app restarts: a new state over the same database and store.
      final second = AppState(
        repository,
        store: store,
        installMark: mark,
        relayClients: MemoryRelayClients(relay),
        syncDelay: const Duration(days: 1),
      );
      addTearDown(second.dispose);
      final keys = StoredBlobKeys(SyncKeyStore(crypto, store, mark));
      final files = await repository.referencedFiles();
      expect(files, isNotEmpty);
      for (final file in files) {
        expect(await keys.of(file), isNotNull);
      }
      await second.syncWithFamily();
      expect(second.familySync.failed, isFalse);
      expect(second.familySync.lastSync, isNotNull);
    });
  });

  group('the recovery code step and what the relay sees (lot 8)', () {
    testWidgets('the step cannot be left: no way back, not on its button '
        'alone, not with a wrong group, only with the code written down', (
      tester,
    ) async {
      await onPhone(tester, height: 1400);
      final relay = MemoryRelay(crypto);
      final store = MemoryStore();
      await pumpApp(
        tester,
        store: store,
        relayClients: MemoryRelayClients(relay),
      );
      await openFamily(tester);
      await typeAddress(tester, address);
      await tester.tap(find.byKey(const Key('family-start')));
      await tester.pumpAndSettle();
      final screen = find.byType(RecoveryCodeScreen);
      expect(screen, findsOneWidget);
      // No back arrow, and the system's back does nothing.
      expect(find.byType(BackButton), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(screen, findsOneWidget);
      // The button alone does not end the step.
      await tester.ensureVisible(
        find.byKey(const Key('recovery-code-written')),
      );
      await tester.tap(find.byKey(const Key('recovery-code-written')));
      await tester.pumpAndSettle();
      expect(screen, findsOneWidget);
      expect(find.byKey(const Key('recovery-code-wrong')), findsOneWidget);
      // Two groups of another code do not end it either.
      await tester.enterText(
        find.byKey(const Key('recovery-check-1')),
        'AAAAAAA',
      );
      await tester.enterText(
        find.byKey(const Key('recovery-check-2')),
        'BBBBBBB',
      );
      await tester.tap(find.byKey(const Key('recovery-code-written')));
      await tester.pumpAndSettle();
      expect(screen, findsOneWidget);
      // The code is still on the phone: closing the app does not lose it.
      expect(store.values.keys, contains(SyncKeyStore.recoveryCodeKey));
      await writeCodeDown(tester);
      expect(screen, findsNothing);
      expect(store.values.keys, isNot(contains(SyncKeyStore.recoveryCodeKey)));
      await iAm(tester, 'Robin');
      await settle(tester);
    });

    testWidgets('the groups asked are two different ones, drawn each time', (
      tester,
    ) async {
      final seen = <String>{};
      for (var i = 0; i < 12; i++) {
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('en'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            home: RecoveryCodeScreen(
              key: ValueKey(i),
              text: 'AAAAAAA-BBBBBBB-CCCCCCC-DDDDDDD-EEEEEEE-FFFFFFF-GGGGGGG-HHHHHHH',
              onWritten: () {},
            ),
          ),
        );
        final help = tester
            .widget<Text>(find.byKey(const Key('recovery-code-check-help')))
            .data!;
        final numbers = RegExp(r'\d')
            .allMatches(help)
            .map((m) => int.parse(m.group(0)!))
            .toList();
        expect(numbers, hasLength(2));
        expect(numbers[0], lessThan(numbers[1]));
        expect(numbers, everyElement(inInclusiveRange(1, 8)));
        seen.add(numbers.join());
      }
      expect(seen.length, greaterThan(1));
    });

    testWidgets('Settings: a new recovery code, behind the check of the '
        'system when the app lock is on; the old code stops working', (
      tester,
    ) async {
      await onPhone(tester, height: 1600);
      final relay = MemoryRelay(crypto);
      final store = MemoryStore();
      final auth = FakeAuth();
      final lock = AppLock(store: store, auth: auth, privacy: FakePrivacy());
      final state = await pumpApp(
        tester,
        store: store,
        relayClients: MemoryRelayClients(relay),
        appLock: lock,
      );
      await openFamily(tester);
      await typeAddress(tester, address);
      await tester.tap(find.byKey(const Key('family-start')));
      await tester.pumpAndSettle();
      final first = shownCode(tester);
      await writeCodeDown(tester);
      await iAm(tester, 'Robin');
      await settle(tester);
      await lock.setEnabled(true, 'on');
      auth.asked.clear();

      Future<void> openNew() async {
        await tester.tap(destination('More'));
        await tester.pumpAndSettle();
        final row = find.byKey(const Key('family-recovery-row'));
        await tester.scrollUntilVisible(row, 100);
        await tester.ensureVisible(row);
        await tester.pumpAndSettle();
        await tester.tap(row);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('recovery-new-go')));
        await tester.pumpAndSettle();
      }

      // The system says no: no new code, the old one still stands.
      auth.accepts = false;
      await openNew();
      expect(find.byType(RecoveryCodeScreen), findsNothing);
      expect(auth.asked, [l10n.recoveryCodeReason]);
      expect(find.text(l10n.recoveryCodeNotConfirmed), findsOneWidget);
      var device = (await state.familyDevice())!;
      expect(
        sameBytes(
          device.state.recovery.id,
          RecoveryCode.parse(crypto, first).member(crypto).id,
        ),
        isTrue,
      );
      // The dialog may be cancelled too.
      await tester.pump(const Duration(seconds: 5));
      await tester.tap(find.byKey(const Key('family-recovery-row')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('recovery-new-cancel')));
      await tester.pumpAndSettle();
      expect(auth.asked, hasLength(1));

      // The system says yes: a new code, the same step as at the start.
      auth.accepts = true;
      await tester.pump(const Duration(seconds: 5));
      await tester.tap(find.byKey(const Key('family-recovery-row')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('recovery-new-go')));
      await tester.pumpAndSettle();
      expect(find.byType(RecoveryCodeScreen), findsOneWidget);
      final second = shownCode(tester);
      expect(second, isNot(first));
      expect(store.values.keys, contains(SyncKeyStore.recoveryCodeKey));
      device = (await state.familyDevice())!;
      expect(
        sameBytes(
          device.state.recovery.id,
          RecoveryCode.parse(crypto, second).member(crypto).id,
        ),
        isTrue,
        reason: 'the relay now holds the recovery key of the new code',
      );
      await writeCodeDown(tester);
      expect(find.byType(RecoveryCodeScreen), findsNothing);
      expect(store.values.keys, isNot(contains(SyncKeyStore.recoveryCodeKey)));
      await settle(tester);
    });

    testWidgets('what the relay sees: from the start of a family and from '
        'Settings', (tester) async {
      await onPhone(tester, height: 1400);
      final relay = MemoryRelay(crypto);
      await pumpApp(
        tester,
        store: MemoryStore(),
        relayClients: MemoryRelayClients(relay),
      );
      await openFamily(tester);
      // On the way in, before the address is even typed.
      await tester.tap(find.byKey(const Key('relay-sees-link')));
      await tester.pumpAndSettle();
      expect(find.byType(RelaySeesScreen), findsOneWidget);
      expect(find.text(l10n.relaySeesCannotContent), findsOneWidget);
      await back(tester);
      await typeAddress(tester, address);
      await tester.tap(find.byKey(const Key('family-start')));
      await tester.pumpAndSettle();
      await writeCodeDown(tester);
      await iAm(tester, 'Robin');
      await settle(tester);
      await tester.tap(destination('More'));
      await tester.pumpAndSettle();
      final row = find.byKey(const Key('family-relay-sees-row'));
      await tester.scrollUntilVisible(row, 100);
      await tester.ensureVisible(row);
      await tester.pumpAndSettle();
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(find.byType(RelaySeesScreen), findsOneWidget);
      expect(find.text(l10n.relaySeesTitle), findsWidgets);
    });
  });
}
