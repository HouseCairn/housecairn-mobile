// SPDX-License-Identifier: AGPL-3.0-only

import 'dart:typed_data';

import '../../core/crypto.dart';
import '../crypto/batch.dart';
import '../crypto/envelope.dart';
import '../crypto/keys.dart';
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
/// opens. Wired to nothing in the app yet: the relay client and the screens
/// that start it come with lot 6.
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
  }) async {
    final state = MembershipLog.verify(crypto, space, await relay.log(space));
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
    return phone;
  }

  /// A new install from the recovery [code] alone: finds the space of the
  /// code on the relay, adds a new device for this phone, signed by the
  /// recovery key (an admin), with every epoch key the recovery key holds.
  static Future<FamilyDevice> recover(
    Crypto crypto,
    SpaceRelay relay,
    RecoveryCode code, {
    required Uint8List id,
    required DeviceKeys keys,
    required DateTime Function() now,
  }) async {
    final recovery = code.member(crypto);
    final space = await relay.spaceOfRecovery(recovery.id);
    if (space == null) throw const RelayRefused('not_found');
    final asRecovery = await open(
      crypto,
      relay,
      space: space,
      id: recovery.id,
      keys: recovery.keys,
      now: now,
    );
    await asRecovery.admit(
      JoinRequest(
        signPublicKey: keys.sign.publicKey,
        boxPublicKey: keys.box.publicKey,
        device: id,
        name: '',
      ),
    );
    return open(crypto, relay, space: space, id: id, keys: keys, now: now);
  }

  /// Reads the records after those this phone has and applies them, each
  /// verified. A record that is not valid stops the reading: the state
  /// stays at the last valid one.
  Future<void> refreshLog() async {
    final records = await relay.log(space, from: state.length);
    for (final r in records) {
      MembershipLog.apply(crypto, state, r);
    }
  }

  /// Opens the envelopes of this phone: each signed by a device that is an
  /// admin in the log, for this device, of an epoch the log has reached.
  Future<void> refreshKeys() async {
    for (final e in await relay.envelopes(space, id)) {
      if (epochKeys.containsKey(e.epoch) || e.epoch > state.epoch) continue;
      final signer = state.device(e.by);
      final trusted =
          sameBytes(e.by, state.recovery.id) ||
          (signer != null && signer.signsEnvelopeOf(e.epoch));
      if (signer == null || !trusted) continue;
      try {
        epochKeys[e.epoch] = e.open(
          crypto,
          space: space,
          device: id,
          signerPublicKey: signer.signPublicKey,
          boxKeys: keys.box,
        );
      } on FormatRejected {
        continue;
      }
    }
  }

  Future<MembershipRecord> _append(
    String type,
    Map<String, Object?> extra,
  ) async {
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
    // Checked here first, as the relay and every phone will check it.
    MembershipLog.apply(crypto, state, record);
    await relay.appendRecord(space, record);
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
    await relay.createInvite(invitation.invite, invitation.proof(crypto));
    return invitation;
  }

  /// The request of the phone that scanned [invitation], with the code both
  /// screens show, or `null` while none came.
  Future<(JoinRequest, String)?> request(Invitation invitation) async {
    final claim = await relay.invite(invitation.invite);
    if (claim == null) return null;
    final request = invitation.openRequest(crypto, claim.nonce, claim.box);
    return (request, invitation.shortCode(crypto, request));
  }

  /// Adds the phone of [request], once the person confirmed the six-digit
  /// code: an `add` record, then the key of every epoch this phone holds,
  /// sealed for it (section 2.6: one envelope per device and per epoch).
  Future<void> admit(JoinRequest request, {String? member}) async {
    await _append(MembershipRecord.add, {
      'device': MembershipLog.deviceJson(
        request.device,
        request.signPublicKey,
        request.boxPublicKey,
      ),
      'member': ?member,
    });
    final device = state.device(request.device)!;
    final keys = [
      for (final e in epochKeys.keys.toList()..sort()) epochKeys[e]!,
    ];
    await relay.putEnvelopes(space, _sealFor([device], keys));
  }

  /// Removes the device [device] (a lost phone, a person who leaves), then
  /// rotates: its batches above the highest `seq` of it this phone merged
  /// are refused by every phone, and the new epoch key is sealed for every
  /// other device and the recovery key only. What it already holds cannot
  /// be taken back.
  Future<void> remove(Uint8List device) async {
    await _append(MembershipRecord.remove, {
      'device': b64(device),
      'last_seq': sameBytes(device, id) ? seq : merged[b64(device)] ?? 0,
    });
    // A phone that leaves by itself cannot rotate: an admin phone does.
    if (!sameBytes(device, id)) await rotate();
  }

  /// A new epoch, its key sealed for every device not removed and the
  /// recovery key.
  Future<void> rotate() async {
    final next = state.epoch + 1;
    await _append(MembershipRecord.epoch, {'epoch': next});
    final key = EpochKey.random(crypto, next);
    epochKeys[next] = key;
    await relay.putEnvelopes(space, _sealFor(state.recipients, [key]));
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

  /// The space, once the admin phone added this one. The log must have been
  /// signed from its genesis by the inviter's key named in the QR code or by
  /// keys that key's records let in: the first device of the log is
  /// checked against it only when it is the inviter, so this checks that
  /// the inviter is a device of the log.
  Future<FamilyDevice> join({required DateTime Function() now}) async {
    final phone = await FamilyDevice.open(
      crypto,
      relay,
      space: invitation.space,
      id: id,
      keys: keys,
      now: now,
    );
    final inviterIn = phone.state.devices.values.any(
      (d) => sameBytes(d.signPublicKey, invitation.inviterSignPublicKey),
    );
    if (!inviterIn) throw const FormatRejected('inviter is not in the log');
    return phone;
  }
}
