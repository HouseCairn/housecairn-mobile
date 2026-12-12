// SPDX-License-Identifier: AGPL-3.0-only

// The length rules of docs/writing.md (principles 3 and 11), on the ARB files:
// no message of more than 25 words, and no French more than 20 % longer than
// its English, except where a list below says why. A message is measured by
// its longest form: a plural or a select counts the words of the form that
// has the most, a placeholder counts as one word.

import 'package:flutter_test/flutter_test.dart';

import 'support/arb.dart';

/// The most words a message may have on a screen (principle 11).
const maxWords = 25;

/// The most sentences of a help sheet, the text an ⓘ opens (principle 3).
const maxSheetSentences = 3;

/// From this many English words on, the French may not be more than 20 %
/// longer. Under it, one word more is already 20 %: "Off" is "Désactivé".
const ratioFrom = 8;

/// The French may be this much longer than the English, at most.
const maxRatio = 1.2;

/// Legal and security texts, kept at their length (principle 10), with the
/// reason.
const legal = <String, String>{
  'subscriptionRenewal':
      'the auto-renewal notice of the stores, next to the purchase button',
};

/// The help sheets (ⓘ, `HcInfoButton`): on demand, three sentences at most,
/// longer than a line of a screen.
const helpSheets = {
  'wayAloneInfo',
  'wayFamilyInfo',
  'wayServerInfo',
  'appLockInfo',
};

/// Messages still too long, by the lot of docs/writing.md that rewrites
/// them. A lot empties its list; a message that meets the rule again must
/// leave it, and the test says so.
const pendingLength = <String, Set<String>>{
  'T2 family sync and subscription': {
    'pushWakeNone',
    'recoveryCodeHelp',
    'recoveryCodeNewText',
    'recoveryCodeWarning',
    'relaySeesCannotForge',
    'relaySeesIntro',
    'relaySeesSeesRhythm',
    'relaySeesSeesSubscription',
    'subscriptionIntro',
    'subscriptionNoStore',
    'subscriptionRestoreHelp',
  },
  'T3 budget': {
    'costAYearExplained',
    'natureExplained',
    'projectsCountedExplained',
    'projectsPlannedExplained',
    'upkeepExplained',
  },
  'T4 done task, lists and forms': {
    'contractorsEmpty',
    'itemStockLinkIntro',
    'materialNewArticleHelp',
    'otherCostsHelpPlanned',
    'plannedCountsHelp',
    'plannedCountsHelpStock',
    'templatesIntro',
  },
  'T5 server, backup and errors': {
    'backupExportHelp',
    'scanUnknown',
    'serverAddressHelp',
    'serverHttpNeedsLocalIp',
    'serverHttpWarning',
    'serverSeesEverything',
    'syncRefusedHelp',
    'syncRefusedMalformed',
    'wayLeaveServerText',
  },
};

/// French messages still more than 20 % longer than their English, by lot,
/// as [pendingLength].
const pendingRatio = <String, Set<String>>{
  'T2 family sync and subscription': {
    'subscriptionStateExpired',
    'subscriptionStateNone',
    'subscriptionStateRefunded',
  },
  'T3 budget': {'spentExplained'},
  'T4 done task, lists and forms': {
    'itemStockLinkNone',
    'labelsEmpty',
    'linesEmpty',
    'roomMemoryEmpty',
  },
  'T5 server, backup and errors': {
    'errQuoteNeedsLine',
    'filesRefusedTooLarge',
    'serverNoHomes',
    'syncNoticeViewChanged',
  },
};

/// The texts [message] can show: one per form of each plural or select,
/// the rest of the message around it.
List<String> forms(String message) {
  var from = 0;
  while (true) {
    final open = message.indexOf('{', from);
    if (open < 0) return [message];
    final close = _closing(message, open);
    final inner = message.substring(open + 1, close);
    final choice = RegExp(
      r'^\s*\w+\s*,\s*(?:plural|select)\s*,(.*)$',
      dotAll: true,
    ).firstMatch(inner);
    if (choice == null) {
      from = close + 1;
      continue;
    }
    final body = choice.group(1)!;
    final before = message.substring(0, open);
    final after = forms(message.substring(close + 1));
    final out = <String>[];
    var at = 0;
    while (true) {
      final b = body.indexOf('{', at);
      if (b < 0) break;
      final e = _closing(body, b);
      for (final form in forms(body.substring(b + 1, e))) {
        for (final rest in after) {
          out.add('$before$form$rest');
        }
      }
      at = e + 1;
    }
    return out;
  }
}

int _closing(String s, int open) {
  var depth = 0;
  for (var i = open; i < s.length; i++) {
    if (s[i] == '{') depth++;
    if (s[i] == '}' && --depth == 0) return i;
  }
  throw FormatException('unbalanced braces', s, open);
}

final _wordish = RegExp(r'[\p{L}\p{N}]', unicode: true);

