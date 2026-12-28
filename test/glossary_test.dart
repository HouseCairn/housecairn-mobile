// SPDX-License-Identifier: AGPL-3.0-only

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'support/arb.dart';

/// The terms of the glossary of the web (design/glossary.json, a copy of the web file,
/// design/patterns.md of HouseCairn/housecairn), by id.
final Map<String, Map<String, dynamic>> glossary = {
  for (final term
      in (jsonDecode(File('design/glossary.json').readAsStringSync())
              as Map<String, dynamic>)['terms']
          as List<dynamic>)
    (term as Map<String, dynamic>)['id'] as String: term,
};

/// The ARB keys that show a term of the glossary, and the term.
///
/// `navToday` and `navRooms` are not here: the bar says To do and Home since
/// web ADR 0104 (docs/adr/0022), words the copy of the glossary pinned to the
/// web release does not have yet; `shell_test.dart` holds them until the pin
/// moves to a release that has them.
const keys = <String, String>{
  'todayToday': 'today',
  'budgetRooms': 'rooms',
  'navProjects': 'projects',
  'budgetProjects': 'projects',
  'navBudget': 'budget',
  'budgetHeading': 'budget',
  'navMore': 'more',
  'moreHomeGroup': 'home',
  'moreMeGroup': 'me',
  'moreHelpGroup': 'help',
  'about': 'about',
  'homes': 'my-homes',
  'contractors': 'contractors',
  'notifications': 'notifications',
  'room': 'room',
  'item': 'item',
  'itemKindEquipment': 'equipment',
  'stock': 'stock',
  'materialArticle': 'stock-item',
  'materials': 'materials',
  'natureMaterial': 'materials',
  'suppliers': 'suppliers',
  'paintArticle': 'paint-left',
  'budgetUpkeep': 'upkeep',
  'actionDone': 'done',
  'actionPostpone': 'postpone',
  'actionSkip': 'skip',
  'undo': 'undo',
  'edit': 'edit',
  'save': 'save',
  'cancel': 'cancel',
  'delete': 'delete',
  'todayOverdue': 'overdue',
  'todayComingUp': 'coming-up',
  'todayNoDate': 'no-date',
  'repeat': 'repeat',
  'season': 'season',
  'priority': 'priority',
  'addTask': 'add-task',
  'addRoom': 'add-room',
  'addItem': 'add-item',
  'addPhoto': 'add-photo',
  'reports': 'reports',
  'reportProblem': 'report-a-problem',
  'reportsOpen': 'reports-open',
  'reportsClosed': 'reports-closed',
  'reportsAll': 'reports-all',
  'whatIsWrong': 'what-is-wrong',
  'reportWhere': 'where',
  'sendReport': 'send-report',
  'envelope': 'envelope',
  'spent': 'spent',
  'amountPlanned': 'amount-planned',
  'projectPlanned': 'amount-planned',
  'amountCommitted': 'committed',
  'amountPaid': 'paid',
  'projectsInProgress': 'in-progress',
  'projectsIdeas': 'ideas',
  'projectsFinished': 'finished-tab',
  'quotes': 'quotes',
  'guide': 'guide',
  'exampleHome': 'example-home',
};

/// Keys known to differ from the glossary, with the word the app says. The
/// glossary is a copy of the web file and changes with the web release that
/// takes the shared lexicon (design/glossary.json is never edited here). The test fails
/// once a key agrees, so that this list only shrinks.
const pending = <String, String>{
  'item': 'Équipement, where the glossary still says Élément',
  'itemKindEquipment':
      'a kind of item is Appareil in French, not the word of the item',
  'stock': 'Stock, where the glossary still says Matériel',
  'materials': 'What you need, where the glossary still says Materials',
  'actionSkip':
      'Skip this time, Passer cette fois, where the glossary says Ignorer',
  'repeat': 'Répéter, where the glossary says Répétition',
  'addItem':
      'Ajouter un équipement, where the glossary says Ajouter un élément',
  'reports': 'Problems, where the glossary says Reports',
  'sendReport': 'Report the problem, where the glossary says Send the report',
  'envelope': 'Yearly budget, where the glossary says Envelope',
  'spent': 'Paid or committed, where the glossary says Spent',
  // Ahead of the web release the glossary is pinned to, which still says
  // Intervenants. Remove it when the pin moves to the web release that says
  // Artisans (the copy design/glossary.json then agrees with the ARB).
  'contractors': 'Artisans, where the glossary still says Intervenants',
};

void main() {
  final en = arbMessages('en');
  final fr = arbMessages('fr');

  test('every key and term of the table exists', () {
    for (final entry in keys.entries) {
      expect(en, contains(entry.key), reason: 'no ARB key ${entry.key}');
      expect(glossary, contains(entry.value), reason: 'no term ${entry.value}');
    }
    for (final key in pending.keys) {
      expect(keys, contains(key), reason: 'pending key $key is not in keys');
    }
  });

  for (final entry in keys.entries) {
    test('${entry.key} says the term ${entry.value} of the glossary', () {
      final term = glossary[entry.value]!;
      final agrees = en[entry.key] == term['en'] && fr[entry.key] == term['fr'];
      if (pending.containsKey(entry.key)) {
        expect(
          agrees,
          isFalse,
          reason:
              '${entry.key} now agrees with the glossary: remove it from pending',
        );
      } else {
        expect(en[entry.key], term['en'], reason: '${entry.key} (en)');
        expect(fr[entry.key], term['fr'], reason: '${entry.key} (fr)');
      }
    });
  }
}
