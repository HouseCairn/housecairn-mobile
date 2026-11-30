// SPDX-License-Identifier: AGPL-3.0-only

import 'dart:convert';
import 'dart:typed_data';

import '../../core/crypto.dart';
import '../crypto/wire.dart';

/// The membership log of docs/protocol.md section 2.5: records signed as
/// the bytes they are, each holding the hash of the previous one.
///
/// ```json
/// {"payload": b64(record JSON bytes), "sig": b64(sign(signer key, payload bytes))}
/// ```
///
/// record = `{"v": 1, "space", "n", "prev", "type", "by", "c", …}`.
class MembershipRecord {
  MembershipRecord._(this.payload, this.signature, this.fields);

  /// The record JSON bytes, signed as they are.
  final Uint8List payload;
  final Uint8List signature;

  /// [payload] decoded.
  final Map<String, Object?> fields;

  static const genesis = 'genesis';
  static const add = 'add';
  static const remove = 'remove';
  static const epoch = 'epoch';
  static const recovery = 'recovery';
  static const admin = 'admin';
  static const purge = 'purge';

  static const types = {genesis, add, remove, epoch, recovery, admin, purge};

  String get type => fields['type']! as String;
  int get n => fields['n']! as int;

  /// The device that signed it (16 bytes).
  Uint8List get by => unb64(fields['by'], length: 16, what: 'by');

  /// Signs [record] (every key but `v`, `space`, `n`, `prev` and `by`,
  /// which this sets) as record [n] of [space] after [previous], by the
  /// device [by] with [signSecretKey].
  factory MembershipRecord.sign(
    Crypto crypto, {
    required Uint8List space,
    required int n,
    required MembershipRecord? previous,
    required Uint8List by,
    required String type,
    required String clock,
    Map<String, Object?> extra = const {},
    required Uint8List signSecretKey,
  }) {
    final fields = <String, Object?>{
      'v': 1,
      'space': b64(space),
      'n': n,
      if (previous != null) 'prev': b64(crypto.hash(previous.payload)),
      'type': type,
      'by': b64(by),
      'c': clock,
      ...extra,
    };
    final payload = utf8.encode(jsonEncode(fields));
    return MembershipRecord._(
      payload,
      crypto.sign(secretKey: signSecretKey, message: payload),
      fields,
    );
  }

  Map<String, Object?> toJson() => {
    'payload': b64(payload),
    'sig': b64(signature),
  };

  /// Reads a record of the log; its signature and its place are checked by
  /// [MembershipLog.verify]. Throws [FormatRejected].
  factory MembershipRecord.fromJson(Object? json) {
    if (json is! Map<String, Object?>) {
      throw const FormatRejected('record is not an object');
    }
    final payload = unb64(json['payload'], what: 'payload');
    final signature = unb64(json['sig'], length: 64, what: 'sig');
    final fields = headerJson(payload);
    if (fields['type'] is! String ||
        !types.contains(fields['type']) ||
        fields['n'] is! int ||
        fields['c'] is! String) {
      throw const FormatRejected('record shape');
    }
    return MembershipRecord._(payload, signature, fields);
  }
}

/// A device of the log: its id, its public keys, and what the log says of
/// it.
class MemberDevice {
  MemberDevice({
    required this.id,
    required this.signPublicKey,
    required this.boxPublicKey,
    this.member,
    this.admin = false,
  });

  final Uint8List id;
  final Uint8List signPublicKey;
  final Uint8List boxPublicKey;

  /// The row id of the `family.member` of the phone (none for the genesis
  /// device and the recovery key).
  final String? member;
  bool admin;

  /// The highest `seq` of it the remover had merged; set once removed.
  int? lastSeq;

  /// The epoch of the log when it was removed: the envelopes it signed for
  /// that epoch or an earlier one, while it was an admin, stay valid.
  int? removedAtEpoch;

  bool get removed => lastSeq != null;

  MemberDevice _copy() =>
      MemberDevice(
          id: id,
          signPublicKey: signPublicKey,
          boxPublicKey: boxPublicKey,
          member: member,
          admin: admin,
        )
        ..lastSeq = lastSeq
        ..removedAtEpoch = removedAtEpoch;

