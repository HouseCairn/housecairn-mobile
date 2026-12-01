// SPDX-License-Identifier: AGPL-3.0-only

import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../core/db.dart';
import 'database.steps.dart';
import 'tables.dart';

export 'tables.dart';

part 'database.g.dart';

/// The one SQLite database of the app (docs/adr/0002-local-storage-and-migrations.md).
///
/// Schema 1 had no table. Schema 2 (lot 2a) has the homes, rooms, items,
/// photos, contractors, tasks and occurrences, `field_clock` and the local
/// settings of the phone (lib/data/tables.dart). Schema 3 (lot 3a) adds the
/// stock: articles, their rooms and compatible items, suppliers, movements,
/// the materials of tasks and the draws of done occurrences. Schema 4 (lot 3b)
/// adds projects with their rooms, budget lines, quotes, files, links and
/// tasks, the annual envelopes and the reports, and four nullable columns:
/// the two budgets of a task, the real cost of an occurrence, the paint left
/// of a room. Schema 5 adds the manufacturer's warranty of an item, six
/// columns (web ADR 0080). Schema 6 (lot 4) adds the tables of sync:
/// `op_log`, `extra`, `pending`, `purged_homes` and `other_versions`. Schema 7
/// (lot 4b) adds `server_seen`, the mark of the rows a server has seen.
/// Schema 8 (lot 4c) adds `file_sync`, the files to send and to fetch.
/// Schema 9 (lot 4d) adds `task_attachments`, the photos and files of tasks.
/// Schema 10 (web ADR 0084) adds the mark `homes.is_example` of the example
/// home of the guide and `step_ticks`, the steps of the guide done.
/// Schema 11 (docs/adr/0014-qr-labels.md) adds `labels`, the QR labels of
/// rooms, items and stock articles, kept on the phone. Schema 12 adds the
/// barcodes. Schema 13 (web ADR 0092) adds the fields of the real cost the
/// server keeps, read only: `material_draws.unit_price`,
/// `occurrences.planned_labour` and `occurrences.planned_material`. Schema
/// 14 (lot 5b2b) adds the members of the family to tasks and occurrences:
/// `tasks.assignee_id` and `occurrences.completed_by_id`.
/// Migrations are drift's
/// guided migrations: `dart run drift_dev make-migrations` keeps one schema
/// file per version in `drift_schemas/` and generates the step-by-step code
/// (`database.steps.dart`) and the migration tests under `test/drift/`.
/// Every write goes through the repository (lib/data/repository.dart).
@DriftDatabase(
  tables: [
    Homes,
    Rooms,
    Items,
    Photos,
    Contractors,
    Tasks,
    Occurrences,
    Articles,
    ArticleRooms,
    ArticleItems,
    Suppliers,
    Movements,
    TaskMaterials,
    MaterialDraws,
    Projects,
    ProjectRooms,
    BudgetLines,
    Quotes,
    ProjectFiles,
    ProjectLinks,
    ProjectTasks,
    AnnualEnvelopes,
    Reports,
    FieldClock,
    LocalSettings,
    OpLog,
    Extra,
    Pending,
    PurgedHomes,
    OtherVersions,
    ServerSeen,
    FileSync,
    TaskAttachments,
    StepTicks,
    Labels,
  ],
)
class AppDatabase extends _$AppDatabase implements Db {
  AppDatabase(super.executor);

  /// The database file of the app, `housecairn.sqlite`, in the app's private
  /// directory, opened in a background isolate.
  factory AppDatabase.onPhone() =>
      AppDatabase(driftDatabase(name: 'housecairn'));

