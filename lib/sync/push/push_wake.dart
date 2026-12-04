// SPDX-License-Identifier: AGPL-3.0-only

/// The wake-up push of the family sync (lot 6e4b, docs/adr/0019-wake-up-push.md,
/// docs/protocol.md section 3.5): the relay wakes the other phones of the
/// family when a batch is accepted, and a wake-up only starts one round of
/// the sync. It carries nothing, and nothing of it is read.
///
/// The channel, the maintainer's decision: on Android, **UnifiedPush first**
/// (the distributor the person chose, with no Google), **FCM otherwise**; on
/// iOS, APNs. One target per device on the relay, replaced when it changes,
/// removed when the phone leaves its family.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' show sha256;

/// The service that wakes this phone.
enum PushChannel {
  unifiedPush('unifiedpush'),
  fcm('fcm'),
  apns('apns'),

  /// Nothing wakes the phone: the background sync of about every 15
  /// minutes (docs/adr/0018) is what remains.
  none('none');

  const PushChannel(this.wire);

  /// The `platform` of `PUT /v1/spaces/{s}/push`.
  final String wire;

  static PushChannel parse(String? text) => PushChannel.values.firstWhere(
    (c) => c.wire == text,
    orElse: () => PushChannel.none,
  );
}

/// What the relay of the family wakes (`push` and `vapid` of `GET /v1/info`).
class RelayPush {
  const RelayPush({
    this.apns = false,
    this.fcm = false,
    this.unifiedPush = false,
    this.vapid,
  });

  final bool apns;
  final bool fcm;
  final bool unifiedPush;

  /// The relay's VAPID public key, given to the distributor when the app
  /// registers; `null` when the relay does not wake UnifiedPush.
  final String? vapid;

  /// UnifiedPush is usable only with the key the distributor is given.
  bool get wakesUnifiedPush => unifiedPush && vapid != null;
}

/// What this phone offers, read from the system at each choice.
class PushOffer {
  const PushOffer({
    required this.ios,
    this.distributors = const [],
    this.distributor,
    this.fcmAvailable = false,
  });

  final bool ios;

  /// The UnifiedPush distributors installed (their package names).
  final List<String> distributors;

  /// The distributor the person chose, when it is still installed.
  final String? distributor;

  /// Firebase Cloud Messaging can give a token on this phone and in this
  /// build (Google Play services present, Firebase configured).
  final bool fcmAvailable;
}

/// The channel of the maintainer's decision for [offer] and [relay]. On
/// Android: UnifiedPush when the phone has a distributor and the relay wakes
/// UnifiedPush, FCM otherwise when both have it; on iOS, APNs when the relay
/// wakes it. [PushChannel.none] when nothing matches.
PushChannel choosePushChannel(PushOffer offer, RelayPush relay) {
  if (offer.ios) return relay.apns ? PushChannel.apns : PushChannel.none;
  if (offer.distributors.isNotEmpty && relay.wakesUnifiedPush) {
    return PushChannel.unifiedPush;
  }
  if (offer.fcmAvailable && relay.fcm) return PushChannel.fcm;
  return PushChannel.none;
}

/// The distributor to register with: the one chosen when it is still
/// installed, otherwise the only one installed, otherwise the first (the
/// person can choose another in the settings).
String? distributorToUse(PushOffer offer) {
  if (offer.distributors.isEmpty) return null;
  if (offer.distributor case final chosen?
      when offer.distributors.contains(chosen)) {
    return chosen;
  }
  return offer.distributors.first;
}

/// The target of this device on the relay: the body of
/// `PUT /v1/spaces/{s}/push`.
sealed class PushTarget {
  const PushTarget();

  PushChannel get channel;

  Map<String, Object?> toJson();

  /// A digest of the target, kept on the phone to send it again only when it
  /// changed: the token or the endpoint is a capability, never kept in
  /// clear outside the system's own store.
  String get digest =>
      sha256.convert(utf8.encode(jsonEncode(toJson()))).toString();

  @override
  String toString() => 'PushTarget(${channel.wire})'; // never the token
}

class ApnsTarget extends PushTarget {
  const ApnsTarget(this.token, {required this.sandbox});

  /// The device token, in hexadecimal.
  final String token;

  /// A development build registers with the APNs sandbox; TestFlight and
  /// the App Store with production.
  final bool sandbox;

