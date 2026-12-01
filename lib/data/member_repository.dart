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
  /// family: assignment is then hidden.
  Future<List<FamilyMember>> members() async {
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
      if (json['deleted_at'] != null) continue;
      final name = json['name'];
      if (name is! String || name.trim().isEmpty) continue;
      final colour = json['colour'];
      found.add(
        FamilyMember(
          id: Uuid.unparse(r.data['row_id'] as Uint8List),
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

  /// The key of `local_settings` of the member of this phone.
  static const _ownMemberKey = 'own_member';

  /// The `family.member` of this phone (the `member` of its device in the
  /// membership log), set by the family flow when this phone joins or
  /// starts a space. Kept on this phone, never synced.
  Future<void> setOwnMember(String? memberId) =>
      _setSetting(_ownMemberKey, memberId);

  /// The member of this phone, or `null` without a family or when that
  /// member is not one of [members] (not arrived yet, or deleted). A done
  /// occurrence names it in `completed_by_id` (schema 14); a skip does not.
  Future<String?> ownMember() async {
    final id = await _setting(_ownMemberKey);
    if (id == null) return null;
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
