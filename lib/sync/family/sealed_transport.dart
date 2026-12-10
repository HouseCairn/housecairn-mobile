// SPDX-License-Identifier: AGPL-3.0-only

import 'dart:convert';
import 'dart:typed_data';

import 'package:uuid/uuid.dart';

import '../crypto/batch.dart';
import '../crypto/blob.dart';
import '../crypto/snapshot.dart';
import '../crypto/wire.dart';
import '../operation.dart' show Op, SnapshotRow, SyncSnapshot;
import '../server_transport.dart' show ServerTransport;
import '../transport.dart';
import 'blob_keys.dart';
import 'family_space.dart';
import 'relay_transport.dart'
    show RelayPaymentRequired, RelayRateLimited, RelaySnapshotNeeded;
import 'sending_store.dart';
import 'space_relay.dart';

/// The relay no longer holds the batches from the start of the space
/// (`410`) and has no snapshot this phone can open: there is nothing to
/// start from until a phone of the family sends one.
class SnapshotUnavailable implements Exception {
  const SnapshotUnavailable();

  @override
  String toString() => 'SnapshotUnavailable';
}

/// The [SyncTransport] of the relay way, over a [FamilyDevice]: each push
/// is one sealed batch, each pull opens the batches after the cursor and
/// drops those the checks of docs/protocol.md section 2.3 refuse. The
/// homes gone are those of the `purge` records of the verified log.
///
/// Files are blobs (section 2.9, lot 5b2): each under its own key, which
/// goes to the other phones only inside the file reference of a sealed
/// batch, and the blob is checked against that reference when it is read.
class SealedRelayTransport implements SyncTransport {
  SealedRelayTransport(
    this.phone, {
    this.sv = 1,
    BlobKeys? blobKeys,
    SendingStore? sending,
  }) : blobKeys = blobKeys ?? MemoryBlobKeys(),
       sending = sending ?? MemorySendingStore();

  final FamilyDevice phone;

  /// The `seq` of this phone and the batches it sealed but may not have
  /// had taken, kept across a restart of the app (`Repository.familySending`
  /// in the app; in memory by default).
  final SendingStore sending;

  /// The key and size of each blob this phone made or read.
  final BlobKeys blobKeys;

  /// The schema version written in the headers of this phone's batches
  /// when its operations do not carry one.
  final int sv;

  /// Batches the checks refused, by reason (for the tests and the log of
  /// the sync screen); never applied.
  final refused = <String>[];

  /// The check of the round running ([FamilySync] sets it for each round):
  /// it runs before each write of this transport, on the relay (a batch, a
  /// blob, a deletion, and the reads of the log, which may rotate the key
  /// of an admin phone), in the database (the sending state) and in the
  /// secure store (a blob key). `null` outside a round of [FamilySync].
  RoundGuard? guard;

  Future<void> _check() async => await guard?.call();

  @override
  Future<SyncCapabilities> capabilities() async =>
      const SyncCapabilities(version: 'relay/1');

  @override
  Future<PushResult> push(List<SyncOperation> operations) async {
    await _check();
    paymentRequired = false;
    // The writer and its schema are in the signed header, not in each
    // operation (section 2.3).
    final schema = operations.isEmpty
        ? sv
        : (operations.first[Op.schema] as int? ?? sv);
    final ops = [
      for (final op in operations)
        await _sealedForm({
          for (final MapEntry(:key, :value) in op.entries)
            if (key != Op.device && key != Op.schema) key: value,
        }),
    ];
    await phone.refreshLog();
    await phone.refreshKeys();
    waitingForKey = !phone.holdsCurrentKey;
    // Without the key of the current epoch nothing can be sealed: the
    // operations wait in op_log, and the round goes on with the pull.
    if (waitingForKey) return const PushResult(held: true);
    try {
      await _sendAll(ops, schema);
    } on RelayPaymentRequired {
      // The space is not paid (docs/protocol.md section 3.5, lot 7): the
      // relay refuses what this phone sends and still gives what it holds.
      // Nothing is lost and nothing is set aside: the operations stay in
      // op_log, their sealed batches in [sending], and the round goes on
      // with the pull. They go, the same bytes, once the space is paid.
      paymentRequired = true;
      return const PushResult(held: true);
    }
    return const PushResult();
  }