  @override
  PushChannel get channel => PushChannel.apns;

  @override
  Map<String, Object?> toJson() => {
    'platform': 'apns',
    'token': token,
    'sandbox': sandbox,
  };
}

class FcmTarget extends PushTarget {
  const FcmTarget(this.token);

  final String token;

  @override
  PushChannel get channel => PushChannel.fcm;

  @override
  Map<String, Object?> toJson() => {
    'platform': 'fcm',
    'token': token,
    'sandbox': false,
  };
}

/// A UnifiedPush endpoint with the keys of its Web Push subscription
/// (RFC 8291): `p256dh`, the phone's P-256 public key, and `auth`, its
/// 16-byte secret, both base64url without padding (protocol section 1).
class UnifiedPushTarget extends PushTarget {
  const UnifiedPushTarget(
    this.endpoint, {
    required this.p256dh,
    required this.auth,
  });

  final String endpoint;
  final String p256dh;
  final String auth;

  @override
  PushChannel get channel => PushChannel.unifiedPush;

  @override
  Map<String, Object?> toJson() => {
    'platform': 'unifiedpush',
    'endpoint': endpoint,
    'keys': {'p256dh': p256dh, 'auth': auth},
  };
}

/// base64url without padding, as the relay reads `keys` (protocol section
/// 1): the connector may give either alphabet, with or without padding.
String unpaddedB64Url(String text) {
  final bytes = base64.decode(
    base64.normalize(text.replaceAll('-', '+').replaceAll('_', '/')),
  );
  return base64Url.encode(bytes).replaceAll('=', '');
}

/// The decoded length of an unpadded base64url text, `null` when it is not
/// one.
int? b64UrlLength(String text) {
  try {
    return Uint8List.fromList(base64Url.decode(base64.normalize(text))).length;
  } on FormatException {
    return null;
  }
}

/// The system's side of the push: the distributors, the tokens.
abstract interface class PushSource {
  /// What this phone offers now.
  Future<PushOffer> offer();

  /// Registers this app with [channel] ([distributor] for UnifiedPush,
  /// given [vapid]) and answers the target, or `null` when the system gave
  /// none in time.
  Future<PushTarget?> register(
    PushChannel channel, {
    String? distributor,
    String? vapid,
  });

  /// Unregisters this app from [channel]: no wake-up reaches it after.
  Future<void> unregister(PushChannel channel);
}

/// The relay's side: `PUT` and `DELETE /v1/spaces/{s}/push`
/// (`RelayTransport`).
abstract interface class PushRelay {
  Future<void> setPush(Uint8List space, PushTarget target);

  Future<void> clearPush(Uint8List space);
}

/// What the app keeps of the target registered: the channel, the
/// distributor and the digest of the target, in `local_settings`.
class PushRecord {
  const PushRecord(this.channel, this.digest, {this.distributor});

  final PushChannel channel;
  final String digest;
  final String? distributor;

  String encode() => jsonEncode({
    'channel': channel.wire,
    'digest': digest,
    if (distributor != null) 'distributor': distributor,
  });

  static PushRecord? decode(String? text) {
    if (text == null) return null;
    try {
      final json = jsonDecode(text);
      if (json is! Map) return null;
      final digest = json['digest'];
      if (digest is! String) return null;
      final distributor = json['distributor'];
      return PushRecord(
        PushChannel.parse(json['channel'] as String?),
        digest,
        distributor: distributor is String ? distributor : null,
      );
    } on FormatException {
      return null;
    }
  }
}

/// Where [PushRecord] is kept, and the check of the entry in the family
/// (`Repository.holdsFamilyEntry`, docs/adr/0018) before each write.
abstract interface class PushStore {
  Future<PushRecord?> pushRecord();

  /// Writes [record] (`null` clears it) only while [entry] is still the
  /// entry token of the family; `false` when not written.
  Future<bool> setPushRecord(PushRecord? record, {String? entry});

  Future<bool> holdsFamilyEntry(String entry);
}

/// The registration was stopped: the phone left its family (or entered
/// another) while it ran. Nothing more was sent.
class PushAborted implements Exception {
  const PushAborted();
}

/// Keeps one target of this device on the relay of its family.
class PushRegistrar {
  PushRegistrar(this.source, this.store);

  final PushSource source;
  final PushStore store;

