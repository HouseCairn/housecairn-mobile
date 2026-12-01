// SPDX-License-Identifier: AGPL-3.0-only

import 'dart:typed_data';

import '../../core/crypto.dart';
import '../crypto/batch.dart';
import '../crypto/envelope.dart';
import '../crypto/keys.dart';
import '../crypto/snapshot.dart';
import '../crypto/wire.dart';
import 'invitation.dart';
import 'membership.dart';
import 'recovery.dart';
import 'space_relay.dart';

/// The HLC text of [time] with a counter of 0 (docs/protocol.md section 1).
String hlcOf(DateTime time) =>
    (time.millisecondsSinceEpoch << 16).toRadixString(16).padLeft(16, '0');

/// One phone's view of the family space (docs/adr/0004 and
/// docs/protocol.md sections 2.3 to 2.7): its device keys, the verified
/// membership log, the epoch keys it holds, and the batches it seals and
/// opens. Started, joined or recovered from Settings, and kept by
/// `FamilyLink` between two starts (lot 6e3).
class FamilyDevice {
  FamilyDevice._(
    this.crypto,
    this.relay,
    this.space,
    this.id,
    this.keys,
    this.state, {
    required this.now,
  });

  final Crypto crypto;
  final SpaceRelay relay;
  final Uint8List space;
  final Uint8List id;
  final DeviceKeys keys;
  MembershipState state;
  final DateTime Function() now;

  /// The epoch keys this phone holds, by epoch.
  final epochKeys = <int, EpochKey>{};

  /// The `seq` of this phone's last batch.
  int seq = 0;

  /// The highest `seq` merged of each device, by `b64` id: the `last_seq`
  /// of a `remove` this phone signs.
  final merged = <String, int>{};

  String get _clock => hlcOf(now());

  bool get isAdmin => state.isAdmin(id);

  /// Creates a space: the genesis record with this phone and a new recovery
  /// code, the key of epoch 1 sealed for both. Returns the phone and the
  /// code the person must write down.
  static Future<(FamilyDevice, RecoveryCode)> create(
    Crypto crypto,
    SpaceRelay relay, {
    required Uint8List id,
    required DeviceKeys keys,
    required DateTime Function() now,
  }) async {
    final space = crypto.randomBytes(16);
    final code = RecoveryCode.random(crypto);
    final recovery = code.member(crypto);
    final genesis = MembershipRecord.sign(
      crypto,
      space: space,
      n: 0,
      previous: null,
      by: id,
      type: MembershipRecord.genesis,
      clock: hlcOf(now()),
      extra: {
        'device': MembershipLog.deviceJson(
          id,
          keys.sign.publicKey,
          keys.box.publicKey,
        ),
        'recovery': MembershipLog.deviceJson(
          recovery.id,
          recovery.keys.sign.publicKey,
          recovery.keys.box.publicKey,
        ),
      },
      signSecretKey: keys.sign.secretKey,
    );
    final state = MembershipLog.verify(crypto, space, [genesis]);
    final phone = FamilyDevice._(
      crypto,
      relay,
      space,
      id,
      keys,
      state,
      now: now,
    );
    final epoch = EpochKey.random(crypto, 1);
    phone.epochKeys[1] = epoch;
    await relay.createSpace(
      space,
      genesis,
      phone._sealFor(state.recipients, [epoch]),
    );
    return (phone, code);
  }

  /// A phone that joined [space] (after [JoiningPhone.join]) or a new install
  /// restored by a recovery code: reads and verifies the log, then opens
  /// its envelopes. Throws [FormatRejected] when the log is not valid or
  /// does not hold the device [id] with these keys.
  static Future<FamilyDevice> open(
    Crypto crypto,
    SpaceRelay relay, {
    required Uint8List space,
    required Uint8List id,
    required DeviceKeys keys,
    required DateTime Function() now,
  }) async => _openFrom(
    crypto,
    relay,
    await relay.log(space),
    space: space,
    id: id,
    keys: keys,
    now: now,
  );

