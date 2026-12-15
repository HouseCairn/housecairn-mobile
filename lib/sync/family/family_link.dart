// SPDX-License-Identifier: AGPL-3.0-only

import 'dart:typed_data';

import '../../core/crypto.dart';
import '../../data/repository.dart';
import '../crypto/keys.dart';
import '../crypto/wire.dart';
import '../files.dart' show Thumbnailer;
import '../server_address.dart';
import '../server_http.dart';
import 'blob_keys.dart';
import 'family_space.dart';
import 'family_sync.dart';
import 'relay_transport.dart';
import 'sealed_transport.dart';
import 'space_relay.dart';

/// The clients of the relay the app speaks through (lot 6e3): one
/// [SpaceRelay] per relay and identity (this phone's device, or the
/// recovery member during a recovery), made once and kept, since each
/// holds the token of its own device; and the read of `GET /v1/info` that
/// tells a relay from another address.
abstract interface class RelayClients {
  SpaceRelay of(ServerAddress address, Uint8List device, DeviceKeys keys);

  Future<RelayInfo> info(ServerAddress address);
}

/// [RelayClients] over HTTP: a [RelayTransport] each.
class HttpRelayClients implements RelayClients {
  HttpRelayClients(this.crypto, this.http);

  final Crypto crypto;
  final ServerHttp Function(ServerAddress address) http;
  final _clients = <String, RelayTransport>{};

  @override
  SpaceRelay of(ServerAddress address, Uint8List device, DeviceKeys keys) =>
      _clients.putIfAbsent(
        // The keys are part of the identity: a phone that left the family
        // and came back has new ones, and must not get the old client.
        '${address.display} ${b64(device)} ${b64(keys.sign.publicKey)}',
        () => RelayTransport(
          crypto,
          http(address),
          address,
          device: device,
          signSecretKey: keys.sign.secretKey,
        ),
      );

  /// No token is needed for `info`: the client of a device of zeros asks
  /// it. Its constructor refuses an address that is not `https://` (a
  /// loopback address over HTTP in a debug build only).
  @override
  Future<RelayInfo> info(ServerAddress address) => RelayTransport(
    crypto,
    http(address),
    address,
    device: Uint8List(16),
    signSecretKey: Uint8List(64),
  ).info();
}

/// The relay answers, but speaks no protocol this app knows.
class RelayNotSpoken implements Exception {
  const RelayNotSpoken();
}

/// The build names no relay for Family sync (`HC_HOSTED_RELAY` empty).
class NoFamilyRelay implements Exception {
  const NoFamilyRelay();
}

/// This phone in its family space, as the app keeps it between two
/// starts (lot 6e3): the relay, the space, the device id and keys. The
/// view of the space ([FamilyDevice]) is read from the relay at the first
/// sync of a start (the log and the envelopes of this phone), then kept;
/// the sync ([FamilySync]) runs over one [SealedRelayTransport] whose
/// sending is kept in the database ([Repository.familySending]) and whose
/// blob keys are kept in the secure store ([StoredBlobKeys]).
class FamilyLink {
  FamilyLink({
    required this.crypto,
    required this.clients,
    required this.repository,
    required this.keyStore,
    required this.address,
    required this.space,
    required this.deviceId,
    required this.keys,
    required this.now,
    this.thumbnailer,
  });

  final Crypto crypto;
  final RelayClients clients;
  final Repository repository;
  final SyncKeyStore keyStore;
  final ServerAddress address;
  final Uint8List space;
  final Uint8List deviceId;
  final DeviceKeys keys;
  final DateTime Function() now;
  final Thumbnailer? thumbnailer;

  FamilyDevice? _device;
  FamilySync? _sync;
  Future<FamilyDevice>? _opening;
  Future<FamilySync>? _making;

  /// The client of this phone on the relay.
  SpaceRelay get relay => clients.of(address, deviceId, keys);

  /// Keeps [device], just made by a start, a join or a recovery, so that
  /// the first sync does not read it again.
  void attach(FamilyDevice device) => _device = device;

  /// The view of the space, read from the relay at the first call. Calls
  /// made while it is read share that one read; one that failed is made
  /// again by the next call.
  Future<FamilyDevice> device() async {
    if (_device case final made?) return made;
    return _opening ??= _open();
  }

  Future<FamilyDevice> _open() async {
    try {
      return _device = await FamilyDevice.open(
        crypto,
        relay,
        space: space,
        id: deviceId,
        keys: keys,
        now: now,
      );
    } finally {
      _opening = null;
    }
  }

  /// The sync of the space, made at the first call. Two calls made at the
  /// same time get the same [FamilySync]: two of them would each seal the
  /// batches of this phone.
  Future<FamilySync> sync() async {
    if (_sync case final made?) return made;
    return _making ??= _makeSync();
  }

  Future<FamilySync> _makeSync() async {
    try {
      final transport = SealedRelayTransport(
        await device(),
        blobKeys: StoredBlobKeys(keyStore),
        sending: repository.familySending,
      );
      return _sync = FamilySync(
        repository,
        transport,
        thumbnailer: thumbnailer,
      );
    } finally {
      _making = null;
    }
  }
}
