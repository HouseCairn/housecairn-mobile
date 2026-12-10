// SPDX-License-Identifier: AGPL-3.0-only

import 'dart:typed_data';

import '../crypto/envelope.dart';
import '../crypto/wire.dart';
import 'entitlement.dart';
import 'membership.dart';

/// The routes of a relay (docs/protocol.md section 3) that the family uses,
/// as calls. The network client is `RelayTransport` (`relay_transport.dart`, one
/// per device, as each device holds its own token); the tests also give an
/// in-memory relay. Calls are made for one device of one space, as with its
/// token. A refusal throws [RelayRefused].
abstract interface class SpaceRelay {
  /// `POST /v1/spaces`.
  Future<void> createSpace(
    Uint8List space,
    MembershipRecord genesis,
    List<KeyEnvelope> envelopes,
  );

  /// `GET /v1/spaces/{s}/log?after=n`: the records from index [from] on.
  Future<List<MembershipRecord>> log(Uint8List space, {int from = 0});

  /// `POST /v1/spaces/{s}/log`.
  Future<void> appendRecord(Uint8List space, MembershipRecord record);

  /// `POST /v1/spaces/{s}/keys`.
  Future<void> putEnvelopes(Uint8List space, List<KeyEnvelope> envelopes);

  /// `GET /v1/spaces/{s}/keys`, for [device].
  Future<List<KeyEnvelope>> envelopes(Uint8List space, Uint8List device);

  /// `POST /v1/spaces/{s}/batches`; the position given to it.
  Future<int> postBatch(Uint8List space, Uint8List batch);

  /// `GET /v1/spaces/{s}/batches?after=pos`.
  Future<List<(int, Uint8List)>> batches(Uint8List space, {int after = 0});

  /// `PUT /v1/spaces/{s}/blobs/{id}`: taken, or already there with the same
  /// bytes. Refused with `conflict` (other bytes under that id) or
  /// `too_large` (over the quota).
  Future<void> putBlob(Uint8List space, Uint8List id, Uint8List blob);

  /// `GET /v1/spaces/{s}/blobs/{id}`: the blob, or `null` (`404`).
  Future<Uint8List?> blob(Uint8List space, Uint8List id);

  /// `DELETE /v1/spaces/{s}/blobs/{id}`; `404` counts as done.
  Future<void> deleteBlob(Uint8List space, Uint8List id);

  /// `GET /v1/spaces/{s}/blobs`: every blob of the space, in id order.
  Future<List<RelayBlob>> blobs(Uint8List space);

  /// `GET /v1/spaces/{s}/head`.
  Future<RelayHead> head(Uint8List space);

  /// `PUT /v1/spaces/{s}/snapshot`.
  Future<void> putSnapshot(Uint8List space, Uint8List snapshot);

  /// `GET /v1/spaces/{s}/snapshot`: the latest, or `null` when the space
  /// has none.
  Future<Uint8List?> snapshot(Uint8List space);

  /// `POST /v1/invites`, with the token of [space].
  Future<void> createInvite(Uint8List space, Uint8List invite, Uint8List proof);

  /// `POST /v1/invites/{i}/claim`.
  Future<void> claimInvite(
    Uint8List invite,
    Uint8List proof,
    Uint8List nonce,
    Uint8List box,
  );

  /// `GET /v1/invites/{i}`, with the token of [space]: the claim, or `null`
  /// while it waits.
  Future<({Uint8List nonce, Uint8List box})?> invite(
    Uint8List space,
    Uint8List invite,
  );

  /// The space whose current recovery key has the device id [recovery],
  /// or `null`. A route this lot adds for recovery from the code alone
  /// (docs/protocol.md section 3.2, `GET /v1/recovery/{id}`).
  Future<Uint8List?> spaceOfRecovery(Uint8List recovery);
}

/// The relay refused a call (`403`, `404`, `409`...).
class RelayRefused implements Exception {
  const RelayRefused(this.code);

  final String code;

  @override
  String toString() => 'RelayRefused($code)';
}

/// The answer of `GET /v1/spaces/{s}/head`.
class RelayHead {
  const RelayHead({
    required this.pos,
    required this.log,
    required this.epoch,
    required this.snapshotCovers,
    required this.oldestPos,
    required this.usedBytes,
    required this.limitBytes,
    this.time,
    this.entitlement = Entitlement.notRequired,
  });

  final int pos;
  final int log;
  final int epoch;
  final int snapshotCovers;
  final int oldestPos;
  final int usedBytes;
  final int limitBytes;

  /// The clock of the relay when it answered (the `Date` header of the
  /// answer), or `null` when the relay did not send one: the time to age
  /// the blobs on the clock that stamped their `created` (docs/protocol.md
  /// section 2.9, "Orphans").
  final DateTime? time;

  /// What the relay asks of the space (docs/protocol.md section 3.5);
  /// [Entitlement.notRequired] when the head has none: a relay that asks for
  /// no payment.
  final Entitlement entitlement;

  factory RelayHead.fromJson(Map<String, Object?> json, {DateTime? time}) {
    int field(Object? v) =>
        v is int ? v : throw const RelayRefused('bad_answer');
    final usage = json['usage'];
    if (usage is! Map) throw const RelayRefused('bad_answer');
    return RelayHead(
      pos: field(json['pos']),
      log: field(json['log']),
      epoch: field(json['epoch']),
      snapshotCovers: field(json['snapshot_covers']),
      oldestPos: field(json['oldest_pos']),
      usedBytes: field(usage['bytes']),
      limitBytes: field(usage['limit']),
      time: time,
      entitlement: Entitlement.fromJson(json['entitlement']),
    );
  }
}

/// One blob of `GET /v1/spaces/{s}/blobs`.
class RelayBlob {
  const RelayBlob(this.id, this.size, this.created);

  final Uint8List id;
  final int size;
  final DateTime created;

  /// The latest `created` a [DateTime] holds, in seconds (8.64e15 ms).
  static const _maxSeconds = 8640000000000;

  factory RelayBlob.fromJson(Object? json) {
    if (json is! Map) throw const RelayRefused('bad_answer');
    final size = json['size'];
    final created = json['created'];
    // A time out of what a date holds is a relay answer that makes no
    // sense, not an error of the app.
    if (size is! int ||
        size < 0 ||
        created is! int ||
        created < 0 ||
        created > _maxSeconds) {
      throw const RelayRefused('bad_answer');
    }
    try {
      return RelayBlob(
        unb64(json['id'], length: 16, what: 'blob id'),
        size,
        DateTime.fromMillisecondsSinceEpoch(created * 1000, isUtc: true),
      );
    } on FormatRejected {
      throw const RelayRefused('bad_answer');
    }
  }
}