  /// [open] over the [records] already read.
  static Future<FamilyDevice> _openFrom(
    Crypto crypto,
    SpaceRelay relay,
    List<MembershipRecord> records, {
    required Uint8List space,
    required Uint8List id,
    required DeviceKeys keys,
    required DateTime Function() now,
  }) async {
    final state = MembershipLog.verify(crypto, space, records);
    final me = state.device(id);
    if (me == null ||
        me.removed ||
        !sameBytes(me.signPublicKey, keys.sign.publicKey) ||
        !sameBytes(me.boxPublicKey, keys.box.publicKey)) {
      throw const FormatRejected('this phone is not in the log');
    }
    final phone = FamilyDevice._(
      crypto,
      relay,
      space,
      id,
      keys,
      state,
      now: now,
    );
    await phone.refreshKeys();
    await phone._heal(keys: false);
    return phone;
  }

  /// A new install from the recovery [code] alone, in one flow (lot 5b2):
  /// finds the space of the code on the relay, adds a new device for this
  /// phone, signed by the recovery key (an admin), with every epoch key the
  /// recovery key holds, and makes it an admin. Then this phone removes each
  /// device of [lost] (the phone that was lost or replaced), which rotates
  /// the epoch: a lost device opens no batch made after. Its batches already
  /// on the relay stay valid up to the highest `seq` of it found there.
  ///
  /// [relay] speaks for this phone. Over HTTP a client holds the token of
  /// one device, so the records the recovery key signs go through a client
  /// of their own, [relayOf] the recovery member's id and keys (a
  /// `RelayTransport` for that device); without it, [relay] is used for
  /// both (the in-memory relay of the tests).
  static Future<FamilyDevice> recover(
    Crypto crypto,
    SpaceRelay relay,
    RecoveryCode code, {
    required Uint8List id,
    required DeviceKeys keys,
    required DateTime Function() now,
    List<Uint8List> lost = const [],
    SpaceRelay Function(Uint8List id, DeviceKeys keys)? relayOf,
  }) async {
    final recovery = code.member(crypto);
    final space = await relay.spaceOfRecovery(recovery.id);
    if (space == null) throw const RelayRefused('not_found');
    final asRecovery = await open(
      crypto,
      relayOf?.call(recovery.id, recovery.keys) ?? relay,
      space: space,
      id: recovery.id,
      keys: recovery.keys,
      now: now,
    );
    if (asRecovery.state.device(id) == null) {
      await asRecovery._admit(
        JoinRequest(
          signPublicKey: keys.sign.publicKey,
          boxPublicKey: keys.box.publicKey,
          device: id,
          name: '',
        ),
      );
    } else {
      // A recovery stopped part way: the device is there, its keys again.
      await asRecovery.reseal(id);
    }
    if (!asRecovery.state.isAdmin(id)) {
      await asRecovery.setAdmin(id, admin: true);
    }
    final phone = await open(
      crypto,
      relay,
      space: space,
      id: id,
      keys: keys,
      now: now,
    );
    for (final device in lost) {
      final d = phone.state.device(device);
      if (d == null || d.removed || sameBytes(device, id)) continue;
      // This phone has merged nothing yet: the lost phone's batches that
      // its own key signed on the relay are the ones it sent.
      await phone.remove(device, lastSeq: await phone._lastSeqOnRelay(device));
    }
    return phone;
  }

