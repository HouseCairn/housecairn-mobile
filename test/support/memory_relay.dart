// SPDX-License-Identifier: AGPL-3.0-only

// An in-memory relay for the family (docs/protocol.md section 3): the log,
// checked as a relay checks it before storing a record; the envelopes; the
// batches, checked as a relay does (device in the log and not removed, epoch
// current or the one before, signature); the invitations. It never decrypts.

import 'dart:typed_data';

import 'package:housecairn_mobile/core/crypto.dart';
import 'package:housecairn_mobile/sync/crypto/batch.dart';
import 'package:housecairn_mobile/sync/crypto/envelope.dart';
import 'package:housecairn_mobile/sync/crypto/wire.dart';
import 'package:housecairn_mobile/sync/family/membership.dart';
import 'package:housecairn_mobile/sync/family/space_relay.dart';

class _Space {
  _Space(this.state);

  final MembershipState state;
  final records = <MembershipRecord>[];
  final envelopes = <KeyEnvelope>[];
  final batches = <(int, Uint8List)>[];
  final blobs = <String, Uint8List>{};
}

/// The relay went down during [call]; nothing of the call was done.
class RelayDown implements Exception {
  const RelayDown(this.call);

  final String call;

  @override
  String toString() => 'RelayDown($call)';
}

class MemoryRelay implements SpaceRelay {
  MemoryRelay(this.crypto);

  final Crypto crypto;
  final _spaces = <String, _Space>{};
  final _invites =
      <String, (Uint8List proof, ({Uint8List nonce, Uint8List box})?)>{};

  _Space _space(Uint8List space) =>
      _spaces[b64(space)] ?? (throw const RelayRefused('not_found'));

  /// Calls that fail once, before doing anything, as a relay that goes
  /// down part way (a `5xx`, a lost connection): `putEnvelopes`, or
  /// `appendRecord:<type>` for a record of that type.
  final failNext = <String>{};

  /// Envelopes this relay does not give yet, as a relay slow to serve them.
  bool Function(KeyEnvelope envelope)? withhold;

  void _maybeFail(String call) {
    if (failNext.remove(call)) throw RelayDown(call);
  }

  /// Stores [batch] without the relay's checks: what a compromised relay
  /// could serve to the phones.
  void inject(Uint8List space, Uint8List batch) {
    final s = _space(space);
    s.batches.add((s.batches.length + 1, batch));
  }

  /// Every batch stored, for the tests.
  List<Uint8List> allBatches(Uint8List space) => [
    for (final (_, b) in _space(space).batches) b,
  ];

  @override
  Future<void> createSpace(
    Uint8List space,
    MembershipRecord genesis,
    List<KeyEnvelope> envelopes,
  ) async {
    if (_spaces.containsKey(b64(space))) throw const RelayRefused('conflict');
    final MembershipState state;
    try {
      state = MembershipLog.verify(crypto, space, [genesis]);
    } on FormatRejected {
      throw const RelayRefused('forbidden');
    }
    _spaces[b64(space)] = _Space(state)
      ..records.add(genesis)
      ..envelopes.addAll(envelopes);
  }

  @override
  Future<List<MembershipRecord>> log(Uint8List space, {int from = 0}) async =>
      _space(space).records.skip(from).toList();

  @override
  Future<void> appendRecord(Uint8List space, MembershipRecord record) async {
    _maybeFail('appendRecord:${record.type}');
    final s = _space(space);
    if (record.n != s.records.length) throw const RelayRefused('conflict');
    try {
      MembershipLog.apply(crypto, s.state, record);
    } on FormatRejected {
      throw const RelayRefused('forbidden');
    }
    s.records.add(record);
  }

  @override
  Future<void> putEnvelopes(
    Uint8List space,
    List<KeyEnvelope> envelopes,
  ) async {
    _maybeFail('putEnvelopes');
    _space(space).envelopes.addAll(envelopes);
  }