  /// Whether the relay answered `402` to what this phone sent in the last
  /// push or file upload: the space is read only for it. Reset by each push.
  bool paymentRequired = false;

  /// Whether the last push or pull stopped for lack of an epoch key that an
  /// admin phone has not sealed for this one yet (docs/protocol.md section
  /// 2.5): nothing was lost, it goes on once the envelope is there.
  bool waitingForKey = false;

  /// The batches last sealed, with the operations they hold in the form
  /// sent, as [sending] keeps them. The next push sends these same bytes
  /// again first when the operations it gets begin with theirs: they are
  /// still in `op_log`, because the relay's answer never came (a cut
  /// connection, a `5xx`, a `429`) or the app stopped before `op_log` was
  /// cleared. The relay answers a batch it already has (same device, `seq`
  /// and bytes) with the position it gave it, so no operation is stored
  /// twice and none is lost (section 3.3), across a restart of the app too.
  ({List<String> ops, List<Uint8List> batches})? _unsent;

  bool _restored = false;

  /// Reads [sending] once: the `seq` of this phone's last batch, so that the
  /// next one never takes a number the relay already holds, and the batches
  /// sealed before a restart. A state of another space or device is not
  /// this phone's.
  Future<void> _restore() async {
    if (_restored) return;
    final kept = await sending.read();
    _restored = true;
    if (kept == null ||
        !sameBytes(kept.space, phone.space) ||
        !sameBytes(kept.device, phone.id)) {
      return;
    }
    if (kept.seq > phone.seq) phone.seq = kept.seq;
    if (kept.batches.isNotEmpty) {
      _unsent = (ops: kept.ops, batches: kept.batches);
    }
  }

  Future<void> _keep(List<String> ops, List<Uint8List> batches) async {
    await _check();
    _unsent = batches.isEmpty ? null : (ops: ops, batches: batches);
    await sending.write((
      space: phone.space,
      device: phone.id,
      seq: phone.seq,
      ops: ops,
      batches: batches,
    ));
  }

  /// Sends [ops]: first the batches of [_unsent] when [ops] begins with
  /// their operations, then the rest, sealed now. What is sealed is written
  /// to [sending] before any of it leaves the phone, and stays there after
  /// the relay took it, until `op_log` no longer begins with its operations:
  /// a restart between the relay's answer and the clearing of `op_log`
  /// sends the same bytes again.
  Future<void> _sendAll(List<Map<String, Object?>> ops, int schema) async {
    await _restore();
    final encoded = [for (final op in ops) jsonEncode(op)];
    final batches = <Uint8List>[];
    var rest = ops;
    final unsent = _unsent;
    if (unsent != null && _startsWith(encoded, unsent.ops)) {
      batches.addAll(unsent.batches);
      rest = ops.sublist(unsent.ops.length);
    }
    if (rest.isNotEmpty) {
      batches.addAll(_seal(rest, schema));
      await _keep(encoded, batches);
    }
    for (final bytes in batches) {
      await _check();
      try {
        await phone.relay.postBatch(phone.space, bytes);
      } on RelayRefused catch (e) {
        // Refused for good (another epoch now, a conflict): sealed again
        // next round, under the next numbers. Busy or out of reach: the
        // same bytes again; so is a space not paid yet (`402`).
        if (e is! RelayRateLimited &&
            e is! RelayPaymentRequired &&
            e.code != 'unavailable') {
          await _keep(const [], const []);
        }
        rethrow;
      }
    }
  }