  /// Whether an envelope of [epoch] signed by this device is to be trusted:
  /// an admin now, or an admin removed after that epoch began.
  bool signsEnvelopeOf(int epoch) =>
      admin && (!removed || epoch <= removedAtEpoch!);
}

/// What a verified log says: the devices, the recovery key, the current
/// epoch, the purged homes.
class MembershipState {
  MembershipState._(this.space);

  final Uint8List space;

  /// Every device ever added, removed ones included (their batches up to
  /// `last_seq` stay readable), by `b64` id.
  final devices = <String, MemberDevice>{};

  /// The current recovery key. Earlier ones sign nothing any more.
  late MemberDevice recovery;

  int epoch = 1;

  /// The key check `kc` of each epoch from 2 on, as its `epoch` record
  /// gives it: the only key of that epoch a phone takes from an envelope
  /// (docs/protocol.md section 2.5).
  final epochChecks = <int, Uint8List>{};

  /// The homes purged by a `purge` record, in the order of the log.
  final purgedHomes = <String>[];

  /// The number of records, and the hash of the last payload.
  int length = 0;
  Uint8List? lastHash;
  MembershipRecord? last;

  /// A copy, which applying a record to leaves this state unchanged.
  MembershipState copy() {
    final copy = MembershipState._(space)
      ..recovery = recovery._copy()
      ..epoch = epoch
      ..length = length
      ..lastHash = lastHash
      ..last = last;
    copy.devices.addAll({
      for (final MapEntry(:key, :value) in devices.entries) key: value._copy(),
    });
    copy.epochChecks.addAll(epochChecks);
    copy.purgedHomes.addAll(purgedHomes);
    return copy;
  }

  /// The devices that receive the key of a new epoch: every device not
  /// removed, and the recovery key.
  List<MemberDevice> get recipients => [
    for (final d in devices.values)
      if (!d.removed) d,
    recovery,
  ];

  /// The device [id] (any, removed or not), or the recovery key; `null`
  /// when the log does not know it.
  MemberDevice? device(Uint8List id) {
    final key = b64(id);
    if (sameBytes(recovery.id, id)) return recovery;
    return devices[key];
  }

  bool isAdmin(Uint8List id) {
    if (sameBytes(recovery.id, id)) return true;
    final d = devices[b64(id)];
    return d != null && !d.removed && d.admin;
  }

  /// Whether a batch of [device] numbered [seq] may be read: the device is
  /// in the log and, when removed, [seq] is at most its `last_seq`
  /// (docs/protocol.md section 2.3).
  bool acceptsBatch(Uint8List device, int seq) {
    final d = devices[b64(device)];
    if (d == null) return false;
    final last = d.lastSeq;
    return last == null || seq <= last;
  }
}

/// Verification of the whole log from `n = 0` (docs/protocol.md section 2.5).
abstract final class MembershipLog {
  /// The state the [records] of [space] give, after checking every one in
  /// order: `n` follows, `prev` matches, the signer is allowed by the
  /// records before it and its signature verifies, the fields are those of
  /// its type. Throws [FormatRejected] at the first record that is not.
  static MembershipState verify(
    Crypto crypto,
    Uint8List space,
    List<MembershipRecord> records,
  ) {
    final state = MembershipState._(space);
    for (final record in records) {
      apply(crypto, state, record);
    }
    if (state.length == 0) throw const FormatRejected('log is empty');
    return state;
  }

