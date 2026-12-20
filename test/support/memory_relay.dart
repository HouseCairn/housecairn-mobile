// SPDX-License-Identifier: AGPL-3.0-only

// An in-memory relay for the family (docs/protocol.md section 3): the log,
// checked as a relay checks it before storing a record; the envelopes; the
// batches, checked as a relay does (device in the log and not removed, epoch
// current or the one before, signature); the invitations. It never decrypts.

import 'dart:async';
import 'dart:typed_data';

import 'package:housecairn_mobile/core/crypto.dart';
import 'package:housecairn_mobile/sync/crypto/batch.dart';
import 'package:housecairn_mobile/sync/crypto/envelope.dart';
import 'package:housecairn_mobile/sync/crypto/snapshot.dart';
import 'package:housecairn_mobile/sync/crypto/wire.dart';
import 'package:housecairn_mobile/sync/family/entitlement.dart';
import 'package:housecairn_mobile/sync/family/membership.dart';
import 'package:housecairn_mobile/sync/family/relay_transport.dart'
    show
        RelayPaymentRequired,
        RelayQuotaExceeded,
        RelayRateLimited,
        RelaySnapshotNeeded;
import 'package:housecairn_mobile/sync/family/space_relay.dart';
import 'package:housecairn_mobile/sync/push/push_wake.dart';

class _Space {
  _Space(this.state);

  final MembershipState state;
  final records = <MembershipRecord>[];
  final envelopes = <KeyEnvelope>[];
  final batches = <(int, Uint8List)>[];
  final blobs = <String, Uint8List>{};

  /// When each blob arrived.
  final created = <String, DateTime>{};

  /// The snapshots kept, the one served first (greatest `covers`, then the
  /// latest), at most two (docs/protocol.md section 3.3, "Retention").
  final snapshots = <(int covers, Uint8List bytes)>[];

  /// The batches up to this position are gone (`410` below it).
  int oldestPos = 0;

  /// The last position given.
  int pos = 0;

  int get usedBytes =>
      batches.fold<int>(0, (n, b) => n + b.$2.length) +
      snapshots.fold<int>(0, (n, s) => n + s.$2.length) +
      blobs.values.fold<int>(0, (n, b) => n + b.length);
}

/// The relay went down during [call]; nothing of the call was done.
class RelayDown implements Exception {
  const RelayDown(this.call);

  final String call;

  @override
  String toString() => 'RelayDown($call)';
}

class MemoryRelay implements SpaceRelay, PushRelay, EntitlementRelay {
  MemoryRelay(this.crypto, {DateTime Function()? now})
    : now = now ?? DateTime.now;

  final Crypto crypto;

  /// The relay's clock, for the `created` of the blobs.
  DateTime Function() now;

  /// The quota of a space, in bytes (2 GiB by default, section 3.3).
  int limitBytes = 2 * 1024 * 1024 * 1024;

  /// Calls made, by name, for the tests that count them.
  final calls = <String>[];

  /// The push target of each space (lot 6e4b), as `PUT …/push` left it.
  final pushTargets = <String, PushTarget>{};

  @override
  Future<void> setPush(Uint8List space, PushTarget target) async {
    _gate();
    calls.add('setPush');
    pushTargets[b64(space)] = target;
  }

  @override
  Future<void> clearPush(Uint8List space) async {
    _gate();
    calls.add('clearPush');
    pushTargets.remove(b64(space));
  }

  /// What the head of every space says of the subscription (lot 7). While
  /// the relay asks for payment ([Entitlement.required]) and the state is
  /// not paid, it answers `402` to what a phone sends (batches, blobs,
  /// snapshots), as the relay of the contract does.
  Entitlement entitlement = Entitlement.notRequired;

  void _gatePayment() {
    if (entitlement.readOnly) throw const RelayPaymentRequired();
  }

  /// The proofs the relay took, by the text that stands for them, with the
  /// space each is attached to (`409` for another one).
  final proofSpaces = <String, String>{};

  /// What `POST …/entitlement` answers next, one per call, before it checks
  /// anything: a refusal (`400`, `409`) or an answer.
  final entitlementAnswers = <Object>[];

  /// The state a purchase makes, and its end, for the next accepted proof.
  EntitlementState purchaseState = EntitlementState.active;
  DateTime? purchaseEnds;

  /// While set, `POST …/entitlement` does not answer until it completes:
  /// a relay that is slow.
  Completer<void>? entitlementGate;

  /// The entitlement calls under way now, and the most there were at once.
  int entitlementInFlight = 0;
  int entitlementMostInFlight = 0;