/// The words of the longest form of [message]: what is between spaces and
/// holds a letter or a digit (so `?`, `:` and `·` are not words).
int words(String message) =>
    forms(message)
        .map((f) => f.split(RegExp(r'\s+')).where(_wordish.hasMatch).length)
        .reduce((a, b) => a > b ? a : b);

/// The characters of the longest form of [message], spaces folded.
int characters(String message) =>
    forms(message)
        .map((f) => f.trim().split(RegExp(r'\s+')).join(' ').length)
        .reduce((a, b) => a > b ? a : b);

/// The sentences of [text]: what ends with `.`, `?` or `!` before a space
/// or the end.
int sentences(String text) =>
    RegExp(r'[.?!](?=\s|$)').allMatches(text.trim()).length;

/// Whether the French [fr] is longer than the English [en] beyond the rule:
/// more than 20 % more words *and* more than 20 % more characters. A French
/// that takes more words but no more room ("end-to-end", "de bout en
/// bout") does not read longer.
bool frenchTooLong(String en, String fr) =>
    words(en) >= ratioFrom &&
    words(fr) > maxRatio * words(en) &&
    characters(fr) > maxRatio * characters(en);

void main() {
  final en = arbMessages('en');
  final fr = arbMessages('fr');
  final pendingLong = {for (final keys in pendingLength.values) ...keys};
  final pendingLonger = {for (final keys in pendingRatio.values) ...keys};

  group('how a message is measured', () {
    test('a plural counts its longest form, a placeholder one word', () {
      const m =
          '{count, plural, one{1 task hidden.} other{{count} tasks hidden '
          'until their date nears.}}';
      expect(forms(m), hasLength(2));
      expect(words(m), 7);
      expect(words('Found in {source}. Check, then save.'), 6);
      expect(words('Lecture seule : non abonné.'), 4);
    });

    test('the sentences of a sheet', () {
      expect(sentences('One. Two? Three!'), 3);
      expect(sentences('Version 1.2 is out.'), 1);
      expect(sentences('Pourquoi ? Parce que.'), 2);
    });

    test('a French longer in words only is not too long', () {
      expect(
        frenchTooLong(
          'Share with your phones. End-to-end encrypted, by subscription.',
          'Partagez avec vos téléphones. Chiffré de bout en bout, sur '
              'abonnement.',
        ),
        isFalse,
      );
      expect(
        frenchTooLong(
          'No budget line yet. Add one to say what you plan.',
          'Aucune ligne de budget pour l’instant. Ajoutez-en une pour dire ce '
              'que vous prévoyez de dépenser.',
        ),
        isTrue,
      );
    });
  });

  group('length of the messages (docs/writing.md, principle 11)', () {
    for (final locale in ['en', 'fr']) {
      test('no message of more than $maxWords words ($locale)', () {
        final messages = arbMessages(locale);
        final long = [
          for (final MapEntry(:key, :value) in messages.entries)
            if (words(value) > maxWords &&
                !legal.containsKey(key) &&
                !helpSheets.contains(key) &&
                !pendingLong.contains(key))
              '$key (${words(value)} words)',
        ];
        expect(long, isEmpty, reason: 'shorten, or move to a help sheet');
      });
    }

    test('a help sheet has $maxSheetSentences sentences at most', () {
      for (final key in helpSheets) {
        for (final locale in [en, fr]) {
          expect(
            sentences(locale[key]!),
            lessThanOrEqualTo(maxSheetSentences),
            reason: key,
          );
        }
      }
    });

    test('no French more than 20 % longer than its English', () {
      final longer = [
        for (final key in en.keys)
          if (frenchTooLong(en[key]!, fr[key]!) && !pendingLonger.contains(key))
            '$key (${words(en[key]!)} → ${words(fr[key]!)} words, '
                '${characters(en[key]!)} → ${characters(fr[key]!)} '
                'characters)',
      ];
      expect(longer, isEmpty);
    });
  });

  group('the lists of exceptions stay true', () {
    test('every key of the lists is a message', () {
      for (final key in {
        ...legal.keys,
        ...helpSheets,
        ...pendingLong,
        ...pendingLonger,
      }) {
        expect(en.containsKey(key), isTrue, reason: key);
      }
    });

    test('a pending message still too long stays; one that is not leaves', () {
      for (final MapEntry(key: lot, value: keys) in pendingLength.entries) {
        for (final key in keys) {
          expect(
            words(en[key]!) > maxWords || words(fr[key]!) > maxWords,
            isTrue,
            reason: '$key meets the rule: remove it from "$lot"',
          );
        }
      }
      for (final MapEntry(key: lot, value: keys) in pendingRatio.entries) {
        for (final key in keys) {
          expect(
            frenchTooLong(en[key]!, fr[key]!),
            isTrue,
            reason: '$key meets the rule: remove it from "$lot"',
          );
        }
      }
    });

    test('a key is in one list only', () {
      final all = [
        ...legal.keys,
        ...helpSheets,
        for (final keys in pendingLength.values) ...keys,
      ];
      expect(all.toSet(), hasLength(all.length));
    });
  });
}
