// SPDX-License-Identifier: AGPL-3.0-only

import 'dart:typed_data';

import '../crypto/envelope.dart';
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
