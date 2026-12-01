// SPDX-License-Identifier: AGPL-3.0-only

import 'dart:io';

import 'core/clock.dart';
import 'core/secure_store.dart';
import 'data/database.dart';
import 'data/repository.dart';
import 'sync/crypto/install_mark_io.dart';

/// What the app opens of the phone before anything runs: the database, the
/// repository over it, the secure store and the mark of this install. The
/// app in the foreground ([main]) and the background task of the sync open
/// the same.
class Phone {
  const Phone(this.repository, this.secrets, this.installMark);

  final Repository repository;
  final SecureStore secrets;
  final FileInstallMark installMark;
}

/// Opens (or creates and migrates) the database of the phone, then the
/// repository over it.
Future<Phone> openPhone() async {
  final db = AppDatabase.onPhone();
  await db.open();
  // The files of the homes live next to the database, in the app's private
  // directory, which SQLite names (no other package needed for it).
  final list = await db.customSelect('PRAGMA database_list').get();
  final path = list.first.data['file'] as String;
  final repository = Repository(
    db,
    clock: const SystemClock(),
    files: File(path).parent,
  );
  // The secure store holds a copy of the device id that no backup carries:
  // a database restored from a backup gets a new one (lot 4b).
  final secrets = SecureStore();
  await repository.open(secrets: secrets);
  return Phone(
    repository,
    secrets,
    // The mark of this install, next to the database: the keys of the
    // family in the secure store are this install's only with it (lot 6e3).
    FileInstallMark(File('${File(path).parent.path}/install_mark')),
  );
}
