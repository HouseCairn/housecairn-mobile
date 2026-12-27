// SPDX-License-Identifier: AGPL-3.0-only

// Lot 2c: the first start, with the three ways to use the app
// (docs/adr/0010-three-ways-to-use-the-app.md), the way stored in
// `local_settings`, Settings, the texts, and the interface of the transport.

import 'dart:io';

import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoAlertDialog;
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housecairn_mobile/app.dart';
import 'package:housecairn_mobile/data/repository.dart';
import 'package:housecairn_mobile/domain/photos.dart';
import 'package:housecairn_mobile/domain/templates.dart';
import 'package:housecairn_mobile/l10n/app_localizations.dart';
import 'package:housecairn_mobile/sync/mode.dart';
import 'package:housecairn_mobile/ui/family_setup.dart';
import 'package:housecairn_mobile/ui/state.dart';
import 'package:housecairn_mobile/ui/server_screens.dart';
import 'package:housecairn_mobile/ui/family_setup.dart' show FamilySyncScreen;
import 'package:housecairn_mobile/ui/ways.dart';
import 'package:material_ui/material_ui.dart';

import 'support/app.dart';
import 'support/arb.dart';
import 'support/fake_transport.dart';
import 'support/fixture.dart';
import 'support/sync_fixture.dart';

const _words = {
  'en': (
    title: 'How do you want to use HouseCairn?',
    alone: 'On this phone only',
    family: 'Household sync',
    server: 'My HouseCairn server',
    later: 'Coming later',
    inUse: 'In use',
    go: 'Continue',
    more: 'More',
    firstHome: 'My home',
    nameTitle: "Your home's upkeep, remembered for you.",
  ),
  'fr': (
    title: 'Comment voulez-vous utiliser HouseCairn\u00a0?',
    alone: 'Sur ce téléphone seulement',
    family: 'Synchronisation du foyer',
    server: 'Mon serveur HouseCairn',
    later: 'Prévu plus tard',
    inUse: 'Utilisé',
    go: 'Continuer',
    more: 'Plus',
    firstHome: 'Mon logement',
    nameTitle: "L'entretien de votre maison, sans rien avoir à retenir.",
  ),
};

/// A repository that counts how many times the way is stored, that is how
/// many times the first start ran.
class _CountingRepository extends Repository {
  _CountingRepository(Repository base)
    : super(base.db, clock: base.clock, files: base.files);

  int stores = 0;

  @override
  Future<void> setSyncMode(SyncMode mode) {
    stores++;
    return super.setSyncMode(mode);
  }
}

/// The app started again on the data of [state]: a new [AppState] on the same
/// repository, as the app is on its next launch.
Future<AppState> restart(
  WidgetTester tester,
  AppState state,
  String locale,
) async {
  final next = AppState(state.repository);
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(HousecairnApp(state: next, locale: Locale(locale)));
  await tester.pumpAndSettle();
  return next;
}

Future<void> openMore(WidgetTester tester, String more) async {
  await tester.tap(destination(more));
  await tester.pumpAndSettle();
}

