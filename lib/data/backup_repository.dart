// SPDX-License-Identifier: AGPL-3.0-only

part of 'repository.dart';

/// The plaintext of a backup file (docs/protocol.md section 5), read and
/// checked by [BackupContents.read] before anything is written: the
/// manifest, the rows by app, and the files by blob id.
class BackupContents {
  const BackupContents._({
    required this.manifest,
    required this.rows,
    required this.files,
  });

  /// `format` of the manifest.
  static const format = 'housecairn-mobile-backup';

  /// `version` of the manifest.
  static const version = 1;

  /// The most entries a file may hold, and the most bytes of one entry: a
  /// file of a row is at most 20 MiB (section 2.9), the rows of one app at
  /// most 64 MiB. A backup above these is refused before any entry is read.
  static const maxEntries = 100000;
  static const maxFileBytes = 20 * 1024 * 1024;
  static const maxDataBytes = 64 * 1024 * 1024;

  /// The most bytes of all the entries together, once decompressed.
  static const maxTotalBytes = 2 * 1024 * 1024 * 1024;

  static int _limitOf(String name) =>
      name == 'manifest.json' || _dataName.hasMatch(name)
      ? maxDataBytes
      : _fileName.hasMatch(name)
      ? maxFileBytes
      : throw FormatRejected('backup entry $name');

  static final _dataName = RegExp(r'^data/[a-z_]{1,32}\.json$');
  static final _fileName = RegExp(r'^files/[0-9A-Za-z_-]{1,64}$');

  final Map<String, Object?> manifest;

  /// The schema of the database the file was made from (`schema` of the
  /// manifest). A file of a schema above the app's is refused on import
  /// with [BackupTooNew].
  int get schema => manifest['schema']! as int;

  final List<SnapshotRow> rows;
  final Map<String, Uint8List> files;

  /// The homes of the file, as the manifest lists them: id, name and whether
  /// it is archived.
  List<({String id, String name, bool archived})> get homes => [
    for (final h in (manifest['homes']! as List).cast<Map<String, Object?>>())
      (
        id: h['id']! as String,
        name: h['name']! as String,
        archived: h['archived']! as bool,
      ),
  ];

