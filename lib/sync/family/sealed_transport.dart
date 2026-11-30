// SPDX-License-Identifier: AGPL-3.0-only

import 'dart:typed_data';

import '../crypto/wire.dart';
import '../operation.dart' show Op;
import '../transport.dart';
import 'family_space.dart';

/// The [SyncTransport] of the relay way, over a [FamilyDevice]: each push
/// is one sealed batch, each pull opens the batches after the cursor and
/// drops those the checks of docs/protocol.md section 2.3 refuse. The
/// homes gone are those of the `purge` records of the verified log.
///
/// Files (blobs, section 2.9) are not carried yet: [putFile] and [getFile]
/// throw [UnsupportedError], which the file step of the engine takes as a
/// file that waits.
class SealedRelayTransport implements SyncTransport {
  SealedRelayTransport(this.phone, {this.sv = 1});

  final FamilyDevice phone;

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
        {
          for (final MapEntry(:key, :value) in op.entries)
            if (key != Op.device && key != Op.schema) key: value,
        },
    ];
    await phone.refreshLog();
    await phone.refreshKeys();
    await _send(ops, schema);
    return const PushResult();
  }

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
    for (final (pos, bytes) in page) {
      position = pos;
      try {
        final batch = phone.openBatch(bytes);
        final device = b64(batch.header.device);
        for (final op in batch.ops) {
          if (op is! Map<String, Object?>) continue;
          operations.add({
            ...op,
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

  @override
  Future<List<String>> homesGone() async {
    await phone.refreshLog();
    return [...phone.state.purgedHomes];
  }

  @override
  Future<void> putFile(
    String home,
    String id,
    Uint8List bytes, {
    required String sha256,
    required String type,
  }) => throw UnsupportedError('blobs come with the relay lot');

  @override
  Future<Uint8List> getFile(String home, String id) =>
      throw UnsupportedError('blobs come with the relay lot');

  @override
  Future<void> deleteFile(String home, String id) async {}
}
