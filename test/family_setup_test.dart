// SPDX-License-Identifier: AGPL-3.0-only

// The way into the family from Settings (lot 6e3), over the in-memory
// relay: the address checked, a space started (recovery code, "Who are
// you?"), joined by invitation, recovered by the recovery code, an address
// that is not a relay, a full space; and the blob keys that survive a
// restart of the app.

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:housecairn_mobile/data/repository.dart';
import 'package:housecairn_mobile/domain/photos.dart';
import 'package:housecairn_mobile/sync/family/recovery.dart';
import 'package:housecairn_mobile/sync/crypto/keys.dart';
import 'package:housecairn_mobile/sync/family/blob_keys.dart';
import 'package:housecairn_mobile/sync/family/family_space.dart';
import 'package:housecairn_mobile/sync/mode.dart';
import 'package:housecairn_mobile/sync/server_address.dart';
import 'package:housecairn_mobile/ui/family_screens.dart';
import 'package:housecairn_mobile/ui/family_setup.dart';
import 'package:housecairn_mobile/ui/state.dart';
import 'package:housecairn_mobile/l10n/app_localizations_en.dart';
import 'package:material_ui/material_ui.dart';

import 'support/app.dart';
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
Future<(AppState, FamilyDevice, RecoveryCode)> admin(MemoryRelay relay) async {
  final repository = await openRepository(seed: 7);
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
    await tester.tap(find.byKey(const Key('recovery-code-written')));
    await tester.pumpAndSettle();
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
}