  /// Reads [zip], the plaintext of a backup file: every entry is named as
  /// section 5 says, of the size and SHA-256 its manifest gives, none
  /// missing and none more; each row is of the snapshot's form. Throws
  /// [FormatRejected] otherwise. Reads only: nothing is written.
  static BackupContents read(Uint8List zip) {
    final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(zip, verify: true);
    } on Object {
      throw const FormatRejected('backup is not a ZIP');
    }
    if (archive.length > maxEntries) {
      throw const FormatRejected('backup has too many entries');
    }
    // Every size is checked before any entry is decompressed: the size
    // each entry declares, one by one and all together; then the bytes
    // actually inflated, which stop at the size declared whatever the
    // compressed data holds.
    var declared = 0;
    for (final entry in archive) {
      if (!entry.isFile) continue;
      final limit = _limitOf(entry.name);
      if (entry.size < 0 || entry.size > limit) {
        throw FormatRejected('backup entry ${entry.name} size');
      }
      declared += entry.size;
      if (declared > maxTotalBytes) {
        throw const FormatRejected('backup is too large');
      }
    }
    final entries = <String, Uint8List>{};
    for (final entry in archive) {
      final name = entry.name;
      if (!entry.isFile) continue;
      if (entries.containsKey(name)) {
        throw FormatRejected('backup entry $name twice');
      }
      // Inflated up to the size declared, checked above, and no further.
      final out = _CappedOutput(entry.size);
      try {
        entry.writeContent(out);
      } on _TooLarge {
        throw FormatRejected('backup entry $name size');
      } on Object {
        throw FormatRejected('backup entry $name unreadable');
      }
      final bytes = Uint8List.fromList(out.getBytes());
      if (bytes.length != entry.size) {
        throw FormatRejected('backup entry $name size');
      }
      entries[name] = bytes;
    }
    final manifestBytes = entries.remove('manifest.json');
    if (manifestBytes == null) throw const FormatRejected('backup manifest');
    final manifest = _json(manifestBytes, 'manifest.json');
    if (manifest is! Map<String, Object?> ||
        manifest['format'] != format ||
        manifest['version'] != version ||
        manifest['schema'] is! int ||
        (manifest['schema']! as int) < 1 ||
        manifest['homes'] is! List ||
        manifest['entries'] is! Map) {
      throw const FormatRejected('backup manifest');
    }
    for (final h in manifest['homes']! as List) {
      if (h is! Map ||
          h['id'] is! String ||
          h['name'] is! String ||
          h['archived'] is! bool) {
        throw const FormatRejected('backup manifest homes');
      }
    }
    final listed = (manifest['entries']! as Map).cast<String, Object?>();
    if (listed.length != entries.length ||
        !listed.keys.every(entries.containsKey)) {
      throw const FormatRejected('backup entries do not match the manifest');
    }
    for (final MapEntry(key: name, value: bytes) in entries.entries) {
      final want = listed[name];
      if (want is! Map ||
          want['size'] != bytes.length ||
          want['sha256'] != sha256Hex(bytes)) {
        throw FormatRejected('backup entry $name does not match');
      }
    }
    final rows = <SnapshotRow>[];
    final files = <String, Uint8List>{};
    for (final MapEntry(key: name, value: bytes) in entries.entries) {
      if (name.startsWith('files/')) {
        files[name.substring('files/'.length)] = bytes;
        continue;
      }
      final list = _json(bytes, name);
      if (list is! List) throw FormatRejected('backup entry $name');
      for (final row in list) {
        rows.add(_row(row, name));
      }
    }
    return BackupContents._(manifest: manifest, rows: rows, files: files);
  }

  /// Opens the backup file [bytes] with [passphrase] and reads it: a wrong
  /// passphrase throws [WrongPassphrase], a file cut or changed anywhere
  /// throws [FormatRejected]. Nothing is written; the import comes after.
  static BackupContents open(
    Crypto crypto,
    Uint8List bytes, {
    required String passphrase,
    required ({int ops, int mem}) maxLimits,
  }) => read(
    Backup.open(
      crypto,
      bytes,
      passphrase: passphrase,
      maxOps: maxLimits.ops,
      maxMem: maxLimits.mem,
    ),
  );

  /// The backup file of [plaintext] under [passphrase], with [limits]
  /// (libsodium's `MODERATE` in the app).
  static Uint8List seal(
    Crypto crypto,
    Uint8List plaintext, {
    required String passphrase,
    required ({int ops, int mem}) limits,
  }) => Backup.encode(
    crypto,
    passphrase: passphrase,
    plaintext: plaintext,
    opsLimit: limits.ops,
    memLimit: limits.mem,
  );

  static Object? _json(Uint8List bytes, String name) {
    try {
      return jsonDecode(utf8.decode(bytes));
    } on FormatException {
      throw FormatRejected('backup entry $name is not JSON');
    }
  }

  static final _hlc = RegExp(r'^[0-9a-f]{16}$');

  static SnapshotRow _row(Object? row, String name) {
    if (row is! Map ||
        row['t'] is! String ||
        row['id'] is! String ||
        (row['h'] != null && row['h'] is! String) ||
        row['f'] is! Map) {
      throw FormatRejected('backup row in $name');
    }
    // The id and the home are checked whatever the fields, a row without a
    // field included; the device of each clock is checked with its field.
    try {
      uuidBytes(row['id']! as String);
      if (row['h'] case final String h) uuidBytes(h);
    } on Object {
      throw FormatRejected('backup row in $name');
    }
    final fields = <String, List<Object?>>{};
    for (final MapEntry(:key, :value) in (row['f']! as Map).entries) {
      if (key is! String ||
          value is! List ||
          value.length != 3 ||
          value[1] is! String ||
          !_hlc.hasMatch(value[1] as String) ||
          value[2] is! String) {
        throw FormatRejected('backup field in $name');
      }
      try {
        unb64(value[2] as String);
      } on Object {
        throw FormatRejected('backup field in $name');
      }
      fields[key] = List<Object?>.of(value);
    }
    return SnapshotRow(
      type: row['t']! as String,
      home: row['h'] as String?,
      id: row['id']! as String,
      fields: fields,
    );
  }
}