  @override
  int get schemaVersion => 14;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    onUpgrade: (m, from, to) async {
      // A file of a newer app (a downgrade is also an upgrade call) is
      // refused, never opened as if it were of this schema.
      if (from > to || to != schemaVersion) {
        throw StateError('No migration from schema $from to $to.');
      }
      await m.runMigrationSteps(
        from: from,
        to: to,
        steps: migrationSteps(
          from1To2: (m, schema) async {
            for (final table
                in schema.entities.whereType<TableInfo<Table, dynamic>>()) {
              await m.createTable(table);
            }
            for (final index in schema.entities.whereType<Index>()) {
              await m.create(index);
            }
          },
          from2To3: (m, schema) async {
            // Only new tables and their indexes: nothing of schema 2 moves.
            for (final table in [
              schema.articles,
              schema.articleRooms,
              schema.articleItems,
              schema.suppliers,
              schema.movements,
              schema.taskMaterials,
              schema.materialDraws,
            ]) {
              await m.createTable(table);
            }
            for (final index in [
              schema.articleHomeName,
              schema.movementArticle,
              schema.materialTask,
              schema.drawOccurrence,
            ]) {
              await m.create(index);
            }
          },
          from3To4: (m, schema) async {
            // Four nullable columns and new tables: no row of schema 3 moves.
            await m.addColumn(schema.rooms, schema.rooms.paintArticleId);
            await m.addColumn(schema.tasks, schema.tasks.materialBudget);
            await m.addColumn(schema.tasks, schema.tasks.labourBudget);
            await m.addColumn(
              schema.occurrences,
              schema.occurrences.actualCost,
            );
            for (final table in [
              schema.projects,
              schema.projectRooms,
              schema.budgetLines,
              schema.quotes,
              schema.projectFiles,
              schema.projectLinks,
              schema.projectTasks,
              schema.annualEnvelopes,
              schema.reports,
            ]) {
              await m.createTable(table);
            }
            for (final index in [
              schema.projectHomeStatus,
              schema.lineProject,
              schema.quoteProject,
              schema.reportHomeStatus,
            ]) {
              await m.create(index);
            }
          },
          from4To5: (m, schema) async {
            // The manufacturer's warranty of an item (web ADR 0080): six
            // columns, nullable or with a default; the end already typed
            // stays as it is.
            for (final column in [
              schema.items.purchasedOn,
              schema.items.warrantyDuration,
              schema.items.warrantyDurationUnit,
              schema.items.warrantyProvider,
              schema.items.warrantyProviderName,
              schema.items.warrantyStartsOn,
            ]) {
              await m.addColumn(schema.items, column);
            }
          },
          from5To6: (m, schema) async {
            // The tables of sync (lot 4), new and empty: no row moves.
            for (final table in [
              schema.opLog,
              schema.extra,
              schema.pending,
              schema.purgedHomes,
              schema.otherVersions,
            ]) {
              await m.createTable(table);
            }
            // The id of an annual envelope becomes the one of ADR 0003 and of
            // the web (`envelope:` and four digits, was
            // `projects.annualenvelope:<year>`): the rows and their clocks
            // take it, nothing else moves. No other phone had them: sync did
            // not exist before this schema.
            final envelopes = await customSelect(
              'SELECT id, home_id, year FROM annual_envelopes',
            ).get();
            for (final row in envelopes) {
              final old = row.data['id'] as Uint8List;
              final home = const UuidConverter().fromSql(
                row.data['home_id'] as Uint8List,
              );
              final String newId;
              try {
                newId = envelopeIdOf(home, row.data['year'] as int);
              } on FormatException {
                // A home id that is not an RFC 4122 UUID (never made by the
                // app): the row keeps the id it has.
                continue;
              }
              final id = uuidBytes(newId);
              await customStatement(
                'UPDATE annual_envelopes SET id = ? WHERE id = ?',
                [id, old],
              );
              await customStatement(
                'UPDATE field_clock SET row_id = ? WHERE entity = '
                "'projects.annualenvelope' AND row_id = ?",
                [id, old],
              );
            }
          },
          from6To7: (m, schema) async {
            // The mark "seen by the server" (lot 4b), a new empty table: no
            // row moves.
            await m.createTable(schema.serverSeen);
          },
          from7To8: (m, schema) async {
            // The files of a server (lot 4c), a new empty table: no row
            // moves.
            await m.createTable(schema.fileSync);
          },
          from8To9: (m, schema) async {
            // The attachments of tasks (lot 4d), a new empty table and its
            // index: no row moves. The operations of attachments a server
            // sent before are in `pending`, applied at the next sync.
            await m.createTable(schema.taskAttachments);
            await m.create(schema.attachmentTask);
          },
          from9To10: (m, schema) async {
            // The example home of the guide (web ADR 0084): one column with
            // a default, so that every home already there reads as a real
            // one, and the ticks of its steps, a new empty table.
            await m.addColumn(schema.homes, schema.homes.isExample);
            await m.createTable(schema.stepTicks);
          },
          from10To11: (m, schema) async {
            // The QR labels (docs/adr/0014-qr-labels.md), a new empty table
            // and its indexes: no row moves.
            await m.createTable(schema.labels);
            await m.create(schema.labelCode);
            await m.create(schema.labelHomeKind);
          },
          from11To12: (m, schema) async {
            // The barcodes (docs/adr/0015-barcode-lookup.md, web ADR 0083):
            // four columns with a default, so that every row already there
            // has no code and no credit. A value a server sent before this
            // build waits in `extra` and moves to its column (below).
            await m.addColumn(schema.items, schema.items.ean);
            await m.addColumn(schema.articles, schema.articles.ean);
            await m.addColumn(
              schema.articles,
              schema.articles.labelAttribution,
            );
            await m.addColumn(schema.photos, schema.photos.attribution);
            await moveBarcodeFieldsOutOfExtra(this);
          },
          from12To13: (m, schema) async {
            // The real cost the server keeps (web ADR 0092): three nullable
            // columns, read only. A value a server sent before this build
            // waits in `extra` and moves to its column (below).
            await m.addColumn(
              schema.materialDraws,
              schema.materialDraws.unitPrice,
            );
            await m.addColumn(
              schema.occurrences,
              schema.occurrences.plannedLabour,
            );
            await m.addColumn(
              schema.occurrences,
              schema.occurrences.plannedMaterial,
            );
            await moveCostFieldsOutOfExtra(this);
          },
          from13To14: (m, schema) async {
            // Members and assignment (lot 5b2b): two nullable columns, so
            // that every row already there is assigned to nobody. A value
            // another phone sent before this build waits in `extra` and
            // moves to its column (below). The `family.member` rows stay in
            // `extra`, where they have lived since schema 6.
            await m.addColumn(schema.tasks, schema.tasks.assigneeId);
            await m.addColumn(
              schema.occurrences,
              schema.occurrences.completedById,
            );
            await moveMemberFieldsOutOfExtra(this);
          },
        ),
      );
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
      await customStatement('PRAGMA journal_mode = WAL');
    },
  );

  @override
  Future<void> open() async {
    // drift opens lazily, on the first statement; this one opens, creates or
    // migrates the database, and runs beforeOpen.
    await customSelect('SELECT 1').get();
  }

  @override
  Future<String> integrityCheck() async {
    final rows = await customSelect('PRAGMA integrity_check').get();
    return rows.map((row) => row.data.values.first.toString()).join('\n');
  }
}

