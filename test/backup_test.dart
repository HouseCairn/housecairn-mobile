// SPDX-License-Identifier: AGPL-3.0-only

// The encrypted export and its import (lot 5b2c, docs/protocol.md section 5,
// docs/plan.md lot 5 "Acceptance"): two homes exported, imported into a new
// install with the same rows and files; one home imported as a copy next to
// the existing ones; a wrong passphrase, a cut file and a changed byte
// refused with the database as it was.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:drift/drift.dart' show Variable;
import 'package:flutter_test/flutter_test.dart';
import 'package:housecairn_mobile/core/sodium_crypto.dart';
import 'package:housecairn_mobile/data/repository.dart';
import 'package:housecairn_mobile/data/tables.dart';
import 'package:housecairn_mobile/domain/file_reference.dart';
import 'package:housecairn_mobile/sync/crypto/backup.dart';
import 'package:housecairn_mobile/sync/crypto/wire.dart';
import 'package:unorm_dart/unorm_dart.dart' as unorm;
import 'package:uuid/uuid.dart';

import 'support/fixture.dart';

/// Argon2id limits low enough for tests; the app writes `MODERATE`.
const fast = (ops: 1, mem: 8 * 1024 * 1024);

const passphrase = 'été au chalet, quatre mots';

/// Every row of every home table and every clock, and the files of [homes]
/// by name (thumbnails left out: each phone makes its own), as text.
Future<String> dumpAll(Repository repo, List<String> homes) async {
  final out = StringBuffer();
  for (final home in homes) {
    out.writeln(
      utf8
          .decode(await dumpHome(repo, home))
          .replaceAll(repo.homeDirectory(home).path, '<dir>'),
    );
  }
  return out
      .toString()
      .split('\n')
      .where((l) => !l.contains('.thumb.jpg'))
      .join('\n');
}

Future<int> count(
  Repository repo,
  String sql, [
  List<Object?> args = const [],
]) async =>
    (await repo.db
                .customSelect(
                  sql,
                  variables: [for (final a in args) Variable<Object>(a)],
                )
                .getSingle())
            .data
            .values
            .first!
        as int;