/// Thrown by [_CappedOutput] when an entry inflates past its limit.
class _TooLarge implements Exception {
  const _TooLarge();
}

/// The bytes of one entry as they are inflated, refused with [_TooLarge]
/// as soon as they pass [cap]: a ZIP whose header understates a size
/// cannot make the phone inflate more than the limit.
class _CappedOutput extends OutputMemoryStream {
  _CappedOutput(this.cap) : super(size: min(cap, 1 << 16));

  final int cap;

  void _room(int more) {
    if (length + more > cap) throw const _TooLarge();
  }

  @override
  void reserve(int total) => super.reserve(min(total, cap));

  @override
  void writeByte(int value) {
    _room(1);
    super.writeByte(value);
  }

  @override
  void writeBytes(List<int> bytes, {int? length}) {
    _room(length ?? bytes.length);
    super.writeBytes(bytes, length: length);
  }

  @override
  void writeStream(InputStream stream) {
    _room(stream.length);
    super.writeStream(stream);
  }

  @override
  void writeBackReference(int distance, int count) {
    _room(count);
    super.writeBackReference(distance, count);
  }
}

/// An import refused because the file was made by a newer version of the
/// app, from a database of a later [schema] than this one's: the app is to
/// be updated first. Nothing was written.
class BackupTooNew implements Exception {
  const BackupTooNew(this.schema);

  final int schema;

  @override
  String toString() => 'BackupTooNew($schema)';
}

/// A restore refused because this phone holds (or purged) [homes] of the
/// file: nothing was written; each may be imported as a copy.
class HomesAlreadyHere implements Exception {
  const HomesAlreadyHere(this.homes);

  final List<String> homes;

  @override
  String toString() => 'HomesAlreadyHere(${homes.length})';
}

/// The references to a member of the family, who is no row of a home: a
/// copy keeps them as they are.
const _memberReferences = {'assignee_id', 'completed_by_id'};

/// The encrypted export and its import (docs/protocol.md section 5, lot
/// 5b2c): every home of this phone, its rows with their clocks, tombstones
/// included, the `family.*` rows, and the file of each row that holds one.
/// The example home of the guide is never in it (web ADR 0084), nor what
/// stays on this phone only (labels, ticks of the guide, settings, the
/// state of a server).
extension BackupRepository on Repository {
  /// The ZIP of section 5, the plaintext that `Backup.encode` encrypts.
  /// [appVersion] and the instant of the clock go in the manifest.
  Future<Uint8List> exportPlaintext({required String appVersion}) async {
    final snap = await snapshot();
    final byApp = <String, List<Map<String, Object?>>>{};
    for (final row in snap.rows) {
      (byApp[row.type.split('.').first] ??= []).add(row.toJson());
    }
    final files = <String, Uint8List>{};
    for (final row in snap.rows) {
      final table = tableOfEntity[row.type];
      final column = fileHolders[table];
      final home = row.home;
      if (column == null || home == null) continue;
      final text = row.fields[column]?[0];
      if (text is! String) continue;
      final ref = FileReference.parse(text, rowId: row.id);
      if (ref == null ||
          !BackupContents._fileName.hasMatch('files/${ref.file}')) {
        continue;
      }
      final file = fileOfRow(table!, home, row.id);
      if (file.existsSync()) files[ref.file] = file.readAsBytesSync();
    }
    final entries = <String, Uint8List>{
      for (final app in byApp.keys.toList()..sort())
        'data/$app.json': Uint8List.fromList(
          utf8.encode(jsonEncode(byApp[app])),
        ),
      for (final id in files.keys.toList()..sort()) 'files/$id': files[id]!,
    };
    final homes =
        await (db.select(db.homes)
              ..where((h) => h.isExample.equals(false))
              ..orderBy([(h) => OrderingTerm.asc(h.name)]))
            .get();
    final manifest = {
      'format': BackupContents.format,
      'version': BackupContents.version,
      'app_version': appVersion,
      'date': clock.now().toUtc().toIso8601String(),
      'schema': snap.schemaVersion,
      'homes': [
        for (final h in homes)
          {'id': h.id, 'name': h.name, 'archived': h.archivedAt != null},
      ],
      'entries': {
        for (final MapEntry(key: name, value: bytes) in entries.entries)
          name: {'size': bytes.length, 'sha256': sha256Hex(bytes)},
      },
    };
    final archive = Archive();
    archive.addFile(
      ArchiveFile.bytes(
        'manifest.json',
        Uint8List.fromList(utf8.encode(jsonEncode(manifest))),
      ),
    );
    for (final MapEntry(key: name, value: bytes) in entries.entries) {
      archive.addFile(ArchiveFile.bytes(name, bytes));
    }
    return Uint8List.fromList(ZipEncoder().encode(archive));
  }

