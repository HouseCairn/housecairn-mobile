// SPDX-License-Identifier: AGPL-3.0-only

import 'dart:convert';
import 'dart:typed_data';

import 'package:uuid/uuid.dart';

import '../crypto/batch.dart';
import '../crypto/blob.dart';
import '../crypto/wire.dart';
import '../operation.dart' show Op;
import '../server_transport.dart' show ServerTransport;
import '../transport.dart';
import 'blob_keys.dart';
import 'family_space.dart';
import 'space_relay.dart';

/// The [SyncTransport] of the relay way, over a [FamilyDevice]: each push
/// is one sealed batch, each pull opens the batches after the cursor and
/// drops those the checks of docs/protocol.md section 2.3 refuse. The
/// homes gone are those of the `purge` records of the verified log.
///
/// Files are blobs (section 2.9, lot 5b2): each under its own key, which
/// goes to the other phones only inside the file reference of a sealed
/// batch, and the blob is checked against that reference when it is read.
class SealedRelayTransport implements SyncTransport {
  SealedRelayTransport(this.phone, {this.sv = 1, BlobKeys? blobKeys})
    : blobKeys = blobKeys ?? MemoryBlobKeys();

  final FamilyDevice phone;

  /// The key and size of each blob this phone made or read.
  final BlobKeys blobKeys;

  /// The schema version written in the headers of this phone's batches
  /// when its operations do not carry one.
  final int sv;

  /// Batches the checks refused, by reason (for the tests and the log of
  /// the sync screen); never applied.
  final refused = <String>[];

  @override
  Future<SyncCapabilities> capabilities() async =>
      const SyncCapabilities(version: 'relay/1');

  @override
  Future<PushResult> push(List<SyncOperation> operations) async {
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
    await _send(ops, schema);
    return const PushResult();
  }

  /// Whether the last push or pull stopped for lack of an epoch key that an
  /// admin phone has not sealed for this one yet (docs/protocol.md section
  /// 2.5): nothing was lost, it goes on once the envelope is there.
  bool waitingForKey = false;

  /// One batch, or halves of it until each fits in 256 KiB (section 2.3).
  Future<void> _send(List<Object?> ops, int schema) async {
    final Uint8List bytes;
    try {
      bytes = phone.seal(ops, sv: schema);
    } on ArgumentError {
      if (ops.length < 2) rethrow;
      final half = ops.length ~/ 2;
      await _send(ops.sublist(0, half), schema);
      await _send(ops.sublist(half), schema);
      return;
    }
    await phone.relay.postBatch(phone.space, bytes);
  }

  @override
  Future<PullResult> pull({SyncPosition? after}) async {
    await phone.refreshLog();
    await phone.refreshKeys();
    final page = await phone.relay.batches(phone.space, after: after ?? 0);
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
    try {
      await phone.relay.putBlob(phone.space, blobId, blob);
    } on RelayRefused catch (e) {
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
