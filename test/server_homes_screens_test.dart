// SPDX-License-Identifier: AGPL-3.0-only

import 'dart:async';
import 'dart:io';

import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoAlertDialog, CupertinoDialogAction;
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housecairn_mobile/app.dart';
import 'package:housecairn_mobile/data/repository.dart';
import 'package:housecairn_mobile/domain/photos.dart';
import 'package:housecairn_mobile/domain/templates.dart';
import 'package:housecairn_mobile/l10n/app_localizations.dart';
import 'package:housecairn_mobile/sync/mode.dart';
import 'package:housecairn_mobile/sync/server_address.dart';
import 'package:housecairn_mobile/sync/server_sign_in.dart';
import 'package:housecairn_mobile/ui/backup_screens.dart';
import 'package:housecairn_mobile/ui/server_screens.dart';
import 'package:housecairn_mobile/ui/state.dart';
import 'package:material_ui/material_ui.dart';

import 'support/app.dart';
import 'support/fixture.dart';
import 'support/homes_server.dart';
import 'support/pwhash_spy.dart';
import 'support/server_fake.dart' show MemoryStore;
import 'support/sync_fixture.dart';

/// The screens of the move alone → server with homes on the phone
/// (docs/plan.md, lot 4c; docs/adr/0010, "Moving from one way to
/// another"): Settings opens the address, the confirmation lists the homes
/// of both sides, "Keep this phone's homes" sends them, "Keep the server's
/// homes" offers an export then asks for a typed word, and a refusal of the
/// server says so and changes nothing.
void main() {
  const serverHome = '5b7e8a1c-2d3f-4a5b-9c6d-7e8f9a0b1c2d';

  late HomesServer server;
  late List<Uri> opened;

  /// Scrolls the list of the screen until [finder] is built and shown: the
  /// lists are lazy, and the largest text pushes the end out of view.
  Future<void> see(WidgetTester tester, Finder finder) async {
    if (finder.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        finder,
        100,
        // The list of the screen, not the scroll of a text field.
        scrollable: find
            .byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            )
            .last,
      );
    }
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
  }

  /// The app alone with two homes, in [locale], at the confirmation of the
  /// server after the address and the sign-in in the browser, as the person
  /// gets there: More, My Housecairn server, the address, Sign in.
  Future<AppState> toConfirm(
    WidgetTester tester, {
    String locale = 'en',
    double textScale = 1,
    bool serverHasHomes = true,
  }) async {
    await onPhone(tester, textScale: textScale);
    server = HomesServer();
    if (serverHasHomes) server.addHome(serverHome, 'Server house');
    opened = [];
    final callbacks = StreamController<Uri>.broadcast();
    addTearDown(callbacks.close);
    final repository = await openRepository();
    addTearDown(repository.db.close);
    await repository.setSyncMode(SyncMode.alone);
    await repository.createHome(name: 'Main home');
    final second = await repository.createHome(name: 'Second home');
    await repository.createRoom(second, name: 'Kitchen');
    final state = AppState(
      repository,
      photoProcessor: (bytes) async => processPhoto(bytes),
      loadTemplates: () async =>
          parseTemplates(File('assets/task_templates.yaml').readAsStringSync()),
      loadGuide: () async => readGuideFiles(),
      store: MemoryStore(),
      crypto: PwhashSpy.new,
      appVersion: () async => '0.7.0',
      serverHttp: (address) => server..address = address,
      signInCallbacks: callbacks.stream,
      syncDelay: const Duration(days: 1),
      openUrl: (url) async {
        opened.add(url);
        final q = url.queryParameters;
        scheduleMicrotask(
          () => callbacks.add(
            Uri.parse('$oauthRedirectUri?code=the-code&state=${q['state']}'),
          ),
        );
        return true;
      },
    );
    await tester.pumpWidget(
      HousecairnApp(state: state, locale: Locale(locale)),
    );
    await tester.pumpAndSettle();
    final l10n = lookupAppLocalizations(Locale(locale));
    await tester.tap(destination(l10n.navMore));
    await tester.pumpAndSettle();
    await scrollMoreTo(tester, find.byKey(const Key('way-row-server')));
    await tester.tap(find.byKey(const Key('way-row-server')));
    await tester.pumpAndSettle();
    expect(find.byType(ServerAddressScreen), findsOneWidget);
    // At a large text size the title and the help push the field below what
    // the list has built.
    await see(tester, find.byKey(const Key('server-address')));
    await tester.enterText(
      find.byKey(const Key('server-address')),
      'https://housecairn.example.com',
    );
    await see(tester, find.byKey(const Key('server-sign-in')));
    await tester.tap(find.byKey(const Key('server-sign-in')));
    await tester.pumpAndSettle();
    expect(find.byType(ServerConfirmScreen), findsOneWidget);
    return state;
  }

  Future<void> tap(WidgetTester tester, String key) async {
    await see(tester, find.byKey(Key(key)));
    await tester.tap(find.byKey(Key(key)));
    await tester.pumpAndSettle();
  }

  bool enabled(WidgetTester tester, String key) {
    final button = find.descendant(
      of: find.byKey(Key(key)),
      matching: find.byWidgetPredicate(
        (w) => w is ButtonStyleButton || w is CupertinoDialogAction,
      ),
    );
    final widget = tester.widget(
      button.evaluate().isEmpty ? find.byKey(Key(key)) : button.first,
    );
    return switch (widget) {
      ButtonStyleButton(:final onPressed) => onPressed != null,
      CupertinoDialogAction(:final onPressed) => onPressed != null,
      _ => throw StateError('$widget'),
    };
  }

  testWidgets('the sign-in asks for the right to create homes, and the '
      'confirmation lists both sides with the two choices', (tester) async {
    final state = await toConfirm(tester);
    final l10n = lookupAppLocalizations(const Locale('en'));
    expect(opened.single.queryParameters['scope'], 'sync homes.create');
    expect(find.byKey(const Key('server-home-$serverHome')), findsOneWidget);
    for (final home in state.homes) {
      final row = find.byKey(Key('server-phone-home-${home.id}'));
      await see(tester, row);
      expect(row, findsOneWidget);
    }
    await see(tester, find.text(l10n.serverBothSides));
    expect(find.text(l10n.serverBothSides), findsOneWidget);
    expect(find.byKey(const Key('server-keep-phone')), findsOneWidget);
    expect(find.byKey(const Key('server-keep-server')), findsOneWidget);
    expect(find.byKey(const Key('server-connect')), findsNothing);
    expect(find.text(l10n.serverNoHomes), findsNothing);
  });

  testWidgets('keep this phone\'s homes: they are made on the server, the '
      'server\'s come, none goes; back to the app on the server', (
    tester,
  ) async {
    final state = await toConfirm(tester);
    final mine = {for (final h in state.homes) h.id};
    await tap(tester, 'server-keep-phone');
    expect(find.byType(ServerConfirmScreen), findsNothing);
    expect(server.created.keys.toSet(), mine);
    expect(state.syncMode, SyncMode.server);
    expect(state.homes.map((h) => h.name).toSet(), {
      'Main home',
      'Second home',
      'Server house',
    });
    expect(server.rejected, isEmpty);
    expect(await state.repository.outgoing(), isEmpty);
  });

  testWidgets('an access with no home of the server: one button sends this '
      'phone\'s homes', (tester) async {
    final state = await toConfirm(tester, serverHasHomes: false);
    expect(find.byKey(const Key('server-keep-server')), findsNothing);
    expect(find.byKey(const Key('server-both-sides')), findsNothing);
    await tap(tester, 'server-send-homes');
    expect(server.created, hasLength(2));
    expect(state.syncMode, SyncMode.server);
    expect(state.homes, hasLength(2));
  });

  testWidgets('a refusal of the server is said on the screen, and the phone '
      'is as it was', (tester) async {
    final state = await toConfirm(tester);
    final l10n = lookupAppLocalizations(const Locale('en'));
    final before = await dumpOf(state.repository);
    server.refuseCreate = (403, 'cannot_create_homes');
    await tap(tester, 'server-keep-phone');
    expect(find.byType(ServerConfirmScreen), findsOneWidget);
    await see(tester, find.text(l10n.serverCannotCreateHomes));
    expect(find.text(l10n.serverCannotCreateHomes), findsOneWidget);
    expect(state.syncMode, SyncMode.alone);
    expect(await state.repository.storedSyncMode(), SyncMode.alone);
    expect(await dumpOf(state.repository), before);
    server.refuseCreate = (409, 'id_taken');
    await tap(tester, 'server-keep-phone');
    await see(tester, find.text(l10n.serverHomesRefused));
    expect(find.text(l10n.serverHomesRefused), findsOneWidget);
    expect(await dumpOf(state.repository), before);
  });

  for (final locale in ['en', 'fr']) {
    testWidgets('keep the server\'s homes ($locale): an export offered, '
        'Cancel and a wrong word change nothing, the word typed removes this '
        'phone\'s homes', (tester) async {
      final state = await toConfirm(tester, locale: locale);
      final l10n = lookupAppLocalizations(Locale(locale));
      final before = await dumpOf(state.repository);

      await tap(tester, 'server-keep-server');
      expect(find.byKey(const Key('server-offer-export')), findsOneWidget);
      expect(find.text(l10n.serverExportFirst), findsOneWidget);
      await tap(tester, 'server-export-cancel');
      expect(find.byKey(const Key('server-offer-export')), findsNothing);
      expect(await dumpOf(state.repository), before);

      await tap(tester, 'server-keep-server');
      await tap(tester, 'server-export-skip');
      expect(find.byKey(const Key('server-remove-confirm')), findsOneWidget);
      expect(enabled(tester, 'server-remove-go'), isFalse);
      await tester.enterText(
        find.byKey(const Key('server-remove-word')),
        locale == 'en' ? 'delete' : 'retirer',
      );
      await tester.pumpAndSettle();
      expect(enabled(tester, 'server-remove-go'), isFalse);
      await tap(tester, 'server-remove-cancel');
      expect(await dumpOf(state.repository), before);
      expect(state.syncMode, SyncMode.alone);

      await tap(tester, 'server-keep-server');
      await tap(tester, 'server-export-skip');
      await tester.enterText(
        find.byKey(const Key('server-remove-word')),
        ' ${l10n.serverRemoveWord.toUpperCase()} ',
      );
      await tester.pumpAndSettle();
      expect(enabled(tester, 'server-remove-go'), isTrue);
      await tap(tester, 'server-remove-go');

      expect(find.byType(ServerConfirmScreen), findsNothing);
      expect(state.syncMode, SyncMode.server);
      expect(state.homes.map((h) => h.name), ['Server house']);
      expect(server.creations, isEmpty);
      expect(server.pushed, isEmpty);
    });
  }

  testWidgets('Export opens the export of the phone, then the typed word', (
    tester,
  ) async {
    await toConfirm(tester);
    await tap(tester, 'server-keep-server');
    await tap(tester, 'server-export');
    expect(find.byType(ExportScreen), findsOneWidget);
    Navigator.of(tester.element(find.byType(ExportScreen))).pop();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('server-remove-confirm')), findsOneWidget);
  });

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets('the dialogs follow the platform (${platform.name})', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = platform;
      try {
        await toConfirm(tester);
        await tap(tester, 'server-keep-server');
        final ios = platform == TargetPlatform.iOS;
        expect(
          find.byType(CupertinoAlertDialog),
          ios ? findsOneWidget : findsNothing,
        );
        expect(find.byType(AlertDialog), ios ? findsNothing : findsOneWidget);
        await tap(tester, 'server-export-skip');
        expect(
          find.byType(CupertinoAlertDialog),
          ios ? findsOneWidget : findsNothing,
        );
        await tap(tester, 'server-remove-cancel');
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  }

  for (final scale in [1.0, 2.0]) {
    testWidgets('fits 360 px at text scale $scale, nothing overflows, every '
        'button reachable', (tester) async {
      await toConfirm(tester, textScale: scale, locale: 'fr');
      expect(tester.takeException(), isNull);
      for (final key in [
        'server-keep-phone',
        'server-keep-server',
        'server-cancel',
      ]) {
        await see(tester, find.byKey(Key(key)));
        expect(tester.takeException(), isNull);
      }
      await tap(tester, 'server-keep-server');
      await tap(tester, 'server-export-skip');
      expect(tester.takeException(), isNull);
      await see(tester, find.byKey(const Key('server-remove-word')));
      expect(tester.takeException(), isNull);
    });
  }

  for (final locale in ['en', 'fr']) {
    testWidgets('a home made on the phone that the server did not create is '
        'on the line of the sync, with why ($locale)', (tester) async {
      await onPhone(tester, height: 1200);
      final address = ServerAddress.parse('https://hc.example.com').$1!;
      server = HomesServer()
        ..address = address
        ..addHome(serverHome, 'Server house')
        ..refuseCreate = (403, 'cannot_create_homes');
      final store = MemoryStore();
      await ServerCredential(
        access: 'hca_one',
        refresh: 'hcr_one',
        token: address.resolve('/o/token/'),
        revoke: address.resolve('/o/revoke_token/'),
      ).write(store);
      final repository = await openRepository();
      addTearDown(repository.db.close);
      await repository.setServerAddress(address.display);
      await repository.setSyncMode(SyncMode.server);
      final state = AppState(
        repository,
        store: store,
        serverHttp: (_) => server,
        syncDelay: const Duration(seconds: 1),
        openUrl: (_) async => true,
      );
      await tester.pumpWidget(
        HousecairnApp(state: state, locale: Locale(locale)),
      );
      await tester.pumpAndSettle();
      final flat = await repository.createHome(name: 'Flat');
      // The round a moment after the change.
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      final l10n = lookupAppLocalizations(Locale(locale));

      expect(
        find.descendant(
          of: find.byKey(const Key('sync-banner')),
          matching: find.text(l10n.syncHomesCount(1)),
        ),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('sync-banner')));
      await tester.pumpAndSettle();
      final line = find.byKey(Key('home-refused-$flat'));
      expect(
        find.descendant(of: line, matching: find.text('Flat')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: line, matching: find.text(l10n.syncHomeNoRight)),
        findsOneWidget,
      );
      expect(find.text(l10n.syncHomesHelp), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Allowed on the server: the next sync creates it, the line goes.
      server.refuseCreate = null;
      await tester.tap(find.byKey(const Key('sync-now')));
      await tester.pumpAndSettle();
      expect(line, findsNothing);
      expect(server.homes.keys, contains(flat));
    });
  }

  testWidgets('meets the guidelines of tap target, label and contrast', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await toConfirm(tester);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    await tap(tester, 'server-keep-server');
    await tap(tester, 'server-export-skip');
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    semantics.dispose();
  });
}
