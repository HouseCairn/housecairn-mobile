// SPDX-License-Identifier: AGPL-3.0-only

part of 'repository.dart';

/// What the third way keeps on the phone (docs/adr/0010, "The way of the
/// phone"): the server's address and the transport's state in
/// `local_settings`, never synced, never in an export; the credential is in
/// `Store`, never here.
extension ServerSettings on Repository {
  /// The address typed, as `ServerAddress.display` gives it.
  Future<String?> serverAddress() => _setting('server_address');

  Future<void> setServerAddress(String? address) =>
      _setSetting('server_address', address);

  /// This phone's device id, in `b64`, as the server's push reads it.
  String get deviceB64 => b64(_device);

  /// The [ServerStateStore] of the transport, on `local_settings`.
  ServerStateStore get serverState => _RepositoryServerState(this);

  /// The [ServerSeenStore] of the transport, on `server_seen`.
  ServerSeenStore get serverSeen => _RepositoryServerSeen(this);

  /// The role of the signed-in account in [homeId] on the server, `null`
  /// when it is not a home of a server.
  Future<String?> serverRole(String homeId) async {
    final roles = _serverRoles ??= {
      for (final h in ServerSyncState.decode(
        await _setting('server_sync'),
      ).homes)
        h.id: h.role,
    };
    return roles[homeId];
  }

  /// A read-only member writes nothing; only an owner archives (lot 4b).
  Future<void> _checkServerRole(
    String homeId,
    String table,
    Map<String, Object?> fields,
  ) async {
    final role = await serverRole(homeId);
    if (role == null) return;
    if (role == 'read_only') throw const Refused(Refusal.readOnlyHome);
    if (table == 'homes' &&
        fields.containsKey('archived_at') &&
        role != 'owner') {
      throw const Refused(Refusal.ownersOnly);
    }
  }

  // ---------- the mark "seen by the server" (protocol section 2.10) ----------

  /// Marks [rows] (`(t, h, id)`) as seen by the server.
  Future<void> markServerSeen(Iterable<ServerRowKey> rows) async {
    await db.transaction(() async {
      for (final (type, home, id) in rows) {
        if (!tableOfEntity.containsKey(type)) continue;
        await db.customInsert(
          'INSERT OR IGNORE INTO server_seen (entity, row_id, home_id) '
          'VALUES (?, ?, ?)',
          variables: [
            Variable<String>(type),
            Variable<Uint8List>(uuidBytes(id)),
            Variable<Uint8List>(uuidBytes(home)),
          ],
        );
      }
    });
  }

  /// The rows of [homeId] marked seen by the server, as `(t, id)`.
  Future<Set<(String, String)>> serverSeenIn(String homeId) async {
    final rows = await db
        .customSelect(
          'SELECT entity, row_id FROM server_seen WHERE home_id = ?',
          variables: [Variable<Uint8List>(uuidBytes(homeId))],
        )
        .get();
    return {
      for (final r in rows)
        (
          r.data['entity'] as String,
          Uuid.unparse(r.data['row_id'] as Uint8List),
        ),
    };
  }

  // ---------- the homes of this phone sent to a server (lot 4c) ----------