  /// Throws [BackupTooNew] when [contents] was made from a database of a
  /// later schema than this one: this version could read its rows wrongly,
  /// so neither a restore nor a copy is made.
  void checkBackupSchema(BackupContents contents) {
    if (contents.schema > schemaVersion) throw BackupTooNew(contents.schema);
  }

  /// Writes the encrypted export [bytes] as [name] in the app's private
  /// files, for the share sheet to take ([removeExportFile] after). Any
  /// export left by an earlier run is removed first: one at most is there.
  String writeExportFile(Uint8List bytes, String name) {
    final directory = Directory('${files.path}/export');
    if (directory.existsSync()) directory.deleteSync(recursive: true);
    directory.createSync(recursive: true);
    final file = File('${directory.path}/$name')
      ..writeAsBytesSync(bytes, flush: true);
    return file.path;
  }

  void removeExportFile(String path) {
    final file = File(path);
    if (file.existsSync()) file.deleteSync();
  }

  /// Restores [contents] on this phone, as it was on the phone the export
  /// came from: every row with the clocks of the file, tombstones and
  /// `family.*` rows included, applied by the field rules of sync, and the
  /// file of each row. Refused with [HomesAlreadyHere], before anything is
  /// written, when this phone holds or purged a home of the file: that home
  /// is imported as a copy ([importHomeAsCopy]). One transaction: a failure
  /// leaves the database as it was, and the files it wrote are removed.
  Future<void> restoreBackup(BackupContents contents) async {
    checkBackupSchema(contents);
    // Nothing of this phone is overwritten: a home of the file that this
    // phone holds (or purged) is refused, and imported as a copy instead.
    final present = <String>[];
    final homeIds = {
      for (final row in contents.rows)
        if (row.home != null) row.home!,
    };
    for (final home in homeIds.toList()..sort()) {
      final key = uuidBytes(home);
      final found = await db
          .customSelect(
            'SELECT 1 FROM homes WHERE id = ? UNION ALL '
            'SELECT 1 FROM purged_homes WHERE home_id = ?',
            variables: [Variable<Uint8List>(key), Variable<Uint8List>(key)],
          )
          .get();
      if (found.isNotEmpty) present.add(home);
    }
    if (present.isNotEmpty) throw HomesAlreadyHere(present);
    final ops = SyncSnapshot(
      schemaVersion: schemaVersion,
      rows: contents.rows,
    ).operations();
    final written = <File>[];
    try {
      for (final row in contents.rows) {
        _writeFileOf(row, row.home, row.id, contents, written);
      }
      await applyOperations(ops);
    } on Object {
      for (final f in written) {
        if (f.existsSync()) f.deleteSync();
      }
      rethrow;
    }
  }

