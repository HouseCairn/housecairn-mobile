// SPDX-License-Identifier: AGPL-3.0-only

import '../../data/repository.dart';
import 'push_wake.dart';

/// [PushStore] in `local_settings` (`family_push`), under the entry token
/// of the family (docs/adr/0018, `Repository.holdsFamilyEntry`).
class RepositoryPushStore implements PushStore {
  const RepositoryPushStore(this.repository);

  final Repository repository;

  @override
  Future<PushRecord?> pushRecord() async =>
      PushRecord.decode(await repository.pushRecordText());

  @override
  Future<bool> setPushRecord(PushRecord? record, {String? entry}) =>
      repository.setPushRecordText(record?.encode(), entry: entry);

  @override
  Future<bool> holdsFamilyEntry(String entry) =>
      repository.holdsFamilyEntry(entry);
}