/// The barcode fields a server sends (web ADR 0083), by entity type and
/// table: before schema 12 the phone had no column for them and kept them
/// in `extra` as they came. The migration to schema 12 gives each to its
/// column; a value its column cannot hold stays in `extra`.
const barcodeFields = {
  'rooms.item': ('items', ['ean']),
  'stock.article': ('articles', ['ean', 'label_attribution']),
  'rooms.photo': ('photos', ['attribution']),
};

/// Moves the barcode fields kept in `extra` to their columns (schema 12).
/// Their clocks are in `field_clock` already: a field is clocked when it
/// arrives, known or not. Nothing is logged: the server has the values.
Future<void> moveBarcodeFieldsOutOfExtra(GeneratedDatabase db) async {
  final rows = await db
      .customSelect(
        'SELECT entity, row_id, json FROM extra WHERE entity IN '
        "('rooms.item', 'stock.article', 'rooms.photo')",
      )
      .get();
  for (final r in rows) {
    final entity = r.data['entity'] as String;
    final (table, fields) = barcodeFields[entity]!;
    final Map<String, Object?> kept;
    try {
      final json = jsonDecode(r.data['json'] as String);
      if (json is! Map) continue;
      kept = json.cast<String, Object?>();
    } on FormatException {
      continue;
    }
    final moved = <String, String>{};
    for (final field in fields) {
      final value = kept[field];
      if (field == 'ean' && value is String && value.length <= 14) {
        moved[field] = value;
      } else if (field != 'ean' && value is Map) {
        moved[field] = jsonEncode(value);
      }
    }
    if (moved.isEmpty) continue;
    final rowId = r.data['row_id'] as Uint8List;
    await db.customUpdate(
      'UPDATE $table SET ${[for (final f in moved.keys) '$f = ?'].join(', ')} '
      'WHERE id = ?',
      variables: [
        for (final v in moved.values) Variable<String>(v),
        Variable<Uint8List>(rowId),
      ],
    );
    final left = {...kept}..removeWhere((k, _) => moved.containsKey(k));
    if (left.isEmpty) {
      await db.customStatement(
        'DELETE FROM extra WHERE entity = ? AND row_id = ?',
        [entity, rowId],
      );
    } else {
      await db.customStatement(
        'UPDATE extra SET json = ? WHERE entity = ? AND row_id = ?',
        [jsonEncode(left), entity, rowId],
      );
    }
  }
}

/// The fields of members and assignment (lot 5b2b), by entity type and
/// table: before schema 14 the phone kept them in `extra`.
const memberFields = {
  'tasks.task': ('tasks', ['assignee_id']),
  'tasks.occurrence': ('occurrences', ['completed_by_id']),
};

final _uuidText = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
);