  /// Checks [record] as the next one of [state] and applies it. Throws
  /// [FormatRejected], and then leaves [state] unchanged.
  static void apply(
    Crypto crypto,
    MembershipState state,
    MembershipRecord record,
  ) {
    final f = record.fields;
    if (f['space'] != b64(state.space)) {
      throw const FormatRejected('record of another space');
    }
    if (record.n != state.length) throw const FormatRejected('record n');
    if (record.n == 0) {
      if (f.containsKey('prev')) throw const FormatRejected('record prev');
    } else {
      final prev = unb64(f['prev'], length: 32, what: 'prev');
      if (!sameBytes(prev, state.lastHash!)) {
        throw const FormatRejected('record prev');
      }
    }
    final by = record.by;
    final type = record.type;
    if ((type == MembershipRecord.genesis) != (record.n == 0)) {
      throw const FormatRejected('record type');
    }
    if (type == MembershipRecord.genesis) {
      final device = _device(f['device']);
      final recovery = _device(f['recovery']);
      if (!sameBytes(device.id, by) || sameBytes(device.id, recovery.id)) {
        throw const FormatRejected('genesis signer');
      }
      _verify(crypto, record, device.signPublicKey);
      device.admin = true;
      state.devices[b64(device.id)] = device;
      state.recovery = recovery;
    } else {
      final signer = state.device(by);
      if (signer == null || signer.removed) {
        throw const FormatRejected('record signer unknown');
      }
      _verify(crypto, record, signer.signPublicKey);
      final admin = state.isAdmin(by);
      switch (type) {
        case MembershipRecord.add:
          if (!admin) throw const FormatRejected('signer is not an admin');
          final device = _device(f['device'], member: f['member']);
          if (state.device(device.id) != null) {
            throw const FormatRejected('device already in the log');
          }
          state.devices[b64(device.id)] = device;
        case MembershipRecord.remove:
          final id = unb64(f['device'], length: 16, what: 'device');
          final target = state.devices[b64(id)];
          if (target == null || target.removed) {
            throw const FormatRejected('remove of an unknown device');
          }
          if (!admin && !sameBytes(id, by)) {
            throw const FormatRejected('signer is not an admin');
          }
          final lastSeq = f['last_seq'];
          if (lastSeq is! int || lastSeq < 0) {
            throw const FormatRejected('record last_seq');
          }
          target.lastSeq = lastSeq;
          target.removedAtEpoch = state.epoch;
        case MembershipRecord.epoch:
          if (!admin) throw const FormatRejected('signer is not an admin');
          // An integer, as `n` and `last_seq`: 2.0 is refused.
          final epoch = f['epoch'];
          if (epoch is! int || epoch != state.epoch + 1) {
            throw const FormatRejected('record epoch');
          }
          final check = unb64(f['kc'], length: 32, what: 'kc');
          state.epoch = epoch;
          state.epochChecks[epoch] = check;
        case MembershipRecord.recovery:
          if (!admin) throw const FormatRejected('signer is not an admin');
          final recovery = _device(f['recovery']);
          if (state.device(recovery.id) != null) {
            throw const FormatRejected('device already in the log');
          }
          state.recovery = recovery;
        case MembershipRecord.admin:
          if (!admin) throw const FormatRejected('signer is not an admin');
          final id = unb64(f['device'], length: 16, what: 'device');
          final target = state.devices[b64(id)];
          final value = f['admin'];
          if (target == null || target.removed || value is! bool) {
            throw const FormatRejected('record admin');
          }
          target.admin = value;
        case MembershipRecord.purge:
          if (!admin) throw const FormatRejected('signer is not an admin');
          final home = f['home'];
          if (home is! String || !_uuid.hasMatch(home)) {
            throw const FormatRejected('record home');
          }
          if (!state.purgedHomes.contains(home)) state.purgedHomes.add(home);
      }
    }
    state.length += 1;
    state.lastHash = crypto.hash(record.payload);
    state.last = record;
  }

  static final _uuid = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
  );

  static void _verify(Crypto crypto, MembershipRecord record, Uint8List key) {
    if (!crypto.verify(
      publicKey: key,
      message: record.payload,
      signature: record.signature,
    )) {
      throw const FormatRejected('record signature');
    }
  }

  static MemberDevice _device(Object? json, {Object? member}) {
    if (json is! Map<String, Object?>) {
      throw const FormatRejected('record device');
    }
    if (member != null && member is! String) {
      throw const FormatRejected('record member');
    }
    return MemberDevice(
      id: unb64(json['id'], length: 16, what: 'device id'),
      signPublicKey: unb64(json['sign_pk'], length: 32, what: 'sign_pk'),
      boxPublicKey: unb64(json['box_pk'], length: 32, what: 'box_pk'),
      member: member as String?,
    );
  }

  /// The `device` (or `recovery`) object of a record.
  static Map<String, Object?> deviceJson(
    Uint8List id,
    Uint8List signPublicKey,
    Uint8List boxPublicKey,
  ) => {
    'id': b64(id),
    'sign_pk': b64(signPublicKey),
    'box_pk': b64(boxPublicKey),
  };
}