  /// The highest `seq` of [device] among the batches on the relay that its
  /// key signed: the `last_seq` of a `remove` signed by a phone that has not
  /// merged them yet (a phone just restored), so that the batches the lost
  /// phone sent before stay valid. The relay cannot make one up: each is
  /// checked against the device's key.
  ///
  /// When the relay no longer holds the batches from the start (`410`, its
  /// retention dropped those a snapshot covers), the count starts from the
  /// latest snapshot, as a pull does: its `vv` names the highest `seq` of
  /// each device it merged, and it is read only if it opens (signed by a
  /// device of the log, under an epoch key this phone holds). Then every
  /// page of batches after its `covers`.
  Future<int> _lastSeqOnRelay(Uint8List device) async {
    final d = state.device(device);
    if (d == null) return 0;
    var last = 0;
    var after = 0;
    while (true) {
      final List<(int, Uint8List)> page;
      try {
        page = await relay.batches(space, after: after);
      } on RelayRefused catch (e) {
        // `410` (RelaySnapshotNeeded) once: from the snapshot.
        if (e.code != 'gone' || after != 0) rethrow;
        final from = await _snapshotStart();
        if (from == null) rethrow;
        last = from.vv[b64(device)] ?? 0;
        after = from.covers;
        continue;
      }
      // An empty page is the end; one that does not move on as well.
      if (page.isEmpty || page.last.$1 <= after) return last;
      for (final (_, bytes) in page) {
        final BatchHeader header;
        try {
          header = Batch.peek(bytes);
        } on FormatRejected {
          continue;
        }
        if (!sameBytes(header.device, device) || header.seq <= last) continue;
        if (bytes.length < 64) continue;
        if (crypto.verify(
          publicKey: d.signPublicKey,
          message: Uint8List.sublistView(bytes, 0, bytes.length - 64),
          signature: Uint8List.sublistView(bytes, bytes.length - 64),
        )) {
          last = header.seq;
        }
      }
      after = page.last.$1;
    }
  }

  /// The `covers` and `vv` of the latest snapshot of the relay, or `null`
  /// when there is none or it does not open for this phone.
  Future<({int covers, Map<String, int> vv})?> _snapshotStart() async {
    final bytes = await relay.snapshot(space);
    if (bytes == null) return null;
    try {
      final header = Snapshot.peek(bytes);
      final signer = state.device(header.device);
      final key = epochKeys[header.epoch];
      if (signer == null || key == null) return null;
      final opened = Snapshot.open(
        crypto,
        bytes,
        space: space,
        signPublicKey: signer.signPublicKey,
        snapshotKey: key.snapshotKey(crypto),
      );
      return (covers: opened.header.covers, vv: opened.header.vv);
    } on FormatRejected {
      return null;
    }
  }

  /// Reads the records after those this phone has and applies them, each
  /// verified. A record that is not valid stops the reading: the state
  /// stays at the last valid one. An admin phone then repairs a rotation
  /// stopped part way ([_heal]).
  Future<void> refreshLog() async {
    final records = await relay.log(space, from: state.length);
    for (final r in records) {
      MembershipLog.apply(crypto, state, r);
    }
    await _heal();
  }

  /// Whether this phone holds the key of the current epoch, without which
  /// it can seal nothing.
  bool get holdsCurrentKey => epochKeys.containsKey(state.epoch);

  /// Repairs what a rotation stopped part way left (docs/protocol.md
  /// section 2.5): an admin phone that holds no key of the current epoch,
  /// or that sees a device removed during it, rotates. When another admin
  /// rotates at the same time, the relay refuses one of the two records
  /// (`conflict`); the next reading of the log finds nothing to repair.
  Future<void> _heal({bool keys = true}) async {
    if (!isAdmin) return;
    if (keys) await refreshKeys();
    final removedNow = state.devices.values.any(
      (d) => d.removed && d.removedAtEpoch == state.epoch,
    );
    if (holdsCurrentKey && !removedNow) return;
    try {
      await rotate();
    } on RelayRefused catch (e) {
      if (e.code != 'conflict') rethrow;
    }
  }

  /// Opens the envelopes of this phone: each signed by a device that is an
  /// admin in the log, for this device, of an epoch the log has reached,
  /// and from epoch 2 on holding the key the epoch's record names by its
  /// `kc` (an envelope of a rotation stopped before its record is ignored).
  Future<void> refreshKeys() async {
    for (final e in await relay.envelopes(space, id)) {
      if (epochKeys.containsKey(e.epoch) || e.epoch > state.epoch) continue;
      final signer = state.device(e.by);
      final trusted =
          sameBytes(e.by, state.recovery.id) ||
          (signer != null && signer.signsEnvelopeOf(e.epoch));
      if (signer == null || !trusted) continue;
      final EpochKey key;
      try {
        key = e.open(
          crypto,
          space: space,
          device: id,
          signerPublicKey: signer.signPublicKey,
          boxKeys: keys.box,
        );
      } on FormatRejected {
        continue;
      }
      final check = state.epochChecks[e.epoch];
      if (check != null && !sameBytes(key.check(crypto), check)) continue;
      epochKeys[e.epoch] = key;
    }
  }