  /// Adds the home [homeId] of [contents] as a copy: a new home, named
  /// [name] (the file's name by default), whose rows are those of the file
  /// with new ids, written as changes of this phone next to the existing
  /// homes; nothing of this phone is changed. Deleted rows and fields this
  /// version does not hold in a column are left out. The deterministic ids
  /// (docs/adr/0003-sync-protocol.md) are made again from the new ids, and
  /// every file gets a new id. Returns the id of the new home. One
  /// transaction, as [restoreBackup].
  Future<String> importHomeAsCopy(
    BackupContents contents,
    String homeId, {
    String? name,
  }) async {
    checkBackupSchema(contents);
    final rows = [
      for (final row in contents.rows)
        if ((row.home == homeId) &&
            tableOfEntity.containsKey(row.type) &&
            row.fields['deleted_at']?[0] == null)
          row,
    ];
    if (!rows.any((r) => r.type == 'homes.home' && r.id == homeId)) {
      throw const Refused(Refusal.notFound);
    }
    // A live row of the file may name a row that was deleted (a room of an
    // article, after the room went): that id has no copy. A reference that
    // may be empty becomes null; a row whose required reference has no copy
    // is left out, and so are the rows that require it in turn. No id of the
    // home of the file is written into the copy.
    final kept = {for (final r in rows) r.id};
    for (var changed = true; changed;) {
      changed = false;
      for (final r in rows) {
        if (r.type == 'homes.home' || !kept.contains(r.id)) continue;
        final columns = _columns(tableOfEntity[r.type]!);
        for (final MapEntry(key: field, value: cell) in r.fields.entries) {
          final column = columns[field];
          final value = cell[0];
          if (column == null ||
              column.type != DriftSqlType.blob ||
              column.$nullable ||
              _keyFields.contains(field) ||
              value is! String ||
              kept.contains(value)) {
            continue;
          }
          kept.remove(r.id);
          changed = true;
          break;
        }
      }
    }
    rows.retainWhere((r) => kept.contains(r.id));
    final newHome = newId();
    final ids = _copyIds(rows, homeId, newHome);
    // A member of the family (`assignee_id`, `completed_by_id`) is not a
    // row of the home: it keeps its id. Any other reference is mapped, or
    // null when the row it names is not in the copy.
    String? mapped(String field, Object? value) => value is! String
        ? null
        : _memberReferences.contains(field)
        ? value
        : kept.contains(value)
        ? ids[value]
        : null;
    final written = <File>[];
    try {
      await db.transaction(() async {
        // Parents before children, so that a check on read finds them.
        final order = ['homes', ...homeTables.reversed];
        rows.sort(
          (a, b) => order
              .indexOf(tableOfEntity[a.type]!)
              .compareTo(order.indexOf(tableOfEntity[b.type]!)),
        );
        for (final row in rows) {
          final table = tableOfEntity[row.type]!;
          final columns = _columns(table);
          final id = ids[row.id]!;
          final fields = <String, Object?>{};
          for (final MapEntry(key: field, value: cell) in row.fields.entries) {
            final column = columns[field];
            if (column == null ||
                _keyFields.contains(field) ||
                const {
                  'created_at',
                  'deleted_at',
                  'is_example',
                }.contains(field)) {
              continue;
            }
            var value = cell[0];
            if (value == null) {
              fields[field] = null;
            } else if (column.type == DriftSqlType.blob) {
              fields[field] = mapped(field, value);
            } else if (instantFields.contains(field)) {
              fields[field] = Hlc.parse(value as String) >> 16;
            } else if (fileHolders[table] == field && value is String) {
              final ref = FileReference.parse(value, rowId: row.id);
              final bytes = ref == null ? null : contents.files[ref.file];
              if (ref == null) {
                fields[field] = value;
              } else {
                final copy = FileReference(
                  file: newId(),
                  sha256: bytes == null ? ref.sha256 : sha256Hex(bytes),
                  size: bytes?.length ?? ref.size,
                  type: ref.type,
                  width: ref.width,
                  height: ref.height,
                );
                fields[field] = copy.encode();
                _writeBytes(table, newHome, id, bytes, written);
              }
            } else {
              fields[field] = value;
            }
          }
          if (table == 'homes') {
            fields['name'] = name ?? fields['name'];
            await _put(table, id, fields, create: true);
            continue;
          }
          // A required column the file left empty takes its zero value.
          for (final column in columns.values) {
            if (!column.$nullable &&
                column.defaultValue == null &&
                column.clientDefault == null &&
                !fields.containsKey(column.$name) &&
                !{
                  'id',
                  'home_id',
                  'created_at',
                  'updated_at',
                }.contains(column.$name)) {
              fields[column.$name] = column.type == DriftSqlType.blob
                  ? null
                  : SyncRepository._zero(column);
            }
          }
          await _put(table, id, fields, homeId: newHome, create: true);
        }
      });
    } on Object {
      for (final f in written) {
        if (f.existsSync()) f.deleteSync();
      }
      final directory = homeDirectory(newHome);
      if (directory.existsSync()) directory.deleteSync(recursive: true);
      rethrow;
    }
    return newHome;
  }