  /// "Keep this phone's homes" (docs/adr/0010, "Moving from one way to
  /// another"), once the server created [homeIds] under the phone's ids:
  /// what waits in `op_log` for them is replaced by every row of them as it
  /// is now, one `put` per row with every field and the latest clock of
  /// the row, so that the server can create it in one operation (a new row
  /// needs its required fields together). The rows go parents first: a row
  /// comes after the rows of the same homes it names (an item after its
  /// room), since the server refuses a reference to a row it does not have
  /// yet (`invalid_reference`). The row of the home itself is not sent: the
  /// server made it from the same name, currency and hemisphere; an archived
  /// home is archived again after the first sync ([serverRearchive]).
  ///
  /// The example home of the guide is never among them, and the homes of a
  /// family this phone left are given back to the sync: the person chose to
  /// send them. Sending again after a cut is safe: the server takes the same
  /// row with the same clock once.
  ///
  /// The homes of [onServer] are those the access already lists (a phone
  /// back on a server it left): what waits in `op_log` for them stays as it
  /// is, each change with the clock of its field, so that a field changed
  /// on the web since is not written over by an older value of the phone;
  /// they are only given back to the sync like the others.
  Future<void> queueHomesForServer(
    Set<String> homeIds, {
    Set<String> onServer = const {},
  }) async {
    final kept = {
      for (final id in onServer)
        if (!await isExampleHome(id)) id,
    };
    final homes = {
      for (final id in homeIds)
        if (!kept.contains(id) && !await isExampleHome(id)) id,
    };
    await _rejoinedHomes({...homes, ...kept});
    if (homes.isEmpty) return;
    final rearchive = {...await serverRearchive()};
    for (final id in homes) {
      final row = await home(id);
      if (row?.archivedAt case final at?) rearchive[id] = at;
    }
    await db.transaction(() async {
      for (final id in homes) {
        await db.customStatement('DELETE FROM op_log WHERE home_id = ?', [
          uuidBytes(id),
        ]);
      }
      final rows = [
        for (final row in (await snapshot()).rows)
          if (row.type != entityOf['homes'] && homes.contains(row.home)) row,
      ];
      for (final op in _parentsFirst(rows)) {
        await db.customInsert(
          'INSERT INTO op_log (device, hlc, home_id, body) VALUES (?, ?, ?, ?)',
          variables: [
            Variable<Uint8List>(_device),
            Variable<String>(op[Op.clock]! as String),
            Variable<Uint8List>(uuidBytes(op[Op.home]! as String)),
            Variable<String>(jsonEncode(op)),
          ],
        );
      }
      await _setSetting(
        _rearchiveKey,
        rearchive.isEmpty ? null : jsonEncode(rearchive),
      );
    });
  }

  /// One operation per row of [rows], parents first, then by the clock of
  /// their creation; a row in a cycle of references goes when none is left
  /// without one (the server then refuses the reference, and the change is
  /// kept aside to send again, as any refusal).
  List<SyncOperation> _parentsFirst(List<SnapshotRow> rows) {
    final byId = {for (final r in rows) r.id: r};
    String created(SnapshotRow r) =>
        (r.fields['created_at']?[1] as String?) ??
        r.fields.values.map((v) => v[1]! as String).reduce(_min);
    final needs = <String, Set<String>>{
      for (final r in rows)
        r.id: {
          for (final MapEntry(:key, :value) in r.fields.entries)
            if (key.endsWith('_id') &&
                value[0] is String &&
                value[0] != r.id &&
                byId.containsKey(value[0]))
              value[0]! as String,
        },
    };
    final waiting = rows.toList()
      ..sort((a, b) {
        final byClock = created(a).compareTo(created(b));
        return byClock != 0 ? byClock : a.id.compareTo(b.id);
      });
    final done = <String>{};
    final out = <SyncOperation>[];
    while (waiting.isNotEmpty) {
      final next = waiting.firstWhere(
        (r) => needs[r.id]!.every(done.contains),
        orElse: () => waiting.first,
      );
      waiting.remove(next);
      done.add(next.id);
      final readOnly = serverOnlyFields[next.type] ?? const <String>{};
      final fields = {
        for (final MapEntry(:key, :value) in next.fields.entries)
          if (!readOnly.contains(key) && !_keyFields.contains(key))
            key: value[0],
      };
      if (fields.isEmpty) continue;
      out.add({
        Op.type: next.type,
        Op.home: next.home,
        Op.id: next.id,
        Op.kind: Op.put,
        Op.clock: next.fields.values.map((v) => v[1]! as String).reduce(_max),
        Op.device: b64(_device),
        Op.schema: schemaVersion,
        Op.fields: fields,
      });
    }
    return out;
  }

  static String _min(String a, String b) => a.compareTo(b) <= 0 ? a : b;
  static String _max(String a, String b) => a.compareTo(b) >= 0 ? a : b;

  static const _rearchiveKey = 'server_rearchive';

  /// The homes sent to a server that were archived on the phone, and when:
  /// the server creates a home active, with its own clock, so the phone
  /// archives them again once the first sync has given it that clock.
  Future<Map<String, int>> serverRearchive() async {
    final text = await _setting(_rearchiveKey);
    if (text == null) return const {};
    return (jsonDecode(text) as Map).cast<String, int>();
  }