  /// Chooses the channel and registers this device's target on [relay],
  /// for the family [space] whose entry token is [entry]. The target is
  /// sent only when it differs from the one sent last (the app calls this
  /// at each opening); a channel left (another distributor, or no more
  /// distributor) is unregistered from the system. Every write, on the
  /// relay or in the database, runs only while [entry] holds: a phone that
  /// left the family in between sends nothing ([PushAborted]).
  Future<PushChannel> refresh({
    required Uint8List space,
    required PushRelay relay,
    required RelayPush relayPush,
    required String entry,
    String? distributor,
  }) async {
    final offer = await source.offer();
    final chosen = distributor ?? offer.distributor;
    final effective = PushOffer(
      ios: offer.ios,
      distributors: offer.distributors,
      distributor: chosen,
      fcmAvailable: offer.fcmAvailable,
    );
    final channel = choosePushChannel(effective, relayPush);
    final before = await store.pushRecord();
    final useDistributor = channel == PushChannel.unifiedPush
        ? distributorToUse(effective)
        : null;
    if (before != null &&
        (before.channel != channel || before.distributor != useDistributor)) {
      // Another channel or another distributor: the old registration goes.
      await _quietly(() => source.unregister(before.channel));
    }
    if (channel == PushChannel.none) {
      if (before != null) {
        await _check(entry);
        await relay.clearPush(space);
        await store.setPushRecord(null, entry: entry);
      }
      return channel;
    }
    final target = await source.register(
      channel,
      distributor: useDistributor,
      vapid: relayPush.vapid,
    );
    if (target == null) return PushChannel.none;
    final record = PushRecord(
      channel,
      target.digest,
      distributor: useDistributor,
    );
    if (before?.digest == record.digest &&
        before?.distributor == record.distributor) {
      return channel;
    }
    await _check(entry);
    // One PUT replaces the device's target wholly on the relay.
    await relay.setPush(space, target);
    if (!await store.setPushRecord(record, entry: entry)) {
      throw const PushAborted();
    }
    return channel;
  }

  /// A target the system gave outside [refresh] (a distributor that rotates
  /// its endpoint, a new APNs token): sent when it differs from the last.
  Future<void> renewed({
    required Uint8List space,
    required PushRelay relay,
    required PushTarget target,
    required String entry,
  }) async {
    final before = await store.pushRecord();
    if (before?.digest == target.digest) return;
    await _check(entry);
    await relay.setPush(space, target);
    await store.setPushRecord(
      PushRecord(
        target.channel,
        target.digest,
        distributor: before?.distributor,
      ),
      entry: entry,
    );
  }

  /// When the phone leaves its family, before its keys are forgotten: the
  /// target is removed from the relay (best effort, a relay out of reach
  /// leaves it to fail there as gone), the app is unregistered from the
  /// system, and the record is cleared.
  Future<void> forget({Uint8List? space, PushRelay? relay}) async {
    final before = await store.pushRecord();
    // Only a target this phone registered is removed: a phone that never
    // registered one asks nothing of the relay as it leaves.
    if (before != null && space != null && relay != null) {
      await _quietly(() => relay.clearPush(space));
    }
    if (before != null) {
      await _quietly(() => source.unregister(before.channel));
    }
    await store.setPushRecord(null);
  }

  Future<void> _check(String entry) async {
    if (!await store.holdsFamilyEntry(entry)) throw const PushAborted();
  }

  static Future<void> _quietly(Future<void> Function() step) async {
    try {
      await step().timeout(const Duration(seconds: 10));
    } on Object {
      // Nothing of the target in a log; the next opening tries again.
    }
  }
}

/// A [PushSource] that offers nothing: a build or a platform without push.
class NoPushSource implements PushSource {
  const NoPushSource({this.ios = false});

  final bool ios;

  @override
  Future<PushOffer> offer() async => PushOffer(ios: ios);

  @override
  Future<PushTarget?> register(
    PushChannel channel, {
    String? distributor,
    String? vapid,
  }) async => null;

  @override
  Future<void> unregister(PushChannel channel) async {}
}

/// What the settings show of the wake-up push.
class PushStatus {
  PushChannel channel = PushChannel.none;

  /// The UnifiedPush distributor in use, or chosen.
  String? distributor;

  /// The UnifiedPush distributors installed on this phone.
  List<String> distributors = const [];
}
