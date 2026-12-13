// SPDX-License-Identifier: AGPL-3.0-only

// Golden files of the screens where a code or a passphrase is typed (OWASP
// MASWE-0031), at 360 px, at text size 1 and 2, in English and French: the
// fields hidden with a text typed, and the same text shown. Regenerate after
// a deliberate change:
//   flutter test --update-goldens test/goldens_secret_fields_test.dart
// and review every changed image in the pull request.

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/app.dart' show onPhone;
import 'support/goldens.dart';
import 'support/secret_scenes.dart';

void main() {
  setUpAll(() async {
    useTolerantGoldens();
    await loadAppFonts();
  });

  // The height of the screen at text size 1 and 2.
  const heights = {
    'invite_code': (760.0, 1100.0),
    'join': (760.0, 1300.0),
    'recover': (760.0, 1300.0),
    'recovery_check': (1000.0, 1900.0),
    'export': (900.0, 1700.0),
    'import': (760.0, 1300.0),
  };

  for (final locale in ['en', 'fr']) {
    for (final scene in secretScenes) {
      final (h1, h2) = heights[scene.name]!;
      for (final (scale, height) in [(1.0, h1), (2.0, h2)]) {
        final tag = 'x${scale.toInt()}';
        // Shown, at text size 1 only: the size does not change the state.
        for (final shown in scale == 1 ? [false, true] : [false]) {
          // The text typed hidden (the state on opening, after typing), then
          // shown with the button of the first field.
          final state = shown ? 'shown' : 'hidden';
          testWidgets('${scene.name}, $locale, $tag, $state', (tester) async {
            // Two panes side by side for the invitation; a phone otherwise.
            final wide = scene.name == 'invite_code';
            await onPhone(
              tester,
              textScale: scale,
              width: wide ? 720 : 360,
              height: height,
            );
            final shoot = await scene.open(tester, locale);
            for (final field in scene.fields) {
              await tester.enterText(find.byKey(Key(field.key)), field.typed);
            }
            if (shown) {
              for (final field in scene.fields) {
                await tester.tap(find.byKey(Key('${field.key}-toggle')));
              }
            }
            await tester.pumpAndSettle();
            await expectLater(
              shoot,
              matchesGoldenFile(
                'goldens/secret_${scene.name}_${locale}_${tag}_$state.png',
              ),
            );
          });
        }
      }
    }
  }
}