  static bool _startsWith(List<String> all, List<String> head) {
    if (head.length > all.length) return false;
    for (var i = 0; i < head.length; i++) {
      if (all[i] != head[i]) return false;
    }
    return true;
  }

  /// One batch, or halves of it until each fits in 256 KiB (section 2.3).
  List<Uint8List> _seal(List<Object?> ops, int schema) {
    try {
      return [phone.seal(ops, sv: schema)];
    } on ArgumentError {
      if (ops.length < 2) rethrow;
      final half = ops.length ~/ 2;
      return [
        ..._seal(ops.sublist(0, half), schema),
        ..._seal(ops.sublist(half), schema),
      ];
    }
  }

  /// Pulls the batches after [after]. From the start (`null`), the latest
  /// snapshot of the relay comes first when there is one this phone can
  /// open (a new phone, or a restart after `410`): its rows, then the
  /// batches after its `covers` on the next page. After a position the
  /// relay no longer keeps (`410`), a restart: the engine pulls again from
  /// the start (docs/protocol.md section 2.10, "Starting again after 410").
  @override
  Future<PullResult> pull({SyncPosition? after}) async {
    await _check();
    await phone.refreshLog();
    await phone.refreshKeys();
    if (after == null) {
      final loaded = await _fromSnapshot();
      if (loaded != null) return loaded;
    }
    final List<(int, Uint8List)> page;
    try {
      page = await phone.relay.batches(phone.space, after: after ?? 0);
    } on RelaySnapshotNeeded {
      // From the start with no snapshot to open: nothing to start from.
      if (after == null) throw const SnapshotUnavailable();
      return PullResult(position: after, restart: true);
    }
    final operations = <SyncOperation>[];
    var position = after ?? 0;
    waitingForKey = false;
    for (final (pos, bytes) in page) {
      if (_lacksKeyFor(bytes)) {
        // The cursor stays before it: the batch is read once the key came.
        waitingForKey = true;
        break;
      }
      position = pos;
      try {
        final batch = phone.openBatch(bytes);
        final device = b64(batch.header.device);
        for (final op in batch.ops) {
          if (op is! Map<String, Object?>) continue;
          operations.add({
            ...await _keptForm(op),
            Op.device: device,
            Op.schema: batch.header.sv,
          });
        }
      } on FormatRejected catch (e) {
        refused.add(e.reason);
      }
    }
    return PullResult(operations: operations, position: position);
  }

  /// The latest snapshot of the relay as a first page, or `null` when the
  /// space has none or this phone cannot take it: its signer is not a
  /// device of the log (or was removed), this phone lacks the key of its
  /// epoch, or it does not open (the reason goes to [refused]).
  Future<PullResult?> _fromSnapshot() async {
    final bytes = await phone.relay.snapshot(phone.space);
    if (bytes == null) return null;
    final Snapshot snapshot;
    try {
      final header = Snapshot.peek(bytes);
      final signer = phone.state.device(header.device);
      final key = phone.epochKeys[header.epoch];
      if (signer == null || signer.removed) {
        throw const FormatRejected('snapshot of a device not in the log');
      }
      if (key == null) {
        waitingForKey = true;
        return null;
      }
      snapshot = Snapshot.open(
        phone.crypto,
        bytes,
        space: phone.space,
        signPublicKey: signer.signPublicKey,
        snapshotKey: key.snapshotKey(phone.crypto),
      );
    } on FormatRejected catch (e) {
      refused.add(e.reason);
      return null;
    }
    final operations = <SyncOperation>[];
    final complete = <String, Set<(String, String)>>{};
    try {
      for (final line in const LineSplitter().convert(
        utf8.decode(snapshot.plaintext),
      )) {
        if (line.isEmpty) continue;
        final json = jsonDecode(line);
        if (json is! Map<String, Object?>) continue;
        final pending = json['pending'];
        if (pending is Map<String, Object?>) {
          operations.add(await _keptForm(pending));
          continue;
        }
        final row = _rowOf(json);
        if (row == null) continue;
        if (row.home != null) {
          (complete[row.home!] ??= {}).add((row.type, row.id));
        }
        for (final op in row.operations(schemaVersion: snapshot.header.sv)) {
          operations.add(await _keptForm(op));
        }
      }
    } on FormatException {
      refused.add('snapshot plaintext');
      return null;
    }
    // The batches the snapshot merged: a `remove` this phone signs keeps
    // them valid (section 2.5, `last_seq`).
    for (final MapEntry(:key, :value) in snapshot.header.vv.entries) {
      if ((phone.merged[key] ?? 0) < value) phone.merged[key] = value;
    }
    return PullResult(
      operations: operations,
      position: snapshot.header.covers,
      more: true,
      complete: complete,
    );
  }