  /// The record [type] signed by this phone as the next one of the log,
  /// checked here first, as the relay and every phone will check it, on a
  /// copy of the state: [_commit] applies it once the relay took it.
  MembershipRecord _record(String type, Map<String, Object?> extra) {
    final record = MembershipRecord.sign(
      crypto,
      space: space,
      n: state.length,
      previous: state.last,
      by: id,
      type: type,
      clock: _clock,
      extra: extra,
      signSecretKey: keys.sign.secretKey,
    );
    MembershipLog.apply(crypto, state.copy(), record);
    return record;
  }

  /// Sends [record] to the relay, then applies it: a record the relay did
  /// not take leaves the state of this phone as the log is.
  Future<void> _commit(MembershipRecord record) async {
    await relay.appendRecord(space, record);
    MembershipLog.apply(crypto, state, record);
  }

  Future<MembershipRecord> _append(
    String type,
    Map<String, Object?> extra,
  ) async {
    final record = _record(type, extra);
    await _commit(record);
    return record;
  }

  List<KeyEnvelope> _sealFor(List<MemberDevice> devices, List<EpochKey> keys) =>
      [
        for (final d in devices)
          for (final k in keys)
            KeyEnvelope.seal(
              crypto,
              space: space,
              key: k,
              device: d.id,
              boxPublicKey: d.boxPublicKey,
              by: id,
              signSecretKey: this.keys.sign.secretKey,
            ),
      ];

  /// An invitation for a new phone, registered with the relay by its proof.
  Future<Invitation> invite(String relayAddress) async {
    final invitation = Invitation.create(
      crypto,
      relay: relayAddress,
      space: space,
      inviterSignPublicKey: keys.sign.publicKey,
    );
    await relay.createInvite(
      space,
      invitation.invite,
      invitation.proof(crypto),
    );
    return invitation;
  }

  /// The request of the phone that scanned [invitation], with the code the
  /// joining phone shows, or `null` while none came.
  Future<JoinClaim?> request(Invitation invitation) async {
    final claim = await relay.invite(space, invitation.invite);
    if (claim == null) return null;
    final request = invitation.openRequest(crypto, claim.nonce, claim.box);
    return JoinClaim._(
      request,
      invitation,
      invitation.shortCode(crypto, request),
    );
  }

  /// Adds the phone of [claim] once the person typed the six-digit code the
  /// joining phone shows: [typed] must be that code, or nothing is done and
  /// [WrongCode] is thrown, so that the confirmation does not rest on a
  /// screen alone (lot 5b2). Then an `add` record, and the key of every
  /// epoch this phone holds sealed for it (section 2.6: one envelope per
  /// device and per epoch). Called again for a phone the log already holds
  /// with the same keys (the envelopes did not reach the relay), it only
  /// seals the keys again.
  Future<void> admit(
    JoinClaim claim, {
    required String typed,
    String? member,
  }) async {
    final expected = claim.invitation.shortCode(crypto, claim.request);
    if (typed.trim() != expected) throw const WrongCode();
    await _admit(claim.request, member: member);
  }

  Future<void> _admit(JoinRequest request, {String? member}) async {
    final known = state.device(request.device);
    if (known == null) {
      await _append(MembershipRecord.add, {
        'device': MembershipLog.deviceJson(
          request.device,
          request.signPublicKey,
          request.boxPublicKey,
        ),
        'member': ?member,
      });
    } else if (known.removed ||
        !sameBytes(known.signPublicKey, request.signPublicKey) ||
        !sameBytes(known.boxPublicKey, request.boxPublicKey)) {
      throw const FormatRejected('device already in the log');
    }
    await reseal(request.device);
  }

