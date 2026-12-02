// SPDX-License-Identifier: AGPL-3.0-only

// The phones of a family for the tests of lot 5b: a database and engine
// each, and their view of the space through the in-memory relay.

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:housecairn_mobile/core/sodium_crypto.dart';
import 'package:housecairn_mobile/data/repository.dart';
import 'package:housecairn_mobile/sync/crypto/keys.dart';
import 'package:housecairn_mobile/sync/crypto/wire.dart';
import 'package:housecairn_mobile/sync/family/family_space.dart';
import 'package:housecairn_mobile/sync/family/invitation.dart';
import 'package:housecairn_mobile/sync/family/sealed_transport.dart';
import 'package:housecairn_mobile/sync/mode.dart';

import 'fixture.dart';
import 'memory_relay.dart';
import 'sync_fixture.dart';

final crypto = SodiumCrypto();

DateTime now() => testNow;

DeviceKeys newKeys() =>
    DeviceKeys(sign: crypto.signKeyPair(), box: crypto.boxKeyPair());

Matcher rejected(String reason) =>
    throwsA(isA<FormatRejected>().having((e) => e.reason, 'reason', reason));

/// A phone of the family: its database and engine, and its view of the
/// space, with the device id of its database.
class Member {
  Member(this.phone, this.keys);

  final Phone phone;
  final DeviceKeys keys;
  late FamilyDevice family;
  late SealedRelayTransport transport;

  Uint8List get id => unb64(phone.repo.deviceB64, length: 16);

  static Future<Member> open(int seed) async {
    final phone = await Phone.open(seed);
    // The way of the family: the files of every home sync (lot 5b2).
    await phone.repo.setSyncMode(SyncMode.relay);
    return Member(phone, newKeys());
  }

  /// Attaches [device] with a transport that keeps its sending in the
  /// database of the phone (`Repository.familySending`).
  void attach(FamilyDevice device) {
    family = device;
    // The space the phone is in: the cursor and the pause are written for
    // it only. Queued on the database before any later read.
    unawaited(phone.repo.setFamily(space: b64(device.space)));
    transport = SealedRelayTransport(device, sending: phone.repo.familySending);
    phone.on(transport);
  }

  Future<void> sync() async => phone.sync();
}

/// The phone [joiner] scans an invitation of the admin [a] and claims it;
/// both see the same code. Returns the joining phone and the request the
/// admin phone read, not admitted yet.
Future<(JoiningPhone, JoinClaim)> claim(
  MemoryRelay relay,
  Member a,
  Member joiner,
) async {
  final invitation = Invitation.parse(
    (await a.family.invite('https://relay.example.com')).toText(),
  );
  final joining = JoiningPhone(
    crypto,
    relay,
    invitation,
    id: joiner.id,
    keys: joiner.keys,
    name: 'Sam',
  );
  final shownOnJoiner = await joining.claim();
  final request = (await a.family.request(invitation))!;
  expect(request.code, shownOnJoiner);
  expect(request.code, matches(RegExp(r'^\d{6}$')));
  return (joining, request);
}

/// The admin [a] invites [joiner], who claims; the person types on the
/// admin phone the code the joining phone shows, and the admin admits it.
Future<void> invite(MemoryRelay relay, Member a, Member joiner) async {
  final (joining, request) = await claim(relay, a, joiner);
  await a.family.admit(request, typed: request.code, member: newMemberId);
  joiner.attach(await joining.join(now: now));
}

const newMemberId = '0b7f2e3c-1d4a-4c8e-9f10-2a3b4c5d6e7f';
