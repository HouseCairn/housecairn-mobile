// SPDX-License-Identifier: AGPL-3.0-only

// The sheet of Bought (docs/adr/0023, the mock-up): Bought on a row of To buy
// asks how many were bought, the proposed quantity first, puts them in the
// stock and says so with an Undo that takes them back; Close changes nothing,
// and a quantity that is not a number, or not more than zero, is refused in
// the sheet. The same sheet opens on the page of a room, and on iOS it is the
// sheet of iOS.

import 'package:decimal/decimal.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housecairn_mobile/data/repository.dart';
import 'package:housecairn_mobile/ui/bought_sheet.dart';
import 'package:housecairn_mobile/ui/rooms.dart';
import 'package:housecairn_mobile/ui/state.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'support/app.dart';
import 'support/arb.dart';
import 'support/fakes.dart';
import 'support/lot2b.dart';
import 'support/lot3a.dart';
import 'support/screens_2b.dart';

void main() {
  setUpAll(initializeDateFormatting);

  for (final MapEntry(key: locale, value: l) in labels.entries) {
    String t(String en, String fr) => locale == 'en' ? en : fr;
    final m = arbMessages(locale);

    Future<(AppState, Lot3a, ToBuyRow)> start(
      WidgetTester tester, {
      bool onRoom = false,
    }) async {
      await onPhone(tester, height: 1400);
      late Lot3a data;
      final state = await pumpApp(
        tester,
        locale: locale,
        seed: (r) async => data = await Lot3a.seed(r),
        notifier: FakeNotifier(),
      );
      await state.choose(data.main);
      await tester.pumpAndSettle();
      final row = (await state.repository.toBuyRows(data.main))
          .firstWhere((r) => r.article.id == data.filter);
      if (onRoom) {
        await openScreen(
          tester,
          RoomScreen(homeId: data.main, roomId: data.base.cellar),
        );
      } else {
        await screens3a.firstWhere((s) => s.$1 == 'stock').$2(tester, data, l);
      }
      return (state, data, row);
    }

    for (final onRoom in [false, true]) {
      final where = onRoom ? 'a room' : 'Stock';

      testWidgets('on $where, Bought asks how many, puts them in the stock '
          'and Undo takes them back, $locale', (tester) async {
        final (state, data, row) = await start(tester, onRoom: onRoom);
        final repository = state.repository;
        final before = await repository.stockLevel(data.filter);
        expect(row.proposed, greaterThan(Decimal.zero));
        await tester.tap(find.byKey(Key('bought-${data.filter}')));
        await tester.pumpAndSettle();
        // The sheet: the article, the quantity proposed, two buttons.
        expect(find.byKey(const Key('bought-sheet')), findsOneWidget);
        expect(
          tester.widget<Text>(find.byKey(const Key('bought-sheet-title'))).data,
          'MAIN FILTER',
        );
        expect(find.text(m['toBuyHowMany']!), findsOneWidget);
        expect(
          tester
              .widget<TextFormField>(find.byKey(const Key('bought-quantity')))
              .controller!
              .text,
          '${row.proposed}',
        );
        // Nothing is in the stock before Put back in stock.
        expect(await repository.stockLevel(data.filter), before);
        await tester.enterText(find.byKey(const Key('bought-quantity')), '3');
        await tester.tap(find.byKey(const Key('bought-save')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('bought-sheet')), findsNothing);
        expect(
          await repository.stockLevel(data.filter),
          before + Decimal.fromInt(3),
        );
        expect(
          find.text(t('Added to stock.', 'Ajouté au stock.')),
          findsOneWidget,
        );
        await tester.tap(find.text(t('Undo', 'Annuler')));
        await tester.pumpAndSettle();
        expect(await repository.stockLevel(data.filter), before);
      });
    }

    testWidgets('Close changes nothing, $locale', (tester) async {
      final (state, data, _) = await start(tester);
      final before = await state.repository.stockLevel(data.filter);
      await tester.tap(find.byKey(Key('bought-${data.filter}')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('bought-close')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('bought-sheet')), findsNothing);
      expect(await state.repository.stockLevel(data.filter), before);
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('a quantity that is not a number, or not more than zero, is '
        'refused in the sheet, $locale', (tester) async {
      final (state, data, _) = await start(tester);
      final before = await state.repository.stockLevel(data.filter);
      await tester.tap(find.byKey(Key('bought-${data.filter}')));
      await tester.pumpAndSettle();
      for (final (text, message) in [
        ('abc', m['errQuantityInvalid']!),
        ('0', m['errQuantityNotPositive']!),
      ]) {
        await tester.enterText(find.byKey(const Key('bought-quantity')), text);
        await tester.tap(find.byKey(const Key('bought-save')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('bought-sheet')), findsOneWidget);
        expect(find.text(message), findsOneWidget, reason: text);
      }
      expect(await state.repository.stockLevel(data.filter), before);
    });

    testWidgets('on iOS it is the sheet of iOS, and a comma is a decimal '
        'point, $locale', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      try {
        final (state, data, _) = await start(tester);
        final before = await state.repository.stockLevel(data.filter);
        await tester.tap(find.byKey(Key('bought-${data.filter}')));
        await tester.pumpAndSettle();
        expect(find.byType(BoughtSheet), findsOneWidget);
        await tester.enterText(find.byKey(const Key('bought-quantity')), '1,5');
        await tester.tap(find.byKey(const Key('bought-save')));
        await tester.pumpAndSettle();
        expect(
          await state.repository.stockLevel(data.filter),
          before + Decimal.parse('1.5'),
        );
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  }
}