  /// Seals for the device [device] of the log, not removed, the key of
  /// every epoch this phone holds: the end of [admit], and its repair when
  /// those envelopes did not reach the relay. An admin only.
  Future<void> reseal(Uint8List device) async {
    final d = state.device(device);
    if (d == null || d.removed) {
      throw const FormatRejected('device not in the log');
    }
    if (!isAdmin) throw const FormatRejected('signer is not an admin');
    final keys = [
      for (final e in epochKeys.keys.toList()..sort()) epochKeys[e]!,
    ];
    await relay.putEnvelopes(space, _sealFor([d], keys));
  }

  /// Removes the device [device] (a lost phone, a person who leaves), then
  /// rotates: its batches above the highest `seq` of it this phone merged
  /// are refused by every phone, and the new epoch key is sealed for every
  /// other device and the recovery key only. What it already holds cannot
  /// be taken back. When the rotation fails, an admin phone rotates at its
  /// next reading of the log ([refreshLog]).
  Future<void> remove(Uint8List device, {int? lastSeq}) async {
    await _append(MembershipRecord.remove, {
      'device': b64(device),
      'last_seq':
          lastSeq ?? (sameBytes(device, id) ? seq : merged[b64(device)] ?? 0),
    });
    // A phone that leaves by itself cannot rotate: an admin phone does.
    if (!sameBytes(device, id)) await rotate();
  }

  /// A new epoch, its key sealed for every device not removed and the
  /// recovery key. The envelopes go first, then the `epoch` record that
  /// names the key by its `kc`: once the record is in the log, every phone
  /// finds its key. A rotation stopped between the two leaves envelopes no
  /// record names, which phones ignore, and the log at the epoch before.
  Future<void> rotate() async {
    final next = state.epoch + 1;
    final key = EpochKey.random(crypto, next);
    final record = _record(MembershipRecord.epoch, {
      'epoch': next,
      'kc': b64(key.check(crypto)),
    });
    await relay.putEnvelopes(space, _sealFor(state.recipients, [key]));
    await _commit(record);
    epochKeys[next] = key;
  }

  /// A new recovery code: the old one signs nothing any more, and the epoch
  /// rotates so that it reads nothing new. The new recovery key also gets
  /// every earlier epoch key this phone holds, so that the code alone
  /// still reads every batch.
  Future<RecoveryCode> newRecoveryCode() async {
    final code = RecoveryCode.random(crypto);
    final recovery = code.member(crypto);
    await _append(MembershipRecord.recovery, {
      'recovery': MembershipLog.deviceJson(
        recovery.id,
        recovery.keys.sign.publicKey,
        recovery.keys.box.publicKey,
      ),
    });
    final keys = [
      for (final e in epochKeys.keys.toList()..sort()) epochKeys[e]!,
    ];
    await relay.putEnvelopes(space, _sealFor([state.recovery], keys));
    await rotate();
    return code;
  }

  /// Purges the home [home] (docs/protocol.md section 2.2): an admin only.
  Future<void> purge(String home) =>
      _append(MembershipRecord.purge, {'home': home});

  /// Grants or withdraws admin to [device].
  Future<void> setAdmin(Uint8List device, {required bool admin}) =>
      _append(MembershipRecord.admin, {'device': b64(device), 'admin': admin});

  /// Seals [ops] as the next batch of this phone, in the current epoch.
  Uint8List seal(List<Object?> ops, {required int sv}) {
    final epoch = epochKeys[state.epoch];
    if (epoch == null) throw StateError('no key for the current epoch');
    // Throws [ArgumentError] over 256 KiB, before the number is taken.
    final bytes = Batch.encode(
      crypto,
      header: BatchHeader(
        space: space,
        epoch: state.epoch,
        device: id,
        seq: seq + 1,
        sv: sv,
      ),
      ops: ops,
      batchKey: epoch.batchKey(crypto),
      signSecretKey: keys.sign.secretKey,
    );
    seq += 1;
    return bytes;
  }