/// Moves the fields of members kept in `extra` to their columns (schema
/// 14), as [moveCostFieldsOutOfExtra] does: their clocks are in
/// `field_clock` already, nothing is logged. A value moves when it is
/// `null`, or a UUID in its canonical text form (8-4-4-4-12 hexadecimal
/// digits) that `uuidBytes` reads: `Uuid.parse` of package uuid 4.6 in its
/// default mode, `ValidationMode.strictRFC9562`, takes the nil UUID, the
/// max UUID and versions 0 to 8 of the RFC 9562 variant only. Any other
/// value, another variant or version included, stays in `extra`. The key
/// leaves `extra` only when the UPDATE reached a row: an `extra` row with
/// no row of its own in `tasks` or `occurrences` keeps its value.
Future<void> moveMemberFieldsOutOfExtra(GeneratedDatabase db) async {
  final rows = await db
      .customSelect(
        'SELECT entity, row_id, json FROM extra WHERE entity IN '
        "('tasks.task', 'tasks.occurrence')",
      )
      .get();
  for (final r in rows) {
    final entity = r.data['entity'] as String;
    final (table, fields) = memberFields[entity]!;
    final Map<String, Object?> kept;
    try {
      final json = jsonDecode(r.data['json'] as String);
      if (json is! Map) continue;
      kept = json.cast<String, Object?>();
    } on FormatException {
      continue;
    }
    final moved = <String, Uint8List?>{};
    for (final field in fields) {
      if (!kept.containsKey(field)) continue;
      final value = kept[field];
      if (value == null) {
        moved[field] = null;
      } else if (value is String && _uuidText.hasMatch(value.toLowerCase())) {
        try {
          moved[field] = uuidBytes(value.toLowerCase());
        } on FormatException {
          // Not a UUID `uuidBytes` can read: it stays in `extra`.
        }
      }
    }
    if (moved.isEmpty) continue;
    final rowId = r.data['row_id'] as Uint8List;
    final touched = await db.customUpdate(
      'UPDATE $table SET ${[for (final f in moved.keys) '$f = ?'].join(', ')} '
      'WHERE id = ?',
      variables: [
        for (final v in moved.values) Variable<Uint8List>(v),
        Variable<Uint8List>(rowId),
      ],
    );
    // No such row (an orphan `extra` row): nothing moved, nothing is lost.
    if (touched == 0) continue;
    final left = {...kept}..removeWhere((k, _) => moved.containsKey(k));
    if (left.isEmpty) {
      await db.customStatement(
        'DELETE FROM extra WHERE entity = ? AND row_id = ?',
        [entity, rowId],
      );
    } else {
      await db.customStatement(
        'UPDATE extra SET json = ? WHERE entity = ? AND row_id = ?',
        [jsonEncode(left), entity, rowId],
      );
    }
  }
}

/// The fields of the real cost a server sends (web ADR 0092), by entity type
/// and table: before schema 13 the phone kept them in `extra`.
const costFields = {
  'tasks.materialdraw': ('material_draws', ['unit_price']),
  'tasks.occurrence': ('occurrences', ['planned_labour', 'planned_material']),
};

final _amount = RegExp(r'^\d{1,10}(\.\d{1,2})?$');

/// Moves the fields of the real cost kept in `extra` to their columns
/// (schema 13), as [moveBarcodeFieldsOutOfExtra] does: their clocks are in
/// `field_clock` already, nothing is logged. A value that is neither an
/// amount (a decimal string) nor `null` stays in `extra`.
Future<void> moveCostFieldsOutOfExtra(GeneratedDatabase db) async {
  final rows = await db
      .customSelect(
        'SELECT entity, row_id, json FROM extra WHERE entity IN '
        "('tasks.materialdraw', 'tasks.occurrence')",
      )
      .get();
  for (final r in rows) {
    final entity = r.data['entity'] as String;
    final (table, fields) = costFields[entity]!;
    final Map<String, Object?> kept;
    try {
      final json = jsonDecode(r.data['json'] as String);
      if (json is! Map) continue;
      kept = json.cast<String, Object?>();
    } on FormatException {
      continue;
    }
    final moved = <String, String?>{};
    for (final field in fields) {
      if (!kept.containsKey(field)) continue;
      final value = kept[field];
      if (value == null) {
        moved[field] = null;
      } else if (value is String && _amount.hasMatch(value)) {
        moved[field] = value;
      }
    }
    if (moved.isEmpty) continue;
    final rowId = r.data['row_id'] as Uint8List;
    await db.customUpdate(
      'UPDATE $table SET ${[for (final f in moved.keys) '$f = ?'].join(', ')} '
      'WHERE id = ?',
      variables: [
        for (final v in moved.values) Variable<String>(v),
        Variable<Uint8List>(rowId),
      ],
    );
    final left = {...kept}..removeWhere((k, _) => moved.containsKey(k));
    if (left.isEmpty) {
      await db.customStatement(
        'DELETE FROM extra WHERE entity = ? AND row_id = ?',
        [entity, rowId],
      );
    } else {
      await db.customStatement(
        'UPDATE extra SET json = ? WHERE entity = ? AND row_id = ?',
        [jsonEncode(left), entity, rowId],
      );
    }
  }
}