  /// A row of a snapshot line, `{"t", "h", "id", "f": {field: [value, hlc,
  /// device]}}`, or `null` when the line is not one.
  static SnapshotRow? _rowOf(Map<String, Object?> json) {
    final type = json['t'];
    final home = json['h'];
    final id = json['id'];
    final fields = json['f'];
    if (type is! String || id is! String || fields is! Map<String, Object?>) {
      return null;
    }
    if (home != null && home is! String) return null;
    final kept = <String, List<Object?>>{};
    for (final MapEntry(:key, :value) in fields.entries) {
      if (value is! List || value.length != 3) return null;
      if (value[1] is! String || value[2] is! String) return null;
      kept[key] = value;
    }
    return SnapshotRow(type: type, home: home as String?, id: id, fields: kept);
  }

  /// The snapshot of docs/protocol.md section 2.4 made from [state], the
  /// merged state of this phone, which holds every batch up to [covers]:
  /// signed by this phone, under the key of the current epoch, each file
  /// reference with its key as in a batch, `vv` the `seq` merged of each
  /// device and this phone's own.
  Future<Uint8List> encodeSnapshot(
    SyncSnapshot state, {
    required int covers,
  }) async {
    final key = phone.epochKeys[phone.state.epoch];
    if (key == null) throw StateError('no key for the current epoch');
    // The `seq` of this phone in `vv` is the one of its last batch, also
    // after a restart.
    await _restore();
    final lines = <String>[];
    for (final row in state.rows) {
      final field = ServerTransport.fileFields[row.type];
      final value = field == null ? null : row.fields[field];
      if (value == null) {
        lines.add(jsonEncode(row.toJson()));
        continue;
      }
      final sealed = await _sealedForm({
        Op.type: row.type,
        Op.fields: {field!: value[0]},
      });
      final fields = {
        ...row.fields,
        field: [(sealed[Op.fields]! as Map)[field], value[1], value[2]],
      };
      lines.add(
        jsonEncode(
          SnapshotRow(
            type: row.type,
            home: row.home,
            id: row.id,
            fields: fields,
          ).toJson(),
        ),
      );
    }
    for (final op in state.pending) {
      lines.add(jsonEncode({'pending': await _sealedForm(op)}));
    }
    return Snapshot.encode(
      phone.crypto,
      header: SnapshotHeader(
        space: phone.space,
        epoch: phone.state.epoch,
        device: phone.id,
        covers: covers,
        vv: {...phone.merged, b64(phone.id): phone.seq},
        sv: state.schemaVersion,
      ),
      plaintext: Uint8List.fromList(utf8.encode(lines.join('\n'))),
      snapshotKey: key.snapshotKey(phone.crypto),
      signSecretKey: phone.keys.sign.secretKey,
    );
  }

