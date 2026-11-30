// SPDX-License-Identifier: AGPL-3.0-only

// The formats of lot 5b (the membership record, the invitation, the
// recovery code) against the committed vectors of
// test/fixtures/protocol_vectors.json, made with PyNaCl by
// tool/protocol_vectors.py.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:housecairn_mobile/core/sodium_crypto.dart';
import 'package:housecairn_mobile/sync/crypto/keys.dart';
import 'package:housecairn_mobile/sync/crypto/wire.dart';
import 'package:housecairn_mobile/sync/family/invitation.dart';
import 'package:housecairn_mobile/sync/family/membership.dart';
import 'package:housecairn_mobile/sync/family/recovery.dart';

final vectors = jsonDecode(
  File('test/fixtures/protocol_vectors.json').readAsStringSync(),
) as Map<String, Object?>;

Uint8List hex(Object? text) {
  final s = text! as String;
  return Uint8List.fromList([
    for (var i = 0; i < s.length; i += 2)
      int.parse(s.substring(i, i + 2), radix: 16),
  ]);
}

String toHex(List<int> bytes) =>
    bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

Map<String, Object?> m(Object? value) => value! as Map<String, Object?>;

List<MembershipRecord> records(Object? log) => [
  for (final r in log! as List<Object?>) MembershipRecord.fromJson(r),
];

void main() {
  final crypto = SodiumCrypto();
  final space = hex(vectors['space']);
  final devices = m(vectors['devices']);

  group('record (2.5)', () {
    final section = m(vectors['record']);

    test('the valid log gives its state', () {
      final valid = m(section['valid']);
      final state = MembershipLog.verify(crypto, space, records(valid['log']));
      final expected = m(valid['state']);
      expect(state.epoch, expected['epoch']);
      expect(state.purgedHomes, expected['purged']);
      for (final MapEntry(:key, :value) in m(expected['removed']).entries) {
        expect(state.devices[key]!.lastSeq, value);
      }
      final recovery = m(section['recovery']);
      expect(toHex(state.recovery.id), recovery['id']);
      expect(
        toHex(state.devices.values.first.signPublicKey),
        m(devices['admin'])['sign_pk'],
      );
    });

    test('every reject case is refused at its last record', () {
      for (final reject in section['reject']! as List<Object?>) {
        final r = m(reject);
        final s = r['space'] == null ? space : hex(r['space']);
        expect(
          () => MembershipLog.verify(crypto, s, records(r['log'])),
          throwsA(isA<FormatRejected>()),
          reason: r['why'] as String?,
        );
      }
    });

    test('the key check of an epoch, and the kc of its record', () {
      final checks = section['epoch_check']! as List<Object?>;
      expect(checks, hasLength(2));
      for (final c in checks) {
        final v = m(c);
        final key = EpochKey(v['epoch']! as int, hex(v['key']));
        expect(toHex(key.check(crypto)), v['kc']);
      }
      final valid = m(section['valid']);
      final state = MembershipLog.verify(crypto, space, records(valid['log']));
      expect(toHex(state.epochChecks[2]!), m(checks.first)['kc']);
    });

    test('the recovery key signs as an admin', () {
      for (final more in section['valid_more']! as List<Object?>) {
        final state = MembershipLog.verify(
          crypto,
          space,
          records(m(more)['log']),
        );
        expect(state.epoch, 3);
      }
    });
  });

  group('invitation (2.7)', () {
    final v = m(vectors['invitation']);
    final invitation = Invitation.parse(v['text']! as String);
    final member = m(devices['member']);
    final request = JoinRequest(
      signPublicKey: hex(member['sign_pk']),
      boxPublicKey: hex(member['box_pk']),
      device: hex(member['id']),
      name: 'Sam',
    );

    test('the QR text, the proof, the key, the box and the code', () {
      expect(toHex(invitation.secret), v['secret']);
      expect(toHex(invitation.invite), v['invite']);
      expect(invitation.toText(), v['text']);
      expect(toHex(invitation.proof(crypto)), v['proof']);
      expect(toHex(invitation.requestKey(crypto)), v['request_key']);
      expect(toHex(request.toBytes()), v['request']);
      final sealed = invitation.sealRequest(
        crypto,
        request,
        nonce: hex(v['nonce']),
      );
      expect(toHex(sealed.box), v['box']);
      final opened = invitation.openRequest(
        crypto,
        hex(v['nonce']),
        hex(v['box']),
      );
      expect(opened.device, request.device);
      expect(invitation.shortCode(crypto, opened), v['code']);
    });

    test('a changed byte of the box is refused', () {
      for (final reject in v['reject']! as List<Object?>) {
        final box = hex(v['box']);
        box[m(reject)['flip']! as int] ^= 1;
        expect(
          () => invitation.openRequest(crypto, hex(v['nonce']), box),
          throwsA(isA<FormatRejected>()),
        );
      }
    });
  });

  group('recovery code', () {
    final v = m(vectors['recovery_code']);

    test('the text and the keys of the seed', () {
      final code = RecoveryCode(hex(v['seed']));
      expect(code.text(crypto), v['text']);
      final member = code.member(crypto);
      expect(toHex(member.id), v['id']);
      expect(toHex(member.keys.sign.publicKey), v['sign_pk']);
      expect(toHex(member.keys.box.publicKey), v['box_pk']);
      expect(
        RecoveryCode.parse(crypto, v['text']! as String).seed,
        hex(v['seed']),
      );
    });

    test('a wrong character is refused', () {
      for (final reject in v['reject']! as List<Object?>) {
        expect(
          () => RecoveryCode.parse(crypto, m(reject)['text']! as String),
          throwsA(isA<FormatRejected>()),
        );
      }
    });
  });
}
