// SPDX-License-Identifier: AGPL-3.0-only

// The fields where a code of the family or a passphrase is typed (OWASP
// MASWE-0031): each one is hidden at the start, asks the keyboard not to
// suggest or learn, and has a Show / Hide button that a screen reader reads
// with the name of the field and its state. The app does not refuse the
// keyboards of other makers; it asks them, and this is what is asked.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:housecairn_mobile/design/widgets.dart';
import 'package:housecairn_mobile/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import 'support/secret_scenes.dart';

TextField fieldOf(WidgetTester tester, String key) =>
    tester.widget<TextField>(find.byKey(Key(key)));

EditableText editableOf(WidgetTester tester, String key) =>
    tester.widget<EditableText>(
      find.descendant(
        of: find.byKey(Key(key)),
        matching: find.byType(EditableText),
      ),
    );

Finder toggleOf(String key) => find.byKey(Key('$key-toggle'));

void main() {
  for (final locale in ['en', 'fr']) {
    for (final scene in secretScenes) {
      for (final field in scene.fields) {
        testWidgets('$locale: ${field.key} is hidden, asks for no suggestions, '
            'and the button shows and hides it', (tester) async {
          tester.view.physicalSize = const Size(2160, 3600);
          tester.view.devicePixelRatio = 3;
          addTearDown(tester.view.reset);
          await scene.open(tester, locale);
          final l10n = await AppLocalizations.delegate.load(Locale(locale));
          final key = field.key;

          // At the start: hidden, and the keyboard is asked for no
          // suggestion, no correction, no learning, no autofill.
          var f = fieldOf(tester, key);
          expect(f.obscureText, isTrue);
          expect(f.enableSuggestions, isFalse);
          expect(f.autocorrect, isFalse);
          expect(f.enableIMEPersonalizedLearning, isFalse);
          expect(f.smartDashesType, SmartDashesType.disabled);
          expect(f.smartQuotesType, SmartQuotesType.disabled);
          expect(f.autofillHints ?? const <String>[], isEmpty);
          expect(f.keyboardType, field.keyboard);
          expect(f.textCapitalization, field.capitalization);
          expect(f.maxLines, 1);
          expect(
            find.descendant(
              of: toggleOf(key),
              matching: find.text(l10n.secretShow),
            ),
            findsOneWidget,
          );

          // What is typed is hidden on screen and kept in the field.
          await tester.enterText(find.byKey(Key(key)), field.typed);
          await tester.pump();
          // `find.text` sees the value of an obscured field: what is
          // drawn is the editable text with its obscure flag.
          expect(editableOf(tester, key).obscureText, isTrue);
          expect(f.controller!.text, field.typed);

          // The button reads "Show <field>", state hidden.
          final handle = tester.ensureSemantics();
          final name = tester
              .widget<HcField>(
                find.ancestor(
                  of: find.byKey(Key(key)),
                  matching: find.byType(HcField),
                ),
              )
              .label;
          var node = tester.getSemantics(toggleOf(key));
          expect(node.label, l10n.secretShowField(name));
          expect(node.value, l10n.secretStateHidden);

          // Show: the text is readable, the field is no more obscured, the
          // text typed is kept; the button now reads "Hide <field>".
          await tester.tap(toggleOf(key));
          await tester.pump();
          f = fieldOf(tester, key);
          expect(f.obscureText, isFalse);
          expect(editableOf(tester, key).obscureText, isFalse);
          expect(f.enableSuggestions, isFalse);
          expect(f.autocorrect, isFalse);
          expect(f.enableIMEPersonalizedLearning, isFalse);
          expect(f.controller!.text, field.typed);
          expect(
            find.descendant(
              of: toggleOf(key),
              matching: find.text(l10n.secretHide),
            ),
            findsOneWidget,
          );
          node = tester.getSemantics(toggleOf(key));
          expect(node.label, l10n.secretHideField(name));
          expect(node.value, l10n.secretStateShown);

          // Hide again.
          await tester.tap(toggleOf(key));
          await tester.pump();
          f = fieldOf(tester, key);
          expect(f.obscureText, isTrue);
          expect(f.controller!.text, field.typed);
          node = tester.getSemantics(toggleOf(key));
          expect(node.value, l10n.secretStateHidden);
          handle.dispose();
        });
      }
    }
  }

  test('the button is read with the name of its field', () async {
    final en = await AppLocalizations.delegate.load(const Locale('en'));
    final fr = await AppLocalizations.delegate.load(const Locale('fr'));
    expect(en.secretShowField(en.recoveryCodeLabel), 'Show Recovery code');
    expect(en.secretHideField(en.recoveryCodeLabel), 'Hide Recovery code');
    expect(
      fr.secretShowField(fr.recoveryCodeLabel),
      'Afficher Code de récupération',
    );
    expect(
      fr.secretHideField(fr.recoveryCodeLabel),
      'Masquer Code de récupération',
    );
  });

  test(
    'every field of a secret goes through HcSecretField, none is left plain',
    () {
      // The fields the screens build with `HcSecretField`, and those of the
      // scenes above, are the same list: a new field for a code or a
      // passphrase has to be added to both, with its test.
      final used = <String>{};
      for (final file in Directory('lib/ui').listSync(recursive: true)) {
        if (file is! File || !file.path.endsWith('.dart')) continue;
        final source = file.readAsStringSync();
        // A secret field written by hand would escape the rules.
        expect(
          source,
          isNot(contains('obscureText')),
          reason: '${file.path}: use HcSecretField',
        );
        used.addAll(
          RegExp(
            r"HcSecretField\([^)]*?fieldKey:\s*(?:const\s*)?Key\('([^']+)'\)",
            dotAll: true,
          ).allMatches(source).map((m) => m.group(1)!),
        );
        used.addAll(
          RegExp(
            r'HcSecretField\([^)]*?fieldKey:\s*key,',
            dotAll: true,
          ).allMatches(source).map((_) => 'recovery-check-*'),
        );
      }
      final tested = {
        for (final s in secretScenes)
          for (final f in s.fields)
            if (f.key.startsWith('recovery-check-'))
              'recovery-check-*'
            else
              f.key,
      };
      expect(used, tested);
    },
  );
}