  @override
  Future<List<KeyEnvelope>> envelopes(Uint8List space, Uint8List device) async {
    final s = _space(space);
    final d = s.state.device(device);
    // A removed device gets nothing (the relay refuses its token).
    if (d == null || d.removed) throw const RelayRefused('unauthorized');
    return [
      for (final e in s.envelopes)
        if (sameBytes(e.device, device) && !(withhold?.call(e) ?? false)) e,
    ];
  }

  @override
  Future<int> postBatch(Uint8List space, Uint8List batch) async {
    final s = _space(space);
    final header = Batch.peek(batch);
    final d = s.state.device(header.device);
    if (d == null || d.removed) throw const RelayRefused('forbidden');
    if (header.epoch != s.state.epoch && header.epoch != s.state.epoch - 1) {
      throw const RelayRefused('conflict');
    }
    final signed = Uint8List.sublistView(batch, 0, batch.length - 64);
    if (!crypto.verify(
      publicKey: d.signPublicKey,
      message: signed,
      signature: Uint8List.sublistView(batch, batch.length - 64),
    )) {
      throw const RelayRefused('bad_request');
    }
    final pos = s.batches.length + 1;
    s.batches.add((pos, batch));
    return pos;
  }

  @override
  Future<List<(int, Uint8List)>> batches(
    Uint8List space, {
    int after = 0,
  }) async => [
    for (final b in _space(space).batches)
      if (b.$1 > after) b,
  ];

  /// Blob uploads this relay refuses as over the quota (`413`).
  bool full = false;

  /// Every blob stored, for the tests.
  Map<String, Uint8List> allBlobs(Uint8List space) => _space(space).blobs;

  @override
  Future<void> putBlob(Uint8List space, Uint8List id, Uint8List blob) async {
    final s = _space(space);
    // The relay checks the magic and the size, never the content.
    if (blob.length < 4 || String.fromCharCodes(blob.sublist(0, 4)) != 'HCF1') {
      throw const RelayRefused('bad_request');
    }
    final known = s.blobs[b64(id)];
    if (known != null) {
      if (!sameBytes(known, blob)) throw const RelayRefused('conflict');
      return;
    }
    if (full) throw const RelayRefused('too_large');
    s.blobs[b64(id)] = Uint8List.fromList(blob);
  }

  @override
  Future<Uint8List?> blob(Uint8List space, Uint8List id) async =>
      _space(space).blobs[b64(id)];

  @override
  Future<void> deleteBlob(Uint8List space, Uint8List id) async {
    _space(space).blobs.remove(b64(id));
  }

  /// Puts [blob] under [id] without the relay's checks: a relay that swaps
  /// or changes blobs.
  void forgeBlob(Uint8List space, Uint8List id, Uint8List blob) {
    _space(space).blobs[b64(id)] = blob;
  }

  @override
  Future<void> createInvite(
    Uint8List space,
    Uint8List invite,
    Uint8List proof,
  ) async {
    _invites[b64(invite)] = (proof, null);
  }

  @override
  Future<void> claimInvite(
    Uint8List invite,
    Uint8List proof,
    Uint8List nonce,
    Uint8List box,
  ) async {
    final entry = _invites[b64(invite)];
    if (entry == null || entry.$2 != null || !sameBytes(entry.$1, proof)) {
      throw const RelayRefused('not_found');
    }
    _invites[b64(invite)] = (entry.$1, (nonce: nonce, box: box));
  }

  @override
  Future<({Uint8List nonce, Uint8List box})?> invite(
    Uint8List space,
    Uint8List invite,
  ) async {
    final entry = _invites[b64(invite)];
    if (entry == null) throw const RelayRefused('not_found');
    return entry.$2;
  }

  /// Replaces the claim of [invite], as a relay that took over the request.
  void forgeClaim(Uint8List invite, Uint8List nonce, Uint8List box) {
    final entry = _invites[b64(invite)]!;
    _invites[b64(invite)] = (entry.$1, (nonce: nonce, box: box));
  }

  @override
  Future<Uint8List?> spaceOfRecovery(Uint8List recovery) async {
    for (final s in _spaces.values) {
      if (sameBytes(s.state.recovery.id, recovery)) return s.state.space;
    }
    return null;
  }
}