  /// A batch signed by a device the log accepts, of the current epoch or a
  /// later one, whose key this phone does not hold yet. A batch of an
  /// earlier epoch without a key, or not signed by its device, is refused as
  /// any other: waiting would not open it.
  bool _lacksKeyFor(Uint8List bytes) {
    final BatchHeader header;
    try {
      header = Batch.peek(bytes);
    } on FormatRejected {
      return false;
    }
    if (header.epoch < phone.state.epoch ||
        phone.epochKeys.containsKey(header.epoch) ||
        !phone.state.acceptsBatch(header.device, header.seq) ||
        bytes.length < 64) {
      return false;
    }
    return phone.crypto.verify(
      publicKey: phone.state.device(header.device)!.signPublicKey,
      message: Uint8List.sublistView(bytes, 0, bytes.length - 64),
      signature: Uint8List.sublistView(bytes, bytes.length - 64),
    );
  }

  @override
  Future<List<String>> homesGone() async {
    await _check();
    await phone.refreshLog();
    return [...phone.state.purgedHomes];
  }

  /// Encrypts the file [id] as a blob under its own key (the one already
  /// named by a batch of this phone, or a new one) and uploads it. The
  /// space is family-wide: [home] names no part of the blob.
  @override
  Future<void> putFile(
    String home,
    String id,
    Uint8List bytes, {
    required String sha256,
    required String type,
  }) async {
    final blobId = blobIdOf(id);
    if (blobId == null || bytes.length > Blob.maxFile) {
      throw const FileRefused('malformed');
    }
    var secret = await blobKeys.of(id);
    if (secret == null) {
      secret = (key: Blob.newKey(phone.crypto), size: bytes.length);
      await _check();
      await blobKeys.keep(id, secret);
    } else if (secret.size != bytes.length) {
      // The batch named another size: the blob would not open anywhere.
      throw const FileRefused('malformed');
    }
    final blob = Blob.encode(
      phone.crypto,
      space: phone.space,
      blobId: blobId,
      blobKey: secret.key,
      file: bytes,
    );
    await _check();
    try {
      await phone.relay.putBlob(phone.space, blobId, blob);
    } on RelayRefused catch (e) {
      // Busy (`429`) or out of service (`503`): not a refusal of the file.
      // It goes up as it is, and the photo stays `waiting` for the next
      // round (`FileSyncer.upload`); a `failed` photo is not tried again
      // without a gesture of the person.
      // A space not paid (`402`) is the same: the photo waits, and goes
      // once the space is paid.
      if (e is RelayRateLimited ||
          e is RelayPaymentRequired ||
          e.code == 'unavailable') {
        if (e is RelayPaymentRequired) paymentRequired = true;
        rethrow;
      }
      throw switch (e.code) {
        'too_large' => const FileRefused('quota_exceeded'),
        'conflict' => const FileRefused('file_conflict'),
        'not_found' => const FileNotFound(),
        _ => const FileRefused('malformed'),
      };
    }
  }

  /// Fetches and opens the blob of the file [id], checked against the key,
  /// the size, the space and the blob id its reference gave
  /// ([Blob.open]): a blob swapped, cut or of another size is refused.
  @override
  Future<Uint8List> getFile(String home, String id) async {
    final blobId = blobIdOf(id);
    final secret = await blobKeys.of(id);
    // No key: no batch of this phone named the blob yet.
    if (blobId == null || secret == null) throw const FileNotFound();
    final bytes = await phone.relay.blob(phone.space, blobId);
    if (bytes == null) throw const FileNotFound();
    try {
      return Blob.open(
        phone.crypto,
        bytes,
        space: phone.space,
        blobId: blobId,
        blobKey: secret.key,
        size: secret.size,
      );
    } on FormatRejected catch (e) {
      refused.add(e.reason);
      throw const FileRefused('malformed');
    }
  }

  @override
  Future<void> deleteFile(String home, String id) async {
    final blobId = blobIdOf(id);
    if (blobId == null) return;
    await _check();
    try {
      await phone.relay.deleteBlob(phone.space, blobId);
    } on RelayRefused catch (e) {
      if (e.code != 'not_found') rethrow;
    }
  }

