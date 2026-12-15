// SPDX-License-Identifier: AGPL-3.0-only

// The clients of the relay of the app, over the in-memory relay (lot 6e3):
// every identity speaks to the same [MemoryRelay]; `info` answers as a
// relay of protocol 1, or fails as an address that is not one.

import 'dart:typed_data';

import 'package:housecairn_mobile/sync/crypto/keys.dart';
import 'package:housecairn_mobile/sync/family/family_link.dart';
import 'package:housecairn_mobile/sync/family/relay_transport.dart';
import 'package:housecairn_mobile/sync/family/space_relay.dart';
import 'package:housecairn_mobile/sync/push/push_wake.dart';
import 'package:housecairn_mobile/sync/server_address.dart';
import 'package:housecairn_mobile/sync/server_http.dart';

import 'memory_relay.dart';

class MemoryRelayClients implements RelayClients {
  MemoryRelayClients(this.relay);

  final MemoryRelay relay;

  /// The addresses that answer as a relay; any other is not one.
  final relays = {'https://relay.example.com'};

  /// Whether the relay asks for a subscription (`entitlement_required`).
  bool entitlementRequired = false;

  /// What the relay announces it wakes (lot 6e4b).
  RelayPush push = const RelayPush();

  /// The addresses that do not answer at all.
  final unreachable = <String>{};

  /// The identities a client was asked for, in order.
  final asked = <String>[];

  @override
  SpaceRelay of(ServerAddress address, Uint8List device, DeviceKeys keys) {
    asked.add('${address.display} ${device.join(',')}');
    return relay;
  }

  @override
  Future<RelayInfo> info(ServerAddress address) async {
    if (!address.secure) throw const RelayAddressRefused();
    if (unreachable.contains(address.display)) {
      throw const ServerHttpException(ServerHttpFailure.unreachable);
    }
    if (!relays.contains(address.display)) {
      throw const FormatException('not a relay');
    }
    return RelayInfo(
      protocols: [1],
      features: [],
      entitlementRequired: entitlementRequired,
      apns: push.apns,
      fcm: push.fcm,
      unifiedPush: push.unifiedPush,
      vapid: push.vapid,
      limits: const {},
    );
  }
}