void main() {
  final crypto = SodiumCrypto();
  late Repository source;
  late TwoHomes homes;
  late String photoId;
  late FileReference photoRef;
  final photoBytes = Uint8List.fromList([0xff, 0xd8, 0xff, 1, 2, 3, 4, 5]);

  setUp(() async {
    source = await openRepository();
    addTearDown(source.db.close);
    homes = await TwoHomes.create(source);
    final room = (await source.rooms(homes.main)).first.id;
    photoRef = FileReference.fresh(photoBytes, type: 'image/jpeg');
    photoId = await source.createPhotoRow(
      homes.main,
      roomId: room,
      image: photoRef.encode(),
    );
    final dir = source.homeDirectory(homes.main)..createSync(recursive: true);
    File('${dir.path}/$photoId.jpg').writeAsBytesSync(photoBytes);
    // An envelope, whose id is made from the home and the year.
    await source.setEnvelope(homes.main, 2026, '1200.00');
  });

  Future<Uint8List> exported() async => BackupContents.seal(
    crypto,
    await source.exportPlaintext(appVersion: '0.6.0'),
    passphrase: passphrase,
    limits: fast,
  );

  BackupContents open(Uint8List file, [String typed = passphrase]) =>
      BackupContents.open(
        crypto,
        file,
        passphrase: typed,
        maxLimits: crypto.pwhashSensitive,
      );

  test('the manifest lists the homes, every entry with its size and SHA-256, '
      'and the file of the photo by its blob id', () async {
    final zip = ZipDecoder().decodeBytes(
      await source.exportPlaintext(appVersion: '0.6.0'),
    );
    final manifest = jsonDecode(
      utf8.decode(zip.findFile('manifest.json')!.readBytes()!),
    ) as Map<String, Object?>;
    expect(manifest['format'], 'housecairn-mobile-backup');
    expect(manifest['version'], 1);
    expect(manifest['app_version'], '0.6.0');
    expect(manifest['schema'], source.schemaVersion);
    expect(
      [for (final h in manifest['homes']! as List) (h as Map)['name']],
      ['Main home', 'Second home'],
    );
    final entries = (manifest['entries']! as Map).cast<String, Object?>();
    expect(entries.keys, contains('files/${photoRef.file}'));
    expect(entries.keys, containsAll(['data/homes.json', 'data/rooms.json']));
    for (final MapEntry(:key, :value) in entries.entries) {
      final bytes = zip.findFile(key)!.readBytes()!;
      expect((value! as Map)['size'], bytes.length, reason: key);
      expect((value as Map)['sha256'], sha256Hex(bytes), reason: key);
    }
    expect(zip.findFile('files/${photoRef.file}')!.readBytes(), photoBytes);
  });

  test('export of two homes, import into a new install: the same rows, '
      'clocks and files', () async {
    final file = await exported();
    final fresh = await openRepository(seed: 2);
    addTearDown(fresh.db.close);
    await fresh.restoreBackup(open(file));
    // Rows and clocks: the same. Files: those the rows name (the photos of
    // the fixture have a file but no reference, so they have no file in the
    // model and none in the export).
    String rowsOf(String dump) =>
        dump.split('\n').where((l) => !l.startsWith('<dir>')).join('\n');
    expect(
      rowsOf(await dumpAll(fresh, [homes.main, homes.second])),
      rowsOf(await dumpAll(source, [homes.main, homes.second])),
    );
    expect(
      fresh.fileOfRow('photos', homes.main, photoId).readAsBytesSync(),
      photoBytes,
    );
    expect(
      fresh.thumbnailOfRow(homes.main, photoId).existsSync(),
      isFalse,
      reason: 'these bytes are not an image: no thumbnail, no error',
    );
  });

  test('a home imported as a copy: new ids next to the existing homes, '
      'nothing of them changed, deterministic ids made again', () async {
    final file = await exported();
    final target = await openRepository(seed: 3);
    addTearDown(target.db.close);
    final own = await target.createHome(name: 'Flat');
    await target.createRoom(own, name: 'Hall');
    final before = await dumpAll(target, [own]);

    final copy = await target.importHomeAsCopy(open(file), homes.main);

    expect(copy, isNot(homes.main));
    expect(await dumpAll(target, [own]), before, reason: 'nothing overwritten');
    expect((await target.home(copy))!.name, 'Main home');
    expect(
      [for (final r in await target.rooms(copy)) r.name]..sort(),
      [for (final r in await source.rooms(homes.main)) r.name]..sort(),
    );
    // No id of the file is reused.
    for (final table in homeTables) {
      final ids = await target.db
          .customSelect(
            'SELECT id FROM $table WHERE home_id = ?',
            variables: [Variable(uuidBytes(copy))],
          )
          .get();
      for (final row in ids) {
        expect(
          await count(source, 'SELECT COUNT(*) FROM $table WHERE id = ?', [
            row.data['id'],
          ]),
          0,
          reason: table,
        );
      }
      expect(
        ids.length,
        await count(
          source,
          'SELECT COUNT(*) FROM $table WHERE home_id = ? '
          'AND deleted_at IS NULL',
          [uuidBytes(homes.main)],
        ),
        reason: table,
      );
    }
    // The envelope keeps the id of its year in the new home.
    expect(
      await count(
        target,
        'SELECT COUNT(*) FROM annual_envelopes WHERE id = ?',
        [uuidBytes(envelopeIdOf(copy, 2026))],
      ),
      1,
    );
    // A material line keeps the id of its task and article.
    final material =
        (await target.db
                .customSelect(
                  'SELECT id, task_id, article_id FROM task_materials '
                  'WHERE home_id = ?',
                  variables: [Variable(uuidBytes(copy))],
                )
                .get())
            .single;
    String text(Object? v) => Uuid.unparse(v! as Uint8List);
    expect(
      text(material.data['id']),
      StockRepository.materialId(
        copy,
        text(material.data['task_id']),
        text(material.data['article_id']),
      ),
    );
    // The photo: a new file id, the same bytes, under the new row.
    final photo =
        (await target.db
                .customSelect(
                  'SELECT id, image FROM photos WHERE home_id = ? '
                  'AND image IS NOT NULL',
                  variables: [Variable(uuidBytes(copy))],
                )
                .get())
            .single;
    final ref = FileReference.parse(
      photo.data['image']! as String,
      rowId: text(photo.data['id']),
    )!;
    expect(ref.file, isNot(photoRef.file));
    expect(ref.sha256, photoRef.sha256);
    expect(
      target
          .fileOfRow('photos', copy, text(photo.data['id']))
          .readAsBytesSync(),
      photoBytes,
    );
    // Written as changes of this phone: they go out with the next sync.
    expect(
      await count(target, 'SELECT COUNT(*) FROM op_log WHERE home_id = ?', [
        uuidBytes(copy),
      ]),
      greaterThan(0),
    );
  });

  test('the vector of a backup with content (tool/protocol_vectors.py, '
      "Python's zipfile and PyNaCl): read and imported", () async {
    final vectors = jsonDecode(
      File('test/fixtures/protocol_vectors.json').readAsStringSync(),
    ) as Map<String, Object?>;
    final v = vectors['backup_content']! as Map<String, Object?>;
    final expected = v['expect']! as Map<String, Object?>;
    Uint8List hex(String s) => Uint8List.fromList([
      for (var i = 0; i < s.length; i += 2)
        int.parse(s.substring(i, i + 2), radix: 16),
    ]);
    final contents = open(
      hex(v['bytes']! as String),
      v['passphrase']! as String,
    );
    final home = expected['home']! as Map<String, Object?>;
    final room = expected['room']! as Map<String, Object?>;
    final photo = expected['photo']! as Map<String, Object?>;
    expect(contents.homes.single.id, home['id']);
    final fresh = await openRepository(seed: 5);
    addTearDown(fresh.db.close);
    await fresh.restoreBackup(contents);
    expect((await fresh.home(home['id']! as String))!.name, home['name']);
    final rooms = await fresh.rooms(home['id']! as String);
    expect(rooms.single.id, room['id']);
    expect(rooms.single.name, room['name']);
    final clock = await fresh.db
        .customSelect(
          "SELECT hlc, device FROM field_clock WHERE entity = 'rooms.room' "
          "AND row_id = ? AND field = 'name'",
          variables: [Variable(uuidBytes(room['id']! as String))],
        )
        .getSingle();
    expect(clock.data['hlc'], room['hlc']);
    expect(
      base64Url.encode(clock.data['device']! as List<int>).replaceAll('=', ''),
      room['device'],
    );
    final stored = (await fresh.photosOf(roomId: room['id']! as String)).single;
    expect(stored.id, photo['id']);
    expect(stored.caption, photo['caption']);
    expect(
      FileReference.parse(stored.image!, rowId: stored.id)!.file,
      photo['file'],
    );
    expect(
      fresh
          .fileOfRow('photos', home['id']! as String, stored.id)
          .readAsBytesSync(),
      hex(photo['bytes']! as String),
    );
  });

  test('a restore on a phone that holds a home of the file is refused, '
      'nothing written; that home goes in as a copy', () async {
    final file = await exported();
    final fresh = await openRepository(seed: 6);
    addTearDown(fresh.db.close);
    await fresh.restoreBackup(open(file));
    await fresh.updateHome(homes.main, name: 'Renamed here');
    final before = await dumpAll(fresh, [homes.main, homes.second]);
    await expectLater(
      fresh.restoreBackup(open(file)),
      throwsA(
        isA<HomesAlreadyHere>().having((e) => e.homes.toSet(), 'homes', {
          homes.main,
          homes.second,
        }),
      ),
    );
    expect(await dumpAll(fresh, [homes.main, homes.second]), before);
    final copy = await fresh.importHomeAsCopy(open(file), homes.main);
    expect((await fresh.home(homes.main))!.name, 'Renamed here');
    expect((await fresh.home(copy))!.name, 'Main home');
  });

  test('a copy of a home that is not in the file is refused', () async {
    final target = await openRepository(seed: 3);
    addTearDown(target.db.close);
    expect(
      () async => target.importHomeAsCopy(
        open(await exported()),
        '00000000-0000-4000-8000-000000000000',
      ),
      throwsA(isA<Refused>()),
    );
  });

  test('the passphrase typed with decomposed accents (NFD) opens the file '
      'made with composed ones (NFC)', () async {
    final file = await exported();
    final nfd = unorm.nfd(passphrase);
    expect(nfd, isNot(passphrase));
    expect(open(file, nfd).homes.length, 2);
  });

  test('a copy writes no id of the home of the file: a live row whose '
      'parent was deleted loses that reference, or is left out', () async {
    // The cellar goes: its article keeps a live `article_rooms` row that
    // names it, and the boiler of the cellar an `article_items` row.
    final cellar = (await source.rooms(homes.main))
        .firstWhere((r) => r.name == 'Main cellar');
    await source.deleteRoom(cellar.id);
    final file = await exported();
    final target = await openRepository(seed: 7);
    addTearDown(target.db.close);
    final copy = await target.importHomeAsCopy(open(file), homes.main);

    final sourceIds = <String>{};
    for (final table in ['homes', ...homeTables]) {
      for (final row
          in await source.db.customSelect('SELECT id FROM $table').get()) {
        sourceIds.add(Uuid.unparse(row.data['id']! as Uint8List));
      }
    }
    for (final table in homeTables) {
      final rows = await target.db
          .customSelect(
            'SELECT * FROM $table WHERE home_id = ?',
            variables: [Variable(uuidBytes(copy))],
          )
          .get();
      for (final row in rows) {
        for (final MapEntry(:key, :value) in row.data.entries) {
          if (value is! Uint8List || value.length != 16) continue;
          if (key == 'assignee_id' || key == 'completed_by_id') continue;
          expect(
            sourceIds.contains(Uuid.unparse(value)),
            isFalse,
            reason: '$table.$key names a row of the home of the file',
          );
        }
      }
    }
    // The article is copied, without the cellar.
    expect(
      await count(target, 'SELECT COUNT(*) FROM articles WHERE home_id = ?', [
        uuidBytes(copy),
      ]),
      1,
    );
  });

  group('the reader of the plaintext', () {
    /// The plaintext of [source] with [change] applied to its entries and
    /// to its manifest, the manifest's sizes and digests made again.
    Future<Uint8List> rebuilt({
      void Function(Map<String, Uint8List> entries)? entries,
      void Function(Map<String, Object?> manifest)? manifest,
    }) async {
      final zip = ZipDecoder().decodeBytes(
        await source.exportPlaintext(appVersion: '0.6.0'),
      );
      final all = <String, Uint8List>{
        for (final e in zip)
          if (e.name != 'manifest.json') e.name: e.readBytes()!,
      };
      entries?.call(all);
      final m = jsonDecode(
        utf8.decode(zip.findFile('manifest.json')!.readBytes()!),
      ) as Map<String, Object?>;
      m['entries'] = {
        for (final MapEntry(key: name, value: bytes) in all.entries)
          name: {'size': bytes.length, 'sha256': sha256Hex(bytes)},
      };
      manifest?.call(m);
      final out = Archive()
        ..addFile(
          ArchiveFile.bytes(
            'manifest.json',
            Uint8List.fromList(utf8.encode(jsonEncode(m))),
          ),
        );
      for (final MapEntry(key: name, value: bytes) in all.entries) {
        out.addFile(ArchiveFile.bytes(name, bytes));
      }
      return Uint8List.fromList(ZipEncoder().encode(out));
    }

    Uint8List withRow(Uint8List data, Map<String, Object?> row) =>
        Uint8List.fromList(
          utf8.encode(
            jsonEncode([...jsonDecode(utf8.decode(data)) as List, row]),
          ),
        );

    test('a row without a field whose id is not a UUID is refused', () async {
      final zip = await rebuilt(
        entries: (e) => e['data/rooms.json'] = withRow(e['data/rooms.json']!, {
          't': 'rooms.room',
          'id': 'not-a-uuid',
          'h': homes.main,
          'f': <String, Object?>{},
        }),
      );
      expect(() => BackupContents.read(zip), throwsA(isA<FormatRejected>()));
    });

    test('a row without a field whose home is not a UUID is refused as '
        'FormatRejected, not a raw FormatException', () async {
      final zip = await rebuilt(
        entries: (e) => e['data/rooms.json'] = withRow(e['data/rooms.json']!, {
          't': 'rooms.room',
          'id': '00000000-0000-4000-8000-000000000001',
          'h': 'not-a-uuid',
          'f': <String, Object?>{},
        }),
      );
      expect(() => BackupContents.read(zip), throwsA(isA<FormatRejected>()));
    });

    test('a manifest without a schema is refused', () async {
      final zip = await rebuilt(manifest: (m) => m.remove('schema'));
      expect(() => BackupContents.read(zip), throwsA(isA<FormatRejected>()));
    });

    test('an export of a later schema is read, and refused on import: '
        'restore and copy, nothing written', () async {
      final target = await openRepository(seed: 8);
      addTearDown(target.db.close);
      final contents = BackupContents.read(
        await rebuilt(manifest: (m) => m['schema'] = target.schemaVersion + 1),
      );
      expect(contents.schema, target.schemaVersion + 1);
      await expectLater(
        target.restoreBackup(contents),
        throwsA(isA<BackupTooNew>()),
      );
      await expectLater(
        target.importHomeAsCopy(contents, homes.main),
        throwsA(isA<BackupTooNew>()),
      );
      expect(await count(target, 'SELECT COUNT(*) FROM homes'), 0);
    });

    /// [zip] with the uncompressed size of every entry named [name] (in
    /// its local header and its central directory record) set to [size].
    Uint8List declaring(
      Uint8List zip,
      bool Function(String name) which,
      int size,
    ) {
      final out = Uint8List.fromList(zip);
      final view = ByteData.sublistView(out);
      for (var i = 0; i + 46 <= out.length; i++) {
        final sig = view.getUint32(i, Endian.little);
        if (sig == 0x04034b50) {
          final n = view.getUint16(i + 26, Endian.little);
          final name = utf8.decode(out.sublist(i + 30, i + 30 + n));
          if (which(name)) view.setUint32(i + 22, size, Endian.little);
        } else if (sig == 0x02014b50) {
          final n = view.getUint16(i + 28, Endian.little);
          final name = utf8.decode(out.sublist(i + 46, i + 46 + n));
          if (which(name)) view.setUint32(i + 24, size, Endian.little);
        }
      }
      return out;
    }

    test('an entry that inflates past the size its header declares stops at '
        'that size, refused', () async {
      final zip = await rebuilt(
        entries: (e) => e['files/zeros'] = Uint8List(256 * 1024),
      );
      expect(
        () => BackupContents.read(
          declaring(zip, (n) => n == 'files/zeros', 1024),
        ),
        // Stopped at the declared size by package archive (4.7 decodes no
        // further than the header says) or by the reader's own cap.
        throwsA(
          isA<FormatRejected>().having(
            (e) => e.reason,
            'reason',
            anyOf(contains('size'), contains('unreadable')),
          ),
        ),
      );
    });

    test('entries whose declared sizes add up past the total are refused '
        'before any is inflated', () async {
      final zip = await rebuilt(
        entries: (e) {
          for (var i = 0; i < 110; i++) {
            e['files/f$i'] = Uint8List(1);
          }
        },
      );
      expect(
        () => BackupContents.read(
          declaring(
            zip,
            (n) => n.startsWith('files/f'),
            BackupContents.maxFileBytes,
          ),
        ),
        throwsA(
          isA<FormatRejected>().having(
            (e) => e.reason,
            'reason',
            'backup is too large',
          ),
        ),
      );
    });

    test('an entry above its own limit is refused from its header', () async {
      final zip = await rebuilt(entries: (e) => e['files/big'] = Uint8List(1));
      expect(
        () => BackupContents.read(
          declaring(
            zip,
            (n) => n == 'files/big',
            BackupContents.maxFileBytes + 1,
          ),
        ),
        throwsA(isA<FormatRejected>()),
      );
    });
  });

  group('refused, the database as it was', () {
    late Repository target;
    late String before;

    setUp(() async {
      target = await openRepository(seed: 4);
      addTearDown(target.db.close);
      final own = await target.createHome(name: 'Flat');
      before = await dumpAll(target, [own]);
      addTearDown(() async {
        expect(await dumpAll(target, [own]), before);
        expect(await count(target, 'SELECT COUNT(*) FROM homes'), 1);
      });
    });

    Future<void> importing(Uint8List file, [String typed = passphrase]) async =>
        target.restoreBackup(open(file, typed));

    test('a wrong passphrase', () async {
      await expectLater(
        importing(await exported(), 'wrong passphrase'),
        throwsA(isA<WrongPassphrase>()),
      );
    });

    test('a file cut before its last chunk', () async {
      final file = await exported();
      await expectLater(
        importing(Uint8List.sublistView(file, 0, file.length - 20)),
        throwsA(isA<FormatRejected>()),
      );
    });

    test('a byte changed in the last chunk', () async {
      final file = Uint8List.fromList(await exported());
      file[file.length - 5] ^= 1;
      await expectLater(importing(file), throwsA(isA<FormatRejected>()));
    });

    test('an entry that does not match the manifest', () async {
      final zip = ZipDecoder().decodeBytes(
        await source.exportPlaintext(appVersion: '0.6.0'),
      );
      final changed = Archive();
      for (final e in zip) {
        final bytes = e.readBytes()!;
        changed.addFile(
          ArchiveFile.bytes(
            e.name,
            e.name.startsWith('files/')
                ? (Uint8List.fromList(bytes)..[0] ^= 1)
                : bytes,
          ),
        );
      }
      final file = BackupContents.seal(
        crypto,
        Uint8List.fromList(ZipEncoder().encode(changed)),
        passphrase: passphrase,
        limits: fast,
      );
      await expectLater(importing(file), throwsA(isA<FormatRejected>()));
    });

    test('an entry the format does not name', () async {
      final zip = ZipDecoder().decodeBytes(
        await source.exportPlaintext(appVersion: '0.6.0'),
      )..addFile(ArchiveFile.bytes('../evil', Uint8List(1)));
      final file = BackupContents.seal(
        crypto,
        Uint8List.fromList(ZipEncoder().encode(zip)),
        passphrase: passphrase,
        limits: fast,
      );
      await expectLater(importing(file), throwsA(isA<FormatRejected>()));
    });

    test('not a ZIP', () async {
      final file = BackupContents.seal(
        crypto,
        Uint8List.fromList(utf8.encode('not a zip')),
        passphrase: passphrase,
        limits: fast,
      );
      await expectLater(importing(file), throwsA(isA<FormatRejected>()));
    });
  });
}