  /// The blob id of the file [file]: the 16 bytes of its UUID (lot 5b2
  /// reading of docs/protocol.md section 2.9), so that the reference the
  /// phone keeps (`file`) and the blob on the relay name each other without
  /// a table. `null` for a value that is not a UUID.
  static Uint8List? blobIdOf(String file) {
    if (!_uuid.hasMatch(file)) return null;
    return Uint8List.fromList(Uuid.parse(file.toLowerCase()));
  }

  static final _sha256 = RegExp(r'^[0-9a-f]{64}$');

  static final _uuid = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-'
    r'[0-9a-fA-F]{12}$',
  );

  /// The operation [op] as it goes in a batch: the file reference of its
  /// row in the form of docs/protocol.md section 2.2, `{"blob", "key",
  /// "size", "type", "width", "height"}`, its key the one this phone keeps
  /// for the file (made now when the file was not uploaded yet: the upload
  /// then uses it).
  Future<Map<String, Object?>> _sealedForm(Map<String, Object?> op) async {
    final field = ServerTransport.fileFields[op[Op.type]];
    final fields = op[Op.fields];
    if (field == null || fields is! Map || fields[field] is! String) return op;
    final Object? json;
    try {
      json = jsonDecode(fields[field] as String);
    } on FormatException {
      return op;
    }
    if (json is! Map) return op;
    final file = json['file'];
    final size = json['size'];
    final blobId = file is String ? blobIdOf(file) : null;
    if (blobId == null || size is! int) return op;
    var secret = await blobKeys.of(file as String);
    if (secret == null) {
      secret = (key: Blob.newKey(phone.crypto), size: size);
      await _check();
      await blobKeys.keep(file, secret);
    }
    return {
      ...op,
      Op.fields: {
        ...fields,
        field: {
          'blob': b64(blobId),
          'key': b64(secret.key),
          'size': secret.size,
          'type': json['type'],
          'width': ?json['width'],
          'height': ?json['height'],
          // Not of section 2.2: a key the others keep as it is (section 1),
          // so that every phone holds the same reference text.
          'sha256': ?json['sha256'],
        },
      },
    };
  }

  /// The operation [op] of a batch as the phone keeps it: the reference
  /// as JSON text of the form of section 2.10, named by the UUID of its
  /// blob id, without `key` and `sha256`; the key goes to [blobKeys]. A
  /// reference whose blob id or key is not of the right length is kept as
  /// it came, as text: the row is applied, the file is not fetched.
  Future<Map<String, Object?>> _keptForm(Map<String, Object?> op) async {
    final field = ServerTransport.fileFields[op[Op.type]];
    final fields = op[Op.fields];
    if (field == null || fields is! Map) return op;
    final ref = fields[field];
    if (ref is! Map) return op;
    final Map<String, Object?> kept;
    try {
      final blobId = unb64(ref['blob']! as String, length: 16);
      final key = unb64(ref['key']! as String, length: 32);
      final size = ref['size'];
      if (size is! int || size < 0 || size > Blob.maxFile) {
        throw const FormatException('size');
      }
      final file = Uuid.unparse(blobId);
      // The first key read for a file is kept: a later reference cannot
      // point this phone to another blob under the same name.
      if (await blobKeys.of(file) == null) {
        await _check();
        await blobKeys.keep(file, (key: key, size: size));
      }
      final digest = ref['sha256'];
      kept = {
        'file': file,
        if (digest is String && _sha256.hasMatch(digest)) 'sha256': digest,
        'size': size,
        'type': ref['type'] is String ? ref['type'] : '',
        'width': ?ref['width'],
        'height': ?ref['height'],
      };
    } on RoundAborted {
      rethrow;
    } on Object {
      return {
        ...op,
        Op.fields: {...fields, field: jsonEncode(ref)},
      };
    }
    return {
      ...op,
      Op.fields: {...fields, field: jsonEncode(kept)},
    };
  }
}