void main() {
  for (final MapEntry(key: locale, value: w) in _words.entries) {
    group('first start ($locale)', () {
      testWidgets('asks the name of the first home first, with the default '
          'name, and stores nothing', (tester) async {
        await onPhone(tester);
        final state = await pumpApp(tester, locale: locale, firstStart: true);
        expect(state.firstStart, isTrue);
        expect(find.text(w.nameTitle), findsOneWidget);
        expect(find.byKey(const Key('ways-title')), findsNothing);
        expect(find.byType(NavigationBar), findsNothing);
        expect(
          tester
              .widget<TextFormField>(find.byKey(const Key('first-home-name')))
              .controller!
              .text,
          w.firstHome,
        );
        expect(state.homes, isEmpty);
        expect(await state.repository.storedSyncMode(), isNull);
      });

      testWidgets('Continue makes the home with the name typed, and the three '
          'ways follow, Alone selected, all three available', (tester) async {
        // Tall, so that the three cards are built together.
        await onPhone(tester, height: 1600);
        final state = await pumpApp(tester, locale: locale, firstStart: true);
        await tester.enterText(
          find.byKey(const Key('first-home-name')),
          '  Cottage ',
        );
        await tester.tap(find.byKey(const Key('first-home-continue')));
        await tester.pumpAndSettle();
        expect(state.homes.single.name, 'Cottage');
        expect(state.firstStart, isFalse);
        expect(await state.repository.storedSyncMode(), SyncMode.alone);
        expect(find.text(w.title), findsOneWidget);
        for (final title in [w.alone, w.family, w.server]) {
          expect(find.text(title), findsOneWidget);
        }
        expect(find.byType(NavigationBar), findsNothing);
        final cards = tester.widgetList<WayCard>(find.byType(WayCard)).toList();
        expect(cards.map((c) => c.way), SyncMode.values);
        expect(cards.map((c) => c.selected), [true, false, false]);
        // My Housecairn server is available from lot 4b, Family sync from
        // lot 7: none says "Coming later" any more.
        expect(cards.map((c) => c.onTap != null), [true, true, true]);
        expect(find.text(w.later), findsNothing);
      });

      testWidgets('an empty name makes no home', (tester) async {
        await onPhone(tester);
        final state = await pumpApp(tester, locale: locale, firstStart: true);
        await tester.enterText(find.byKey(const Key('first-home-name')), '  ');
        await tester.tap(find.byKey(const Key('first-home-continue')));
        await tester.pumpAndSettle();
        expect(state.homes, isEmpty);
        expect(await state.repository.storedSyncMode(), isNull);
        expect(find.byKey(const Key('first-home-name')), findsOneWidget);
        expect(find.text(w.title), findsNothing);
      });

      testWidgets('the ⓘ of a way opens its help, a button of its own that '
          'does not choose the way', (tester) async {
        await onPhone(tester, height: 1600);
        await pumpWays(tester, locale: locale);
        final l10n = await AppLocalizations.delegate.load(Locale(locale));
        final info = find.byKey(const Key('way-server-info'));
        expect(tester.getSize(info), const Size(48, 48));
        // Read as a button of its own, named after the way.
        final handle = tester.ensureSemantics();
        expect(find.byTooltip(l10n.infoButton(w.server)), findsOneWidget);
        handle.dispose();
        await tester.tap(info);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('info-sheet')), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(const Key('info-sheet')),
            matching: find.text(w.server),
          ),
          findsOneWidget,
        );
        expect(find.text(l10n.wayServerInfo), findsOneWidget);
        await tester.tap(find.byKey(const Key('info-sheet-close')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('info-sheet')), findsNothing);
        final cards = tester.widgetList<WayCard>(find.byType(WayCard)).toList();
        expect(cards.map((c) => c.selected), [true, false, false]);
      });

      testWidgets('Family sync is chosen, and Continue opens the app and then '
          'Family sync over it; nothing of the family is stored before one is '
          'started, joined or recovered', (tester) async {
        // Tall, so that the three cards are built together.
        await onPhone(tester, height: 1600);
        final state = await pumpWays(tester, locale: locale);
        await tester.ensureVisible(find.byKey(const Key('way-relay')));
        await tester.tap(find.byKey(const Key('way-relay')));
        await tester.pumpAndSettle();
        final cards = tester.widgetList<WayCard>(find.byType(WayCard)).toList();
        expect(cards.map((c) => c.selected), [false, true, false]);
        await tester.tap(find.byKey(const Key('ways-continue')));
        await tester.pumpAndSettle();
        expect(find.byType(FamilySyncScreen), findsOneWidget);
        // The relay is the one of the build: no address is asked or shown.
        expect(find.byKey(const Key('relay-address')), findsNothing);
        expect(find.byType(TextField), findsNothing);
        // The first home is there, since the first step; the way is still
        // "alone" until a family is entered, and going back leaves the phone
        // as it is: alone, with its home, and no ways screen again.
        expect(state.homes, hasLength(1));
        expect(await state.repository.storedSyncMode(), SyncMode.alone);
        Navigator.of(tester.element(find.byType(FamilySyncScreen))).pop();
        await tester.pumpAndSettle();
        expect(find.byType(FamilySyncScreen), findsNothing);
        expect(find.byType(NavigationBar), findsOneWidget);
        expect(find.text(w.title), findsNothing);
        expect(state.waysToChoose, isFalse);
        expect(await state.repository.storedSyncMode(), SyncMode.alone);
        expect(state.firstStart, isFalse);
        // The way stays reachable from More, with its home.
        await openMore(tester, w.more);
        await tester.scrollUntilVisible(
          find.byKey(const Key('way-row-relay')),
          100,
        );
        await tester.tap(find.byKey(const Key('way-row-relay')));
        await tester.pumpAndSettle();
        expect(find.byType(FamilySyncScreen), findsOneWidget);
      });

      testWidgets('My Housecairn server is chosen, and Continue asks the '
          'address; nothing is stored before the confirmation, and Back '
          'returns to the ways', (tester) async {
        await onPhone(tester, height: 1600);
        final state = await pumpWays(tester, locale: locale);
        await tester.ensureVisible(find.byKey(const Key('way-server')));
        await tester.tap(find.byKey(const Key('way-server')));
        await tester.pumpAndSettle();
        final cards = tester.widgetList<WayCard>(find.byType(WayCard)).toList();
        expect(cards.map((c) => c.selected), [false, false, true]);
        await tester.tap(find.byKey(const Key('ways-continue')));
        await tester.pumpAndSettle();
        expect(find.byType(ServerAddressScreen), findsOneWidget);
        expect(await state.repository.storedSyncMode(), SyncMode.alone);
        expect(state.homes, hasLength(1), reason: 'the home is kept');
        Navigator.of(tester.element(find.byType(ServerAddressScreen))).pop();
        await tester.pumpAndSettle();
        // Back from the address leaves the choice as it was; Alone opens the
        // app, and the server stays reachable from More.
        expect(find.text(w.title), findsOneWidget);
        await tester.tap(find.byKey(const Key('way-alone')));
        await tester.tap(find.byKey(const Key('ways-continue')));
        await tester.pumpAndSettle();
        expect(find.byType(NavigationBar), findsOneWidget);
        await openMore(tester, w.more);
        await tester.scrollUntilVisible(
          find.byKey(const Key('way-row-server')),
          100,
        );
        await tester.tap(find.byKey(const Key('way-row-server')));
        await tester.pumpAndSettle();
        expect(find.byType(ServerAddressScreen), findsOneWidget);
        expect(state.syncMode, SyncMode.alone);
      });

      testWidgets('closed before the choice, the app opens alone with its '
          'home, the ways screen is not shown again, and More offers them', (
        tester,
      ) async {
        await onPhone(tester);
        final state = await pumpWays(tester, locale: locale);
        expect(find.text(w.title), findsOneWidget);
        final next = await restart(tester, state, locale);
        expect(next.waysToChoose, isFalse);
        expect(find.text(w.title), findsNothing);
        expect(find.byType(NavigationBar), findsOneWidget);
        expect(next.homes.single.name, w.firstHome);
        await openMore(tester, w.more);
        await tester.scrollUntilVisible(
          find.byKey(const Key('way-row-server')),
          100,
        );
        for (final way in ['alone', 'relay', 'server']) {
          expect(find.byKey(Key('way-row-$way')), findsOneWidget);
        }
      });

      testWidgets('choosing Alone stores the way and makes the first home', (
        tester,
      ) async {
        await onPhone(tester);
        final state = await pumpWays(tester, locale: locale);
        await tester.tap(find.byKey(const Key('ways-continue')));
        await tester.pumpAndSettle();
        expect(await state.repository.storedSyncMode(), SyncMode.alone);
        expect(state.homes.single.name, w.firstHome);
        expect(state.firstStart, isFalse);
        expect(state.waysToChoose, isFalse);
        expect(find.byType(NavigationBar), findsOneWidget);
        expect(find.text(w.title), findsNothing);
      });

      testWidgets('after a restart the app opens on the home, no screen', (
        tester,
      ) async {
        await onPhone(tester);
        final state = await pumpWays(tester, locale: locale);
        await tester.tap(find.byKey(const Key('ways-continue')));
        await tester.pumpAndSettle();
        final next = await restart(tester, state, locale);
        expect(next.firstStart, isFalse);
        expect(next.homes.single.name, w.firstHome);
        expect(next.homes, hasLength(1), reason: 'no second home');
        expect(find.byType(NavigationBar), findsOneWidget);
        expect(find.text(w.title), findsNothing);
      });

      testWidgets('an install of a build of lot 2 opens on its homes', (
        tester,
      ) async {
        await onPhone(tester);
        final state = await pumpApp(
          tester,
          locale: locale,
          firstStart: true,
          seed: (r) async {
            await r.createHome(name: 'Cottage');
          },
        );
        expect(await state.repository.storedSyncMode(), isNull);
        expect(state.firstStart, isFalse);
        expect(state.syncMode, SyncMode.alone);
        expect(find.text(w.title), findsNothing);
        expect(find.byType(NavigationBar), findsOneWidget);
        expect(state.homes.single.name, 'Cottage');
        // Settings shows it as Alone, in use.
        await openMore(tester, w.more);
        await tester.scrollUntilVisible(
          find.byKey(const Key('way-row-alone')),
          100,
        );
        final alone = find.byKey(const Key('way-row-alone'));
        expect(
          find.descendant(of: alone, matching: find.text(w.inUse)),
          findsOneWidget,
        );
      });

      for (final forged in [SyncMode.relay, SyncMode.server]) {
        testWidgets(
          'a forged sync_mode ${forged.name} with no home asks the first start',
          (tester) async {
            await onPhone(tester, height: 1600);
            final state = await pumpApp(
              tester,
              locale: locale,
              firstStart: true,
              seed: (r) => r.setSyncMode(forged),
            );
            expect(await state.repository.storedSyncMode(), isNull);
            expect(state.firstStart, isTrue);
            expect(state.syncMode, SyncMode.alone);
            expect(state.homes, isEmpty);
            expect(find.text(w.nameTitle), findsOneWidget);
            expect(find.byType(NavigationBar), findsNothing);
          },
        );

        testWidgets(
          'a forged sync_mode ${forged.name} with homes is read as Alone',
          (tester) async {
            await onPhone(tester);
            final state = await pumpApp(
              tester,
              locale: locale,
              firstStart: true,
              seed: (r) async {
                await r.createHome(name: 'Cottage');
                await r.setSyncMode(forged);
              },
            );
            expect(await state.repository.storedSyncMode(), isNull);
            expect(state.syncMode, SyncMode.alone);
            expect(state.firstStart, isFalse);
            expect(state.homes.single.name, 'Cottage');
            expect(find.text(w.title), findsNothing);
            expect(find.byType(NavigationBar), findsOneWidget);
            // Settings: only Alone is in use.
            await openMore(tester, w.more);
            await tester.scrollUntilVisible(
              find.byKey(const Key('way-row-server')),
              100,
            );
            Finder pill(String way, String text) => find.descendant(
              of: find.byKey(Key('way-row-$way')),
              matching: find.text(text),
            );
            expect(pill('alone', w.inUse), findsOneWidget);
            expect(pill('relay', w.inUse), findsNothing);
            expect(pill('server', w.inUse), findsNothing);
            // Family sync is reached from Settings since lot 6e3.
            expect(pill('relay', w.later), findsNothing);
            expect(pill('server', w.later), findsNothing);
          },
        );
      }

      testWidgets('two quick taps on Continue make one home', (tester) async {
        await onPhone(tester);
        final base = await openRepository();
        addTearDown(base.db.close);
        final repository = _CountingRepository(base);
        await repository.open();
        final state = AppState(
          repository,
          photoProcessor: (bytes) async => processPhoto(bytes),
          loadTemplates: () async => parseTemplates(
            File('assets/task_templates.yaml').readAsStringSync(),
          ),
        );
        await tester.pumpWidget(
          HousecairnApp(state: state, locale: Locale(locale)),
        );
        await tester.pumpAndSettle();
        expect(state.firstStart, isTrue);
        // No frame between the taps: the second one lands on the button as
        // it was drawn, so only the handler can refuse it.
        await tester.tap(find.byKey(const Key('first-home-continue')));
        await tester.tap(find.byKey(const Key('first-home-continue')));
        await tester.pumpAndSettle();
        expect(repository.stores, 1, reason: 'the first start ran once');
        expect(state.homes, hasLength(1));
        expect(state.homes.single.name, w.firstHome);
        expect(await state.repository.homes(), hasLength(1));
        expect(await state.repository.storedSyncMode(), SyncMode.alone);
      });

      testWidgets('More shows the way in use, family sync opens the address of '
          'a relay, and a phone with homes opens the address of a server '
          '(lot 4c); back changes nothing', (tester) async {
        await onPhone(tester);
        final state = await pumpApp(tester, locale: locale);
        await openMore(tester, w.more);
        await tester.scrollUntilVisible(
          find.byKey(const Key('way-row-server')),
          100,
        );
        Finder pill(String way, String text) => find.descendant(
          of: find.byKey(Key('way-row-$way')),
          matching: find.text(text),
        );
        expect(pill('alone', w.inUse), findsOneWidget);
        expect(pill('relay', w.later), findsNothing);
        expect(pill('server', w.later), findsNothing);
        final before = await dumpOf(state.repository);
        // Family sync opens (lot 6e3); back changes nothing.
        await tester.ensureVisible(find.byKey(const Key('way-row-relay')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('way-row-relay')));
        await tester.pumpAndSettle();
        expect(find.byType(FamilySyncScreen), findsOneWidget);
        Navigator.of(tester.element(find.byType(FamilySyncScreen))).pop();
        await tester.pumpAndSettle();
        expect(find.byType(Dialog), findsNothing);
        // The server, with homes on the phone: its address, no message.
        await tester.ensureVisible(find.byKey(const Key('way-row-server')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('way-row-server')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('way-message')), findsNothing);
        expect(find.byType(ServerAddressScreen), findsOneWidget);
        Navigator.of(tester.element(find.byType(ServerAddressScreen))).pop();
        await tester.pumpAndSettle();
        expect(find.byType(Dialog), findsNothing);
        expect(state.syncMode, SyncMode.alone);
        expect(await state.repository.storedSyncMode(), SyncMode.alone);
        expect(await dumpOf(state.repository), before);
      });

      for (final scale in [1.0, 2.0]) {
        testWidgets('fits 360 px at text scale $scale, nothing overflows', (
          tester,
        ) async {
          await onPhone(tester, textScale: scale);
          await pumpApp(tester, locale: locale, firstStart: true);
          expect(tester.takeException(), isNull);
          await nameFirstHome(tester);
          expect(tester.takeException(), isNull);
          await tester.scrollUntilVisible(
            find.byKey(const Key('way-server')),
            100,
          );
          expect(tester.takeException(), isNull);
          // The button stays reachable and leads on.
          await tester.tap(find.byKey(const Key('ways-continue')));
          await tester.pumpAndSettle();
          expect(find.byType(NavigationBar), findsOneWidget);
        });
      }

      testWidgets('meets the guidelines of tap target, label and contrast', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        await onPhone(tester);
        await pumpApp(tester, locale: locale, firstStart: true);
        for (var step = 0; step < 2; step++) {
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(tester, meetsGuideline(textContrastGuideline));
          if (step == 0) await nameFirstHome(tester);
        }
        semantics.dispose();
      });
    });
  }

  group('the message of one way at a time follows the platform (ADR 0011)', () {
    for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
      testWidgets('the dialog of ${platform.name}', (tester) async {
        debugDefaultTargetPlatformOverride = platform;
        try {
          await onPhone(tester);
          final state = await pumpApp(tester);
          await openMore(tester, _words['en']!.more);
          await tester.scrollUntilVisible(
            find.byKey(const Key('way-row-server')),
            100,
          );
          await tester.pumpAndSettle();
          // In a family, the server waits until the phone leaves it.
          state.syncMode = SyncMode.relay;
          final element = tester.element(find.byType(WaysRows));
          final route = WaysRows.moveForTest(element, state, SyncMode.server);
          await tester.pumpAndSettle();
          final ios = platform == TargetPlatform.iOS;
          expect(find.byKey(const Key('way-message')), findsOneWidget);
          expect(
            find.byType(CupertinoAlertDialog),
            ios ? findsOneWidget : findsNothing,
          );
          expect(find.byType(AlertDialog), ios ? findsNothing : findsOneWidget);
          await tester.tap(find.byKey(const Key('way-message-ok')));
          await tester.pumpAndSettle();
          await route;
          expect(find.byKey(const Key('way-message')), findsNothing);
          expect(find.byType(ServerAddressScreen), findsNothing);
          state.syncMode = SyncMode.alone;
        } finally {
          debugDefaultTargetPlatformOverride = null;
        }
      });
    }
  });

  group('sync_mode in local_settings', () {
    test(
      'absent means alone, and only alone, relay and server exist',
      () async {
        final repository = await openRepository();
        addTearDown(repository.db.close);
        expect(await repository.storedSyncMode(), isNull);
        expect(await repository.syncMode(), SyncMode.alone);
        expect(SyncMode.values.map((m) => m.stored), [
          'alone',
          'relay',
          'server',
        ]);
        // A way that is not available reads as none, whatever is written.
        for (final mode in SyncMode.values) {
          await repository.setSyncMode(mode);
          expect(
            await repository.storedSyncMode(),
            // The third way needs its server's address (lot 4b), the second
            // its relay and space (lot 6e3).
            mode == SyncMode.alone ? mode : isNull,
          );
        }
        await repository.setServerAddress('https://housecairn.example.com');
        await repository.setSyncMode(SyncMode.server);
        expect(await repository.storedSyncMode(), SyncMode.server);
        await repository.setFamily(
          relayAddress: 'https://relay.example.com',
          space: 'AAAAAAAAAAAAAAAAAAAAAA',
        );
        await repository.setSyncMode(SyncMode.relay);
        expect(await repository.storedSyncMode(), SyncMode.relay);
        expect(SyncMode.values.where(wayAvailable), SyncMode.values);
        expect(SyncMode.values.where(wayAtFirstStart), SyncMode.values);
        expect(SyncMode.parse('mesh'), isNull, reason: 'unknown value');
      },
    );

    test('it is a row of local_settings, kept in the database file', () async {
      final dir = Directory.systemTemp.createTempSync('housecairn-mode-');
      addTearDown(() => dir.deleteSync(recursive: true));
      final file = File('${dir.path}/app.db');
      final first = await openRepository(file: file);
      await first.setSyncMode(SyncMode.alone);
      final rows = await first.db
          .customSelect(
            "SELECT value FROM local_settings WHERE key = 'sync_mode'",
          )
          .get();
      expect(rows.single.data['value'], 'alone');
      await first.db.close();
      final second = await openRepository(file: file);
      addTearDown(second.db.close);
      expect(await second.storedSyncMode(), SyncMode.alone);
    });
  });

  group('texts of the three ways', () {
    final keys = [
      'waysTitle',
      'waysContinue',
      'waysGroup',
      'wayAloneTitle',
      'wayAloneText',
      'wayFamilyTitle',
      'wayFamilyText',
      'wayServerTitle',
      'wayServerText',
      'wayAloneInfo',
      'wayFamilyInfo',
      'wayServerInfo',
      'wayInUse',
    ];

    for (final locale in ['en', 'fr']) {
      final messages = arbMessages(locale);

      test('every key is in the ARB file ($locale)', () {
        for (final key in keys) {
          expect(messages[key], isNotNull, reason: key);
          expect(messages[key]!.trim(), isNotEmpty, reason: key);
        }
      });

      test('no text of the ways carries a price ($locale)', () {
        for (final key in keys) {
          expect(
            RegExp(r'[€$£¥]|\d').hasMatch(messages[key]!),
            isFalse,
            reason: key,
          );
        }
      });
    }

    // The line of each way is short (docs/writing.md); what it stores, who
    // can read it and what unlocks it are in the help sheet of its ⓘ.
    test(
      'the server help says what it keeps and reads, and no purchase (en)',
      () {
        final text = arbMessages('en')['wayServerInfo']!;
        expect(
          text,
          contains('Your server keeps your homes and can read them'),
        );
        expect(text, contains('you choose to send this phone\'s homes to it'));
        expect(text, contains("or keep the server's"));
        expect(text, isNot(contains('move to it')));
        expect(text, isNot(contains('purchase')));
        expect(
          arbMessages('en')['wayServerText']!,
          isNot(contains('purchase')),
        );
      },
    );

    test(
      'the server help says what it keeps and reads, and no purchase (fr)',
      () {
        final text = arbMessages('fr')['wayServerInfo']!;
        expect(text, contains('garde vos logements et peut les lire'));
        expect(text, contains("vous choisissez d'y envoyer les logements"));
        expect(text, contains('ou de garder ceux du serveur'));
        expect(text, isNot(contains('y passent')));
        expect(text, isNot(contains('achat')));
        expect(arbMessages('fr')['wayServerText']!, isNot(contains('Achat')));
      },
    );

    test('the family help says the relay cannot read (en, fr)', () {
      expect(arbMessages('en')['wayFamilyInfo'], contains('cannot read it'));
      expect(
        arbMessages('fr')['wayFamilyInfo'],
        contains('ne peut pas le lire'),
      );
    });

    test('the family line says end-to-end encrypted (en, fr)', () {
      expect(arbMessages('en')['wayFamilyText'], contains('End-to-end'));
      expect(arbMessages('fr')['wayFamilyText'], contains('de bout en bout'));
    });
  });

  group('SyncTransport', () {
    const members = [
      'capabilities',
      'push',
      'pull',
      'putFile',
      'getFile',
      'deleteFile',
      'homesGone',
    ];

    test('has the members of ADR 0010 and nothing else', () {
      final source = File('lib/sync/transport.dart').readAsStringSync();
      final body = RegExp(
        r'abstract interface class SyncTransport \{(.*?)\n\}',
        dotAll: true,
      ).firstMatch(source)!.group(1)!;
      final declared = RegExp(
        r'^  Future<[^\n]*?>\s+(\w+)\(',
        multiLine: true,
      ).allMatches(body).map((m) => m.group(1)).toList();
      expect(declared, members);
    });

    test(
      'a fake follows the interface: push, pull, files, homes gone',
      () async {
        final transport = FakeSyncTransport(gone: ['h1']);
        expect((await transport.capabilities()).version, 'fake');
        await transport.push([
          {'t': 'task', 'id': 'a'},
          {'t': 'task', 'id': 'b'},
        ]);
        final all = await transport.pull();
        expect(all.operations, hasLength(2));
        expect(all.position, 2);
        expect((await transport.pull(after: all.position)).operations, isEmpty);
        expect((await transport.pull(after: 1)).operations.single['id'], 'b');
        await transport.putFile(
          'h1',
          'f',
          Uint8List.fromList([1, 2]),
          sha256: 'x',
          type: 'image/jpeg',
        );
        expect(await transport.getFile('h1', 'f'), [1, 2]);
        await transport.deleteFile('h1', 'f');
        expect(transport.files, isEmpty);
        expect(await transport.homesGone(), ['h1']);
      },
    );

    test('only the server transport of lot 4b and the sealed transport of '
        'lot 5b implement it in lib/', () {
      final implementers = [
        for (final file
            in Directory('lib')
                .listSync(recursive: true)
                .whereType<File>()
                .where((f) => f.path.endsWith('.dart')))
          if (RegExp(r'\b(implements|extends|with)\s+[^{;]*\bSyncTransport\b')
              .hasMatch(file.readAsStringSync()))
            file.path,
      ];
      // The sealed transport of lot 5b talks to a `SpaceRelay`, which only
      // the tests implement until the relay's network client of lot 6.
      expect(implementers..sort(), [
        'lib/sync/family/sealed_transport.dart',
        'lib/sync/server_transport.dart',
      ]);
    });
  });

  group('no network code in lib/', () {
    final sources = {
      for (final file
          in Directory('lib')
              .listSync(recursive: true)
              .whereType<File>()
              .where((f) => f.path.endsWith('.dart')))
        file.path: file.readAsStringSync(),
    };
    final imports = <String, Set<String>>{
      for (final MapEntry(:key, :value) in sources.entries)
        key: {
          for (final m in RegExp(
            r'''^\s*(?:import|export)\s+['"]([^'"]+)['"]''',
            multiLine: true,
          ).allMatches(value))
            m.group(1)!,
        },
    };

    test('the imports of lib/ are listed', () {
      expect(imports, isNotEmpty);
    });

    test('no package that talks to a network is imported', () {
      final network = RegExp(
        r'^package:(http|dio|http2|web_socket|web_socket_channel|grpc|'
        r'cronet_http|cupertino_http|socket_io_client|stomp_dart_client|'
        r'chopper|retrofit|firebase_\w+|sentry\w*)(/|$)',
      );
      final found = [
        for (final MapEntry(:key, :value) in imports.entries)
          for (final import in value)
            if (network.hasMatch(import)) '$key: $import',
      ];
      expect(found, isEmpty);
    });

    test('dart:io stays where the files are, and only the server transport '
        'and the lookup of barcodes open a connection', () {
      final io = [
        for (final MapEntry(:key, :value) in imports.entries)
          if (value.contains('dart:io')) key,
      ]..sort();
      expect(io, [
        // The one network module of the phone alone (docs/adr/0015,
        // the maintainer's decision of 2026-11-15): the code scanned, to
        // Open Products Facts and Open Food Facts, at a scan the person
        // allowed (test/barcodes_test.dart).
        'lib/core/open_facts_http_io.dart',
        'lib/core/photo_source.dart',
        'lib/data/repository.dart',
        // The database and the directory of the files, opened by the app
        // and by the background sync (lot 6e4; it was in lib/main.dart).
        'lib/phone.dart',
        // The install mark of the keys of sync, a file of the app that goes
        // with it (lot 5a, lib/sync/crypto/keys.dart); no connection.
        'lib/sync/crypto/install_mark_io.dart',
        // The third way (lot 4b): requests to the address typed, nothing
        // else (test/server_transport_test.dart).
        'lib/sync/server_http_io.dart',
      ]);
      final sockets = RegExp(
        r'\b(Socket|RawSocket|SecureSocket|ServerSocket|HttpClient|'
        r'HttpServer|WebSocket|RawDatagramSocket)\b',
      );
      final found = [
        for (final MapEntry(:key, :value) in sources.entries)
          if (key != 'lib/sync/server_http_io.dart' &&
              key != 'lib/core/open_facts_http_io.dart' &&
              sockets.hasMatch(
                value
                    .split('\n')
                    .where((l) => !l.trimLeft().startsWith('//'))
                    .join('\n'),
              ))
            key,
      ];
      expect(found, isEmpty);
    });

    test('a release build may reach the network: INTERNET is declared in '
        'the main manifest (docs/adr/0015-barcode-lookup.md)', () {
      final manifest = File('android/app/src/main/AndroidManifest.xml')
          .readAsStringSync();
      expect(
        manifest,
        contains(
          '<uses-permission android:name="android.permission.INTERNET"/>',
        ),
      );
    });

    test('the pubspec adds no package for this lot', () {
      final pubspec = File('pubspec.yaml').readAsStringSync();
      final dependencies = RegExp(
        r'^dependencies:\n((?:  .*\n|\n)*)',
        multiLine: true,
      ).firstMatch(pubspec)!.group(1)!;
      final names = RegExp(
        r'^  (\w+):',
        multiLine: true,
      ).allMatches(dependencies).map((m) => m.group(1)).toList();
      expect(names, isNot(contains('http')));
      expect(names, isNot(contains('dio')));
    });
  });
}