  @override
  Future<EntitlementAnswer> sendEntitlement(
    Uint8List space,
    EntitlementProof proof,
  ) async {
    calls.add('entitlement');
    entitlementInFlight++;
    if (entitlementInFlight > entitlementMostInFlight) {
      entitlementMostInFlight = entitlementInFlight;
    }
    try {
      await entitlementGate?.future;
      return await _answerEntitlement(space, proof);
    } finally {
      entitlementInFlight--;
    }
  }

  Future<EntitlementAnswer> _answerEntitlement(
    Uint8List space,
    EntitlementProof proof,
  ) async {
    if (entitlementAnswers.isNotEmpty) {
      final next = entitlementAnswers.removeAt(0);
      if (next is Exception) throw next;
      return next as EntitlementAnswer;
    }
    _space(space);
    final key = switch (proof) {
      AppleProof(:final jws) => 'apple:$jws',
      GoogleProof(:final token) => 'google:$token',
    };
    if (key.contains('.bad.') || key.endsWith(':bad')) {
      throw const RelayRefused('bad_request');
    }
    final held = proofSpaces[key];
    if (held != null && held != b64(space)) {
      throw const RelayRefused('conflict');
    }
    proofSpaces[key] = b64(space);
    entitlement = Entitlement(
      required: true,
      state: purchaseState,
      expires: purchaseEnds,
    );
    return EntitlementAnswer(state: purchaseState, expires: purchaseEnds);
  }

  final _spaces = <String, _Space>{};
  final _invites =
      <String, (Uint8List proof, ({Uint8List nonce, Uint8List box})?)>{};

  /// What every call that reads or writes a space throws while it is set,
  /// as a relay that does not answer.
  Object? down;

  /// While set, `batches` and `head` wait for it: a round that is in flight
  /// and stays so until the test completes it.
  Completer<void>? hold;

  /// Forgets the invitations, as a relay that kept them 15 minutes.
  void expireInvites() => _invites.clear();

  void _gate() {
    if (down case final error?) throw error;
  }

