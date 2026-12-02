// SPDX-License-Identifier: AGPL-3.0-only

part of 'repository.dart';

/// A member of the family (`family.member`, docs/spec.md "Members and
/// assignment"): a display name and a colour, family-wide, with no home.
/// Its row lives in `extra`, as every `family.*` row has since schema 6
/// (docs/adr/0002-local-storage-and-migrations.md).
class FamilyMember {
  const FamilyMember({required this.id, required this.name, this.colour});

  final String id;
  final String name;
  final String? colour;
}

/// Members and assignment (lot 5b2b): the members read from `extra`, and
/// the assignee of a task, a column of `tasks` since schema 14.
extension MemberRepository on Repository {
  /// The members of the family not deleted, by name. Empty without a
  /// family: assignment is then hidden. In a family, the members of a
  /// family this phone left ([leftFamilyRows]) are not of this one: they stay
  /// in the database and come back with their family, as soon as it gives
  /// them back. Alone, nothing is left out (the member of this phone stays).
  Future<List<FamilyMember>> members() async {
    final left = await familySpace() == null
        ? const <String>{}
        : await leftFamilyRows();
    final rows = await db
        .customSelect(
          "SELECT row_id, json FROM extra WHERE entity = 'family.member'",
        )
        .get();
    final found = <FamilyMember>[];
    for (final r in rows) {
      final Object? json;
      try {
        json = jsonDecode(r.data['json'] as String);
      } on FormatException {
        continue;
      }
      if (json is! Map) continue;
      final id = Uuid.unparse(r.data['row_id'] as Uint8List);
      if (left.contains(SyncRepository._rowKey('family.member', id))) continue;
      if (json['deleted_at'] != null) continue;
      final name = json['name'];
      if (name is! String || name.trim().isEmpty) continue;
      final colour = json['colour'];
      found.add(
        FamilyMember(
          id: id,
          name: name,
          colour: colour is String ? colour : null,
        ),
      );
    }
    found.sort((a, b) {
      final byName = a.name.toLowerCase().compareTo(b.name.toLowerCase());
      return byName != 0 ? byName : a.id.compareTo(b.id);
    });
    return found;
  }

  /// The longest name of a member, in characters.
  static const memberNameMax = 60;

  /// Adds the member [name] to the family and returns its id (lot 5b2e,
  /// "Who are you?"): a `family.member` row, family-wide and with no home,
  /// kept in `extra` as every `family.*` row, its field clocked and written
  /// in `op_log` as any change of this phone, so that the other phones of
  /// the family get it. An empty name is refused, and one longer than
  /// [memberNameMax].
  Future<String> addMember(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) throw const Refused(Refusal.titleRequired);
    if (trimmed.runes.length > memberNameMax) {
      throw const Refused(Refusal.tooLong);
    }
    final id = newId();
    const type = 'family.member';
    await db.transaction(() async {
      _localWrites.add(null);
      final hlc = Hlc.format(_hlc.next());
      await _mergeExtra(type, id, null, {'name': trimmed});
      await db.customInsert(
        'INSERT INTO field_clock (entity, row_id, field, hlc, device) '
        'VALUES (?, ?, ?, ?, ?) ON CONFLICT (entity, row_id, field) '
        'DO UPDATE SET hlc = excluded.hlc, device = excluded.device',
        variables: [
          const Variable<String>(type),
          Variable<Uint8List>(uuidBytes(id)),
          const Variable<String>('name'),
          Variable<String>(hlc),
          Variable<Uint8List>(_device),
        ],
      );
      await db.customInsert(
        'INSERT INTO op_log (device, hlc, home_id, body) VALUES (?, ?, ?, ?)',
        variables: [
          Variable<Uint8List>(_device),
          Variable<String>(hlc),
          const Variable<Uint8List>(null),
          Variable<String>(
            jsonEncode({
              Op.type: type,
              Op.id: id,
              Op.kind: Op.put,
              Op.clock: hlc,
              Op.device: b64(_device),
              Op.schema: schemaVersion,
              Op.fields: {'name': trimmed},
            }),
          ),
        ],
      );
    });
    return id;
  }

  /// The key of `local_settings` of the member of this phone.
  static const _ownMemberKey = 'own_member';

  /// The `family.member` of this phone (the `member` of its device in the
  /// membership log) when this phone joins a space, else the one the person
  /// chose on "Who are you?" (lot 5b2e). Kept on this phone, never synced.
  ///
  /// The member is bound to the family [space] it was chosen in (`b64`; by
  /// default the space this phone is in, `null` when alone): it stands for
  /// that family only. A member chosen alone is bound to the first family
  /// entered after ([bindOwnMember]).
  Future<void> setOwnMember(String? memberId, {String? space}) async {
    await _setSetting(_ownMemberKey, memberId);
    await _setSetting(
      _ownMemberSpaceKey,
      memberId == null ? null : space ?? await familySpace(),
    );
  }

  /// The key of `local_settings` of the family space [setOwnMember] bound
  /// the member of this phone to.
  static const _ownMemberSpaceKey = 'own_member_space';

  /// This phone enters the family [space]: a member chosen in another
  /// family no longer stands for this phone, and "Who are you?" is asked
  /// again ([ownMember] is `null`); one chosen alone is bound to [space];
  /// one of [space] (the phone back in its family) is kept.
  Future<void> bindOwnMember(String space) async {
    if (await _setting(_ownMemberKey) == null) return;
    final bound = await _setting(_ownMemberSpaceKey);
    if (bound == null) {
      await _setSetting(_ownMemberSpaceKey, space);
    } else if (bound != space) {
      await setOwnMember(null);
    }
  }

  /// The member of this phone, or `null` without a family or when that
  /// member is not one of [members] (not arrived yet, or deleted), or when
  /// it was chosen in another family than the one this phone is in. A done
  /// occurrence names it in `completed_by_id` (schema 14); a skip does not.
  Future<String?> ownMember() async {
    final id = await _setting(_ownMemberKey);
    if (id == null) return null;
    final bound = await _setting(_ownMemberSpaceKey);
    final space = await familySpace();
    if (bound != null && space != null && bound != space) return null;
    return (await members()).any((m) => m.id == id) ? id : null;
  }

  /// The member [taskId] is assigned to, or `null` for nobody. A member
  /// that is not there, or deleted, reads as nobody.
  Future<FamilyMember?> assigneeOf(String taskId) async {
    final row = await db
        .customSelect(
          'SELECT assignee_id FROM tasks WHERE id = ?',
          variables: [Variable<Uint8List>(uuidBytes(taskId))],
        )
        .getSingleOrNull();
    if (row == null) throw const Refused(Refusal.notFound);
    final id = row.data['assignee_id'] as Uint8List?;
    if (id == null) return null;
    final member = Uuid.unparse(id);
    for (final m in await members()) {
      if (m.id == member) return m;
    }
    return null;
  }

  /// Assigns [taskId] to [memberId], or to nobody when `null`: one field of
  /// the task, synced as any other (`assignee_id`). A member that is not
  /// one of [members] is refused.
  Future<void> assignTask(String taskId, String? memberId) async {
    final task = await db
        .customSelect(
          'SELECT home_id FROM tasks WHERE id = ?',
          variables: [Variable<Uint8List>(uuidBytes(taskId))],
        )
        .getSingleOrNull();
    if (task == null) throw const Refused(Refusal.notFound);
    if (memberId != null && !(await members()).any((m) => m.id == memberId)) {
      throw const Refused(Refusal.notFound);
    }
    await db.transaction(
      () => _put('tasks', taskId, {'assignee_id': memberId}),
    );
  }
}