  /// The new id of each row of a copy: random, but the deterministic ids
  /// made again from the new ids, so that the next change of the same pair
  /// finds the row (a material of a task, a room of an article, an
  /// envelope of a year, the occurrence that follows another).
  Map<String, String> _copyIds(
    List<SnapshotRow> rows,
    String oldHome,
    String newHome,
  ) {
    String? field(SnapshotRow r, String name) => r.fields[name]?[0] as String?;
    // The formula of each kind of deterministic id, given a mapping.
    String? derived(SnapshotRow r, String home, String? Function(String?) m) {
      String? v5(String name) => Repository._uuid.v5(home, name);
      String? pair(String prefix, String a, String b) {
        final x = m(field(r, a));
        final y = m(field(r, b));
        return x == null || y == null ? null : v5('$prefix:$x:$y');
      }

      switch (r.type) {
        case 'tasks.taskmaterial':
          return pair('material', 'task_id', 'article_id');
        case 'tasks.materialdraw':
          return pair('draw', 'occurrence_id', 'article_id');
        case 'stock.article_rooms':
          return pair('stock.article_rooms', 'article_id', 'room_id');
        case 'stock.article_compatible_items':
          return pair(
            'stock.article_compatible_items',
            'article_id',
            'item_id',
          );
        case 'projects.project_rooms':
          return pair('projects.project_rooms', 'project_id', 'room_id');
        case 'projects.projecttask':
          final t = m(field(r, 'task_id'));
          return t == null ? null : v5('projects.projecttask:$t');
        case 'projects.annualenvelope':
          final year = r.fields['year']?[0];
          return year is int && year >= 0 && year <= 9999
              ? envelopeIdOf(home, year)
              : null;
        case 'tasks.occurrence':
          final f = m(field(r, 'follows'));
          return f == null ? null : v5('next:$f');
      }
      return null;
    }

    final ids = <String, String>{oldHome: newHome};
    final deterministic = <SnapshotRow>[];
    for (final r in rows) {
      if (r.id == oldHome) continue;
      if (derived(r, oldHome, (v) => v) == r.id) {
        deterministic.add(r);
      } else {
        ids[r.id] = newId();
      }
    }
    // A chain of occurrences is made again one link after the other.
    var left = deterministic;
    while (left.isNotEmpty) {
      final next = <SnapshotRow>[];
      for (final r in left) {
        var waiting = false;
        final id = derived(r, newHome, (v) {
          if (v == null) return null;
          final known = ids[v];
          if (known != null) return known;
          if (left.any((o) => o.id == v)) waiting = true;
          return v;
        });
        if (waiting) {
          next.add(r);
        } else {
          ids[r.id] = id ?? newId();
        }
      }
      if (next.length == left.length) {
        for (final r in next) {
          ids[r.id] = newId();
        }
        break;
      }
      left = next;
    }
    return ids;
  }

  void _writeFileOf(
    SnapshotRow row,
    String? home,
    String id,
    BackupContents contents,
    List<File> written,
  ) {
    final table = tableOfEntity[row.type];
    final column = fileHolders[table];
    if (column == null || home == null) return;
    final text = row.fields[column]?[0];
    if (text is! String) return;
    final ref = FileReference.parse(text, rowId: row.id);
    if (ref == null) return;
    _writeBytes(table!, home, id, contents.files[ref.file], written);
  }

  void _writeBytes(
    String table,
    String home,
    String id,
    Uint8List? bytes,
    List<File> written,
  ) {
    if (bytes == null) return;
    final file = fileOfRow(table, home, id);
    if (file.existsSync()) return;
    file.parent.createSync(recursive: true);
    file.writeAsBytesSync(bytes, flush: true);
    written.add(file);
    if (table == 'photos') {
      final thumb = thumbnailOfRow(home, id);
      if (!thumb.existsSync()) {
        final small = makeThumbnail(bytes);
        if (small != null) {
          thumb.writeAsBytesSync(small, flush: true);
          written.add(thumb);
        }
      }
    }
  }
}