  _Space _space(Uint8List space) {
    _gate();
    return _spaces[b64(space)] ?? (throw const RelayRefused('not_found'));
  }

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
    s.batches.add((++s.pos, batch));
  }

  /// Calls done whose answer is lost once, as a connection cut after the
  /// relay stored what it was sent: `postBatch`, `putBlob`.
  final loseAnswer = <String>{};

  void _maybeLose(String call) {
    if (loseAnswer.remove(call)) throw RelayDown(call);
  }

  /// The retention of the relay run now (section 3.3): the batches up to
  /// [upTo] go, and a pull after a position before it answers `410`.
  void dropBatches(Uint8List space, int upTo) {
    final s = _space(space);
    s.batches.removeWhere((b) => b.$1 <= upTo);
    if (upTo > s.oldestPos) s.oldestPos = upTo;
  }

  /// Ages the blob [id] by [age], as if it had come that long ago.
  void ageBlob(Uint8List space, Uint8List id, Duration age) {
    final s = _space(space);
    s.created[b64(id)] = s.created[b64(id)]!.subtract(age);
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
    _gate();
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
    _gatePayment();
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
    // The same (device, seq): the same position for the same bytes, a
    // conflict for others (section 3.3).
    for (final (pos, stored) in s.batches) {
      final h = Batch.peek(stored);
      if (sameBytes(h.device, header.device) && h.seq == header.seq) {
        if (!sameBytes(stored, batch)) throw const RelayRefused('conflict');
        calls.add('postBatch:again');
        return pos;
      }
    }
    if (s.usedBytes + batch.length > limitBytes) {
      throw const RelayQuotaExceeded();
    }
    final pos = ++s.pos;
    s.batches.add((pos, batch));
    calls.add('postBatch');
    _maybeLose('postBatch');
    return pos;
  }

  /// Seconds a `429` asks to wait on the next pull of batches, once.
  int? busyNext;

  @override
  Future<List<(int, Uint8List)>> batches(
    Uint8List space, {
    int after = 0,
  }) async {
    calls.add('batches');
    await hold?.future;
    final busy = busyNext;
    if (busy != null) {
      busyNext = null;
      throw RelayRateLimited(retryAfter: busy);
    }
    final s = _space(space);
    if (after < s.oldestPos) throw const RelaySnapshotNeeded();
    final page = [
      for (final b in s.batches)
        if (b.$1 > after) b,
    ];
    await holdPage?.future;
    return page;
  }

  /// While set, `batches` reads its page, then waits for it: a round that
  /// pulled a page and has not applied it yet, while the test goes on.
  Completer<void>? holdPage;

  @override
  Future<RelayHead> head(Uint8List space) async {
    await hold?.future;
    final s = _space(space);
    return RelayHead(
      pos: s.pos,
      log: s.records.length,
      epoch: s.state.epoch,
      snapshotCovers: s.snapshots.isEmpty ? 0 : s.snapshots.first.$1,
      oldestPos: s.oldestPos,
      usedBytes: s.usedBytes,
      limitBytes: limitBytes,
      time: sendsDate ? now() : null,
      entitlement: entitlement,
    );
  }

  /// Whether the answer of `head` carries the relay's clock (the `Date`
  /// header of a real relay).
  bool sendsDate = true;

  /// Refusals `putBlob` gives next, one per call, before it takes a blob
  /// (a `429`, a `503`).
  final putBlobErrors = <RelayRefused>[];

  @override
  Future<void> putSnapshot(Uint8List space, Uint8List snapshot) async {
    final s = _space(space);
    _gatePayment();
    final header = Snapshot.peek(snapshot);
    final d = s.state.device(header.device);
    if (d == null || d.removed) throw const RelayRefused('forbidden');
    if (!crypto.verify(
      publicKey: d.signPublicKey,
      message: Uint8List.sublistView(snapshot, 0, snapshot.length - 64),
      signature: Uint8List.sublistView(snapshot, snapshot.length - 64),
    )) {
      throw const RelayRefused('bad_request');
    }
    if (header.covers > s.pos) throw const RelayRefused('bad_request');
    if (s.snapshots.any((k) => sameBytes(k.$2, snapshot))) return;
    if (s.usedBytes + snapshot.length > limitBytes) {
      calls.add('putSnapshot:refused');
      throw const RelayQuotaExceeded();
    }
    calls.add('putSnapshot');
    // The latest first among equal covers; two kept.
    final at = s.snapshots.indexWhere((k) => k.$1 <= header.covers);
    s.snapshots.insert(at < 0 ? s.snapshots.length : at, (
      header.covers,
      Uint8List.fromList(snapshot),
    ));
    while (s.snapshots.length > 2) {
      s.snapshots.removeLast();
    }
  }

  @override
  Future<Uint8List?> snapshot(Uint8List space) async {
    final s = _space(space);
    return s.snapshots.isEmpty ? null : s.snapshots.first.$2;
  }

  @override
  Future<List<RelayBlob>> blobs(Uint8List space) async {
    final s = _space(space);
    final ids = s.blobs.keys.map((k) => unb64(k, length: 16)).toList()
      ..sort((a, b) {
        for (var i = 0; i < 16; i++) {
          if (a[i] != b[i]) return a[i] - b[i];
        }
        return 0;
      });
    return [
      for (final id in ids)
        RelayBlob(id, s.blobs[b64(id)]!.length, s.created[b64(id)]!),
    ];
  }

  /// Blob uploads this relay refuses as over the quota (`413`).
  bool full = false;

  /// Every blob stored, for the tests.
  Map<String, Uint8List> allBlobs(Uint8List space) => _space(space).blobs;

  @override
  Future<void> putBlob(Uint8List space, Uint8List id, Uint8List blob) async {
    _gatePayment();
    final s = _space(space);
    if (putBlobErrors.isNotEmpty) throw putBlobErrors.removeAt(0);
    // The relay checks the magic and the size, never the content.
    if (blob.length < 4 || String.fromCharCodes(blob.sublist(0, 4)) != 'HCF1') {
      throw const RelayRefused('bad_request');
    }
    final known = s.blobs[b64(id)];
    if (known != null) {
      if (!sameBytes(known, blob)) throw const RelayRefused('conflict');
      return;
    }
    if (full || s.usedBytes + blob.length > limitBytes) {
      throw const RelayQuotaExceeded();
    }
    s.blobs[b64(id)] = Uint8List.fromList(blob);
    s.created[b64(id)] = now();
    calls.add('putBlob');
    _maybeLose('putBlob');
  }

  @override
  Future<Uint8List?> blob(Uint8List space, Uint8List id) async =>
      _space(space).blobs[b64(id)];

  @override
  Future<void> deleteBlob(Uint8List space, Uint8List id) async {
    final s = _space(space);
    s.blobs.remove(b64(id));
    s.created.remove(b64(id));
    calls.add('deleteBlob');
  }

  /// Puts [blob] under [id] without the relay's checks: a relay that swaps
  /// or changes blobs.
  void forgeBlob(Uint8List space, Uint8List id, Uint8List blob) {
    final s = _space(space);
    s.blobs[b64(id)] = blob;
    s.created[b64(id)] ??= now();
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
    _gate();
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
    _gate();
    for (final s in _spaces.values) {
      if (sameBytes(s.state.recovery.id, recovery)) return s.state.space;
    }
    return null;
  }
}