  /// Archives again the homes of [serverRearchive], at the instant they had
  /// on the phone, with a clock newer than the server's creation (the first
  /// sync gave it to the phone); then forgets them. Whether a change was
  /// written, to be sent.
  Future<bool> rearchiveSentHomes() async {
    final homes = await serverRearchive();
    if (homes.isEmpty) return false;
    var written = false;
    await db.transaction(() async {
      for (final MapEntry(key: id, value: at) in homes.entries) {
        if (await home(id) == null) continue;
        await _put('homes', id, {'archived_at': at});
        written = true;
      }
      await _setSetting(_rearchiveKey, null);
    });
    return written;
  }

  /// Whether [homeId] holds nothing but itself: no row of any table of a
  /// home, deleted ones included. The first home of the first start, named
  /// and never filled (docs/adr/0022).
  Future<bool> homeIsUntouched(String homeId) async {
    final key = uuidBytes(homeId);
    for (final table in homeTables) {
      final rows = await db
          .customSelect(
            'SELECT 1 FROM $table WHERE home_id = ? LIMIT 1',
            variables: [Variable<Uint8List>(key)],
          )
          .get();
      if (rows.isNotEmpty) return false;
    }
    return true;
  }

  /// "Keep the server's homes": every home of this phone is erased, rows,
  /// clocks, files and what the sync keeps of them, after the person was
  /// offered an export and typed the confirmation. The example home of the
  /// guide stays: it never leaves the phone and is never a server's.
  Future<void> removeHomesForServer() async {
    for (final h in await homes()) {
      await _eraseHome(h.id, remember: false);
    }
    await _setSetting(_rearchiveKey, null);
  }

  /// Leaving the server: every mark goes.
  Future<void> forgetServerSeen() =>
      db.customStatement('DELETE FROM server_seen');

  /// The rule of protocol section 2.10, "Starting again after 410", for
  /// [homeId], once the server's snapshot of it is applied: [present] is
  /// every row (`(t, id)`) of that snapshot, tombstones included.
  ///
  /// 1. a row of the snapshot was merged as any change: it gets the mark;
  /// 2. a row absent from the snapshot with the mark was deleted, then
  ///    purged, on the server: it is deleted here with its clocks and what
  ///    `extra` keeps of it, its waiting changes are dropped (a long text of
  ///    them goes to the other versions), and it is listed (one notice a
  ///    row; the reports of a home, which a changed view takes from a
  ///    member, make one notice for the home);
  /// 3. a row absent without the mark never reached the server: it is kept
  ///    and sent again as a `put` of every field with its clock;
  /// 4. the changes still waiting for the rows of 1 and 3 are pushed as
  ///    usual;
  /// 5. the rows of the snapshot the phone did not have came with it.
  Future<List<SyncNotice>> reconcileAfterRestart(
    String homeId,
    Set<(String, String)> present,
  ) async {
    final notices = <SyncNotice>[];
    // The example home of the guide is never a home of the server: nothing
    // of it is dropped, marked or sent again (web ADR 0084).
    if (await isExampleHome(homeId)) return notices;
    final seen = await serverSeenIn(homeId);
    final key = uuidBytes(homeId);
    final resend = <(String, String)>{};
    var reportsDropped = false;
    final now = _now();
    await db.transaction(() async {
      for (final table in homeTables) {
        final type = entityOf[table]!;
        final rows = await db
            .customSelect(
              'SELECT id FROM $table WHERE home_id = ?',
              variables: [Variable<Uint8List>(key)],
            )
            .get();
        for (final r in rows) {
          final id = Uuid.unparse(r.data['id'] as Uint8List);
          final row = (type, id);
          if (present.contains(row)) continue;
          if (!seen.contains(row)) {
            resend.add(row);
            continue;
          }
          await _dropRow(table, type, id, homeId, now);
          if (type == entityOf['reports']) {
            // A report gone from the snapshot is most often one the server
            // no longer gives this member (a changed view): one notice for
            // all of them, below, that does not say it was deleted.
            reportsDropped = true;
            continue;
          }
          notices.add(
            SyncNotice(
              SyncNoticeKind.droppedAfterRestart,
              entity: type,
              rowId: id,
            ),
          );
        }
      }
      if (reportsDropped) {
        notices.add(
          SyncNotice(SyncNoticeKind.viewChanged, entity: entityOf['reports']),
        );
      }
      await markServerSeen([
        for (final (type, id) in present) (type, homeId, id),
      ]);
      if (resend.isEmpty) return;
      final snapshot = await this.snapshot();
      for (final row in snapshot.rows) {
        if (!resend.contains((row.type, row.id))) continue;
        final readOnly = serverOnlyFields[row.type] ?? const <String>{};
        for (final op in row.operations(schemaVersion: schemaVersion)) {
          // A field the server sets never goes back to it (web ADR 0092).
          if (op[Op.fields] case final Map<String, Object?> fields) {
            fields.removeWhere((key, _) => readOnly.contains(key));
            if (fields.isEmpty) continue;
          }
          await db.customInsert(
            'INSERT INTO op_log (device, hlc, home_id, body) '
            'VALUES (?, ?, ?, ?)',
            variables: [
              Variable<Uint8List>(_device),
              Variable<String>(op[Op.clock]! as String),
              Variable<Uint8List>(key),
              Variable<String>(jsonEncode(op)),
            ],
          );
        }
      }
    });
    return notices;
  }