  /// Opens a batch of the relay, after the checks of docs/protocol.md
  /// section 2.3: the device is in the log, not removed or within its
  /// `last_seq`, the signature is its key's, and this phone holds the key
  /// of the batch's epoch. Throws [FormatRejected].
  Batch openBatch(Uint8List bytes) {
    final header = Batch.peek(bytes);
    if (!state.acceptsBatch(header.device, header.seq)) {
      throw const FormatRejected('batch of a removed device');
    }
    final device = state.device(header.device)!;
    final epoch = epochKeys[header.epoch];
    if (epoch == null) throw const FormatRejected('no key for the epoch');
    final batch = Batch.open(
      crypto,
      bytes,
      space: space,
      signPublicKey: device.signPublicKey,
      batchKey: epoch.batchKey(crypto),
    );
    final key = b64(header.device);
    if ((merged[key] ?? 0) < header.seq) merged[key] = header.seq;
    return batch;
  }
}

/// The request of a phone that scanned an invitation, as the admin phone
/// read it, with the six-digit code its own screen shows ([code]); the
/// person types the code the joining phone shows, and [FamilyDevice.admit]
/// compares the two.
class JoinClaim {
  JoinClaim._(this.request, this.invitation, this.code);

  final JoinRequest request;
  final Invitation invitation;
  final String code;
}

/// The six-digit code typed is not the one of the request: nothing was
/// added.
class WrongCode extends FormatRejected {
  const WrongCode() : super('six-digit code');
}

/// A phone that scanned an invitation: it sends its keys sealed under the
/// invitation's secret, shows the six-digit code, then opens the space once
/// the admin phone added it.
class JoiningPhone {
  JoiningPhone(
    this.crypto,
    this.relay,
    this.invitation, {
    required this.id,
    required this.keys,
    required this.name,
  });

  final Crypto crypto;
  final SpaceRelay relay;
  final Invitation invitation;
  final Uint8List id;
  final DeviceKeys keys;
  final String name;

  JoinRequest get request => JoinRequest(
    signPublicKey: keys.sign.publicKey,
    boxPublicKey: keys.box.publicKey,
    device: id,
    name: name,
  );

  /// Sends the request; returns the code to compare with the admin phone.
  Future<String> claim() async {
    final sealed = invitation.sealRequest(crypto, request);
    await relay.claimInvite(
      invitation.invite,
      invitation.proof(crypto),
      sealed.nonce,
      sealed.box,
    );
    return invitation.shortCode(crypto, request);
  }

  /// The space, once the admin phone added this one (docs/protocol.md
  /// section 2.7). The QR code is the only thing this phone trusts: the
  /// `add` record of this phone must be signed by the inviter's key it
  /// names, and that device must be an admin of the log verified from its
  /// genesis at that record. The record holds the hash of the one before
  /// it, so the inviter's signature vouches for the whole log up to it; a
  /// relay cannot make one without the inviter's secret key. A key that
  /// only appears in the log, added by someone else, proves nothing.
  Future<FamilyDevice> join({required DateTime Function() now}) async {
    final records = await relay.log(invitation.space);
    // Verified from the genesis: each signer an admin at its record.
    final state = MembershipLog.verify(crypto, invitation.space, records);
    final mine = b64(id);
    final added = records.where(
      (r) =>
          r.type == MembershipRecord.add &&
          (r.fields['device']! as Map<String, Object?>)['id'] == mine,
    );
    if (added.length != 1) {
      throw const FormatRejected('this phone is not in the log');
    }
    final record = added.single;
    final inviter = invitation.inviterSignPublicKey;
    final signer = state.device(record.by);
    if (signer == null ||
        !sameBytes(signer.signPublicKey, inviter) ||
        !crypto.verify(
          publicKey: inviter,
          message: record.payload,
          signature: record.signature,
        )) {
      throw const FormatRejected('this phone was not added by the inviter');
    }
    return FamilyDevice._openFrom(
      crypto,
      relay,
      records,
      space: invitation.space,
      id: id,
      keys: keys,
      now: now,
    );
  }
}