  /// Rule 2: the row [id] of [table] goes, with its clocks, `extra`, mark
  /// and waiting changes; a long text of those changes is kept 30 days as
  /// an other version.
  Future<void> _dropRow(
    String table,
    String type,
    String id,
    String homeId,
    int now,
  ) async {
    final bytes = uuidBytes(id);
    final waiting = await db
        .customSelect(
          "SELECT seq, body FROM op_log WHERE json_extract(body, '\$.t') = ? "
          "AND json_extract(body, '\$.id') = ?",
          variables: [Variable<String>(type), Variable<String>(id)],
        )
        .get();
    for (final w in waiting) {
      final op = (jsonDecode(w.data['body'] as String) as Map)
          .cast<String, Object?>();
      final fields = (op[Op.fields] as Map?)?.cast<String, Object?>() ?? {};
      for (final MapEntry(:key, :value) in fields.entries) {
        if (longTextFields.contains(key) && value is String && value != '') {
          await _keepOtherVersion(
            type,
            id,
            homeId,
            key,
            value,
            _Clock(op[Op.clock]! as String, _device),
            now,
          );
        }
      }
      await db.customStatement('DELETE FROM op_log WHERE seq = ?', [
        w.data['seq'],
      ]);
    }
    for (final sql in [
      'DELETE FROM field_clock WHERE entity = ? AND row_id = ?',
      'DELETE FROM extra WHERE entity = ? AND row_id = ?',
      'DELETE FROM server_seen WHERE entity = ? AND row_id = ?',
    ]) {
      await db.customStatement(sql, [type, bytes]);
    }
    if (fileHolders.containsKey(table)) {
      await db.customStatement('DELETE FROM file_sync WHERE row_id = ?', [
        bytes,
      ]);
    }
    await db.customStatement('DELETE FROM $table WHERE id = ?', [bytes]);
    // Its local files: a photo and its thumbnail, an attachment.
    for (final name in [id, '$id.jpg', '$id.thumb.jpg']) {
      final file = File('${homeDirectory(homeId).path}/$name');
      if (file.existsSync()) file.deleteSync();
    }
  }
}

/// A row as the server names it: `(t, h, id)`.
typedef ServerRowKey = (String, String, String);

class _RepositoryServerState implements ServerStateStore {
  _RepositoryServerState(this.repository);

  final Repository repository;

  @override
  Future<String?> readServerState() => repository._setting('server_sync');

  @override
  Future<void> writeServerState(String? state) async {
    await repository._setSetting('server_sync', state);
    repository._serverRoles = null;
  }
}

class _RepositoryServerSeen implements ServerSeenStore {
  _RepositoryServerSeen(this.repository);

  final Repository repository;

  @override
  Future<void> markSeen(Iterable<ServerRowKey> rows) =>
      repository.markServerSeen(rows);
}
