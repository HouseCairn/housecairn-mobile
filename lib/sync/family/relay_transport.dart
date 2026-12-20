// SPDX-License-Identifier: AGPL-3.0-only

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kDebugMode;

import '../../core/crypto.dart';
import '../crypto/envelope.dart';
import '../crypto/wire.dart';
import '../server_address.dart';
import '../server_http.dart';
import '../push/push_wake.dart';
import 'entitlement.dart';
import 'membership.dart';
import 'relay_http_rule.dart';
import 'space_relay.dart';

export 'relay_http_rule.dart' show isLoopbackLiteral, isRelayLoopbackHost;
export 'space_relay.dart' show RelayBlob, RelayHead;

/// The relay over HTTP (docs/protocol.md section 3), for one device: the
/// [SpaceRelay] of the family, plus the routes no family call uses yet
/// (`info`, `head`, the snapshot, the list of blobs, the push token,
/// `DELETE` of an invitation). The `RelayTransport` of docs/plan.md, lot 6;
/// the sync of the relay way, [SealedRelayTransport]
/// (`sealed_transport.dart`), runs over it through its [FamilyDevice].
///
/// Requests go through [ServerHttp], the one way of the app to the network:
/// to the address given and nowhere else, no redirect followed, no
/// certificate error skipped. The relay must be on `https://`; plain HTTP is
/// taken only towards a loopback address, and only in a debug build (the
/// tests against a relay on the machine).
///
/// The token of the device is asked for when a call needs it (a challenge,
/// signed by the device's key), kept in memory only, never written to a log
/// or a file, and asked for again a minute before it expires. A `401` on a
/// call with a token asks for a new one and sends the call once more.
///
/// Nothing is ever logged: no code, key, token or body leaves this class but
/// in its requests. Errors carry the code of section 3.6 and, when the relay
/// gives them, `limit` and `retry_after`; never the body or a token.
///
/// Made by the app through `HttpRelayClients` (`family_link.dart`, lot
/// 6e3): one per relay and identity, for the screens of the family and the
/// foreground sync. The background sync comes with lot 6e4.
class RelayTransport implements SpaceRelay, PushRelay, EntitlementRelay {
  RelayTransport(
    this.crypto,
    this.http,
    this.address, {
    required this.device,
    required this._signSecretKey,
    DateTime Function()? now,
    bool allowLoopbackHttp = kDebugMode,
  }) : _now = now ?? DateTime.now {
    // The flag counts only in a debug build, whatever the caller passes.
    if (!address.secure &&
        !(allowLoopbackHttp && relayPlainHttpAllowed(address.host))) {
      throw const RelayAddressRefused();
    }
    if (device.length != 16) throw ArgumentError('device');
  }

  final Crypto crypto;
  final ServerHttp http;
  final ServerAddress address;

  /// The device this client speaks for (16 bytes).
  final Uint8List device;
  final Uint8List _signSecretKey;
  final DateTime Function() _now;

  /// The token of each space, by `b64` id. In memory only.
  final _tokens = <String, ({String token, DateTime renewAt})>{};

  /// Until when the relay asked to wait (`429`, `retry_after`), by family of
  /// routes: no request of that family is sent before. A wait asked on the
  /// invitations does not stop the sync.
  final _pausedUntil = <_Family, DateTime>{};

  /// The longest pause taken for the data routes: a relay asking for more
  /// does not stop the sync for longer.
  static const maxDataPause = Duration(hours: 1);

  /// A token is renewed this long before it expires.
  static const renewBefore = Duration(minutes: 1);

  /// The batches asked for in one page.
  static const batchPage = 500;

  // --- Discovery and authentication (3.1) ---------------------------------

  /// `GET /v1/info`.
  Future<RelayInfo> info() async {
    final reply = await _call('GET', '/v1/info');
    return RelayInfo.fromJson(_json(reply));
  }

  /// A token of this device for [space]: the one held, or a new one.
  Future<String> _token(Uint8List space) async {
    final held = _tokens[b64(space)];
    if (held != null && _now().isBefore(held.renewAt)) return held.token;
    _tokens.remove(b64(space));
    final ids = {'space': b64(space), 'device': b64(device)};
    final challenge = _json(
      await _call('POST', '/v1/auth/challenge', json: ids),
    );
    final Uint8List nonce;
    try {
      nonce = unb64(challenge['nonce'], length: 32, what: 'nonce');
    } on FormatRejected {
      throw const RelayRefused('bad_answer');
    }
    final signature = crypto.sign(
      secretKey: _signSecretKey,
      message: concat([ascii('hcauth1'), space, device, nonce]),
    );
    final answer = _json(
      await _call(
        'POST',
        '/v1/auth/token',
        json: {...ids, 'nonce': b64(nonce), 'sig': b64(signature)},
      ),
    );
    final token = answer['token'];
    final lifetime = answer['expires_in'];
    if (token is! String || token.isEmpty || lifetime is! int) {
      throw const RelayRefused('bad_answer');
    }
    _tokens[b64(space)] = (
      token: token,
      renewAt: _now().add(Duration(seconds: lifetime) - renewBefore),
    );
    return token;
  }

  /// Forgets every token held (the app going to the background, a reset).
  void forgetTokens() => _tokens.clear();

  // --- Space (3.2) ----------------------------------------------------------

  @override
  Future<void> createSpace(
    Uint8List space,
    MembershipRecord genesis,
    List<KeyEnvelope> envelopes,
  ) async {
    await _call(
      'POST',
      '/v1/spaces',
      json: {
        'space': b64(space),
        'genesis': genesis.toJson(),
        'envelopes': [for (final e in envelopes) e.toJson()],
      },
    );
  }

  @override
  Future<RelayHead> head(Uint8List space) async {
    final reply = await _space('GET', space, '/head');
    return RelayHead.fromJson(_json(reply), time: _dateOf(reply));
  }

  /// The `Date` header of [reply] (`Tue, 01 Dec 2026 10:20:30 GMT`, the
  /// fixed format of RFC 9110), or `null` when it is absent or not in that
  /// format.
  static DateTime? _dateOf(ServerReply reply) {
    final match = _httpDate.firstMatch(reply.headers['date'] ?? '');
    if (match == null) return null;
    final month = _months.indexOf(match[2]!);
    final day = int.parse(match[1]!);
    final hour = int.parse(match[4]!);
    final minute = int.parse(match[5]!);
    final second = int.parse(match[6]!);
    if (month < 0 ||
        day < 1 ||
        day > 31 ||
        hour > 23 ||
        minute > 59 ||
        second > 60) {
      return null;
    }
    return DateTime.utc(
      int.parse(match[3]!),
      month + 1,
      day,
      hour,
      minute,
      second,
    );
  }

  static final _httpDate = RegExp(
    r'^[A-Z][a-z]{2}, (\d{2}) ([A-Z][a-z]{2}) (\d{4}) '
    r'(\d{2}):(\d{2}):(\d{2}) GMT$',
  );

  static const _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  @override
  Future<List<MembershipRecord>> log(Uint8List space, {int from = 0}) async {
    final answer = _json(
      await _space(
        'GET',
        space,
        '/log',
        query: from > 0 ? {'after': '${from - 1}'} : null,
      ),
    );
    final records = answer['records'];
    if (records is! List) throw const RelayRefused('bad_answer');
    try {
      return [for (final r in records) MembershipRecord.fromJson(r)];
    } on FormatRejected {
      throw const RelayRefused('bad_answer');
    }
  }

  @override
  Future<void> appendRecord(Uint8List space, MembershipRecord record) async {
    await _space('POST', space, '/log', json: record.toJson());
  }

  @override
  Future<void> putEnvelopes(
    Uint8List space,
    List<KeyEnvelope> envelopes,
  ) async {
    await _space(
      'POST',
      space,
      '/keys',
      json: {
        'envelopes': [for (final e in envelopes) e.toJson()],
      },
    );
  }

  /// The envelopes of this client's device: the relay gives each device
  /// only its own.
  @override
  Future<List<KeyEnvelope>> envelopes(Uint8List space, Uint8List device) async {
    if (!sameBytes(device, this.device)) {
      throw ArgumentError('the relay gives only the envelopes of the caller');
    }
    final answer = _json(await _space('GET', space, '/keys'));
    final list = answer['envelopes'];
    if (list is! List) throw const RelayRefused('bad_answer');
    try {
      return [for (final e in list) KeyEnvelope.fromJson(e)];
    } on FormatRejected {
      throw const RelayRefused('bad_answer');
    }
  }

  /// `DELETE /v1/spaces/{s}`: an admin only; erases the space at once.
  Future<void> deleteSpace(Uint8List space) async {
    await _space('DELETE', space, '');
    _tokens.remove(b64(space));
  }

  @override
  Future<Uint8List?> spaceOfRecovery(Uint8List recovery) async {
    try {
      final answer = _json(await _call('GET', '/v1/recovery/${b64(recovery)}'));
      return unb64(answer['space'], length: 16, what: 'space');
    } on RelayRefused catch (e) {
      if (e.code == 'not_found') return null;
      rethrow;
    } on FormatRejected {
      throw const RelayRefused('bad_answer');
    }
  }

  // --- Data (3.3) -----------------------------------------------------------

  @override
  Future<int> postBatch(Uint8List space, Uint8List batch) async {
    final answer = _json(await _space('POST', space, '/batches', bytes: batch));
    final pos = answer['pos'];
    if (pos is! int) throw const RelayRefused('bad_answer');
    return pos;
  }

  /// Every batch after [after], page by page. Throws [RelaySnapshotNeeded]
  /// (`410`) when the relay no longer holds the batches just after the
  /// cursor: load the snapshot, then pull after its `covers`.
  @override
  Future<List<(int, Uint8List)>> batches(
    Uint8List space, {
    int after = 0,
  }) async {
    final all = <(int, Uint8List)>[];
    var cursor = after;
    while (true) {
      final answer = _json(
        await _space(
          'GET',
          space,
          '/batches',
          query: {'after': '$cursor', 'limit': '$batchPage'},
        ),
      );
      final list = answer['batches'];
      if (list is! List) throw const RelayRefused('bad_answer');
      for (final item in list) {
        if (item is! Map) throw const RelayRefused('bad_answer');
        final pos = item['pos'];
        if (pos is! int || pos <= cursor) {
          throw const RelayRefused('bad_answer');
        }
        final Uint8List data;
        try {
          data = unb64(item['data'], what: 'data');
        } on FormatRejected {
          throw const RelayRefused('bad_answer');
        }
        all.add((pos, data));
        cursor = pos;
      }
      if (answer['more'] != true || list.isEmpty) return all;
    }
  }

  @override
  Future<void> putSnapshot(Uint8List space, Uint8List snapshot) async {
    await _space('PUT', space, '/snapshot', bytes: snapshot);
  }

  @override
  Future<Uint8List?> snapshot(Uint8List space) async {
    try {
      return (await _space('GET', space, '/snapshot')).body;
    } on RelayRefused catch (e) {
      if (e.code == 'not_found') return null;
      rethrow;
    }
  }

  @override
  Future<void> putBlob(Uint8List space, Uint8List id, Uint8List blob) async {
    await _space('PUT', space, '/blobs/${b64(id)}', bytes: blob);
  }

  @override
  Future<Uint8List?> blob(Uint8List space, Uint8List id) async {
    try {
      return (await _space('GET', space, '/blobs/${b64(id)}')).body;
    } on RelayRefused catch (e) {
      if (e.code == 'not_found') return null;
      rethrow;
    }
  }

  @override
  Future<void> deleteBlob(Uint8List space, Uint8List id) async {
    try {
      await _space('DELETE', space, '/blobs/${b64(id)}');
    } on RelayRefused catch (e) {
      if (e.code != 'not_found') rethrow;
    }
  }

  @override
  Future<List<RelayBlob>> blobs(Uint8List space) async {
    final all = <RelayBlob>[];
    String? after;
    Uint8List? cursor;
    while (true) {
      final answer = _json(
        await _space('GET', space, '/blobs', query: {'after': ?after}),
      );
      final list = answer['blobs'];
      if (list is! List) throw const RelayRefused('bad_answer');
      for (final item in list) {
        final blob = RelayBlob.fromJson(item);
        // The relay lists in id order: an id not after the cursor is a
        // relay repeating itself, which would loop for ever.
        if (cursor != null && _compare(blob.id, cursor) <= 0) {
          throw const RelayRefused('bad_answer');
        }
        all.add(blob);
        cursor = blob.id;
        after = b64(blob.id);
      }
      if (answer['more'] != true || list.isEmpty) return all;
    }
  }

  /// Byte order of two ids, as the relay sorts them.
  static int _compare(Uint8List a, Uint8List b) {
    for (var i = 0; i < a.length && i < b.length; i++) {
      if (a[i] != b[i]) return a[i] - b[i];
    }
    return a.length - b.length;
  }

  // --- Invitations (3.4) ----------------------------------------------------

  // The invitation routes carry the token of [space] (the relay takes the
  // space from the token), so each call names it.

  @override
  Future<void> createInvite(
    Uint8List space,
    Uint8List invite,
    Uint8List proof,
  ) async {
    await _call(
      'POST',
      '/v1/invites',
      tokenOf: space,
      json: {'invite': b64(invite), 'proof': b64(proof)},
    );
  }

  @override
  Future<void> claimInvite(
    Uint8List invite,
    Uint8List proof,
    Uint8List nonce,
    Uint8List box,
  ) async {
    await _call(
      'POST',
      '/v1/invites/${b64(invite)}/claim',
      json: {'proof': b64(proof), 'nonce': b64(nonce), 'box': b64(box)},
    );
  }

  @override
  Future<({Uint8List nonce, Uint8List box})?> invite(
    Uint8List space,
    Uint8List invite,
  ) async {
    final answer = _json(
      await _call('GET', '/v1/invites/${b64(invite)}', tokenOf: space),
    );
    if (answer['state'] != 'claimed') return null;
    try {
      return (
        nonce: unb64(answer['nonce'], length: 24, what: 'nonce'),
        box: unb64(answer['box'], what: 'box'),
      );
    } on FormatRejected {
      throw const RelayRefused('bad_answer');
    }
  }

  /// `DELETE /v1/invites/{i}`; `404` counts as done.
  Future<void> deleteInvite(Uint8List space, Uint8List invite) async {
    try {
      await _call('DELETE', '/v1/invites/${b64(invite)}', tokenOf: space);
    } on RelayRefused catch (e) {
      if (e.code != 'not_found') rethrow;
    }
  }

  // --- Push (3.5) -----------------------------------------------------------

  /// `PUT /v1/spaces/{s}/push`: the push token of this device.
  Future<void> setPushToken(
    Uint8List space, {
    required String platform,
    required String token,
    bool sandbox = false,
  }) async {
    if (platform != 'apns' && platform != 'fcm') {
      throw ArgumentError('platform');
    }
    await _space(
      'PUT',
      space,
      '/push',
      json: {'platform': platform, 'token': token, 'sandbox': sandbox},
    );
  }

  /// `DELETE /v1/spaces/{s}/push`.
  Future<void> clearPushToken(Uint8List space) async {
    await _space('DELETE', space, '/push');
  }

  /// `PUT /v1/spaces/{s}/push` with any target of lot 6e4b: an APNs or FCM
  /// token, or a UnifiedPush endpoint with its keys. Replaces the device's
  /// target wholly.
  @override
  Future<void> setPush(Uint8List space, PushTarget target) async {
    await _space('PUT', space, '/push', json: target.toJson());
  }

  @override
  Future<void> clearPush(Uint8List space) => clearPushToken(space);

  // --- Entitlement (3.5) ----------------------------------------------------

  /// `POST /v1/spaces/{s}/entitlement`: the proof of a purchase of the store,
  /// to attach to [space]. The relay checks it with the store; the app never
  /// decides by itself that a space is paid. `400` is `bad_request`, `409`
  /// (a purchase attached to another space) is `conflict`.
  @override
  Future<EntitlementAnswer> sendEntitlement(
    Uint8List space,
    EntitlementProof proof,
  ) async {
    final reply = await _space(
      'POST',
      space,
      '/entitlement',
      json: proof.toJson(),
    );
    return EntitlementAnswer.fromJson(_json(reply));
  }

  // --- Requests -------------------------------------------------------------

  Future<ServerReply> _space(
    String method,
    Uint8List space,
    String route, {
    Map<String, String>? query,
    Object? json,
    Uint8List? bytes,
  }) {
    return _call(
      method,
      '/v1/spaces/${b64(space)}$route',
      tokenOf: space,
      query: query,
      json: json,
      bytes: bytes,
    );
  }

  /// Sends one request; with [tokenOf], with the token of that space. The
  /// answer of a `2xx`; anything else throws a [RelayRefused].
  Future<ServerReply> _call(
    String method,
    String route, {
    Uint8List? tokenOf,
    Map<String, String>? query,
    Object? json,
    Uint8List? bytes,
    bool again = false,
  }) async {
    final family = _familyOf(route);
    final paused = _pausedUntil[family];
    if (paused != null) {
      final left = paused.difference(_now());
      if (left > Duration.zero) {
        throw RelayRateLimited(retryAfter: (left.inMilliseconds + 999) ~/ 1000);
      }
      _pausedUntil.remove(family);
    }
    final headers = <String, String>{'accept': 'application/json'};
    Uint8List? body;
    if (json != null) {
      headers['content-type'] = 'application/json';
      body = Uint8List.fromList(utf8.encode(jsonEncode(json)));
    } else if (bytes != null) {
      headers['content-type'] = 'application/octet-stream';
      body = bytes;
    }
    if (tokenOf != null) {
      headers['authorization'] = 'Bearer ${await _token(tokenOf)}';
    }
    final reply = await http.send(
      method,
      address.resolve(route, query),
      headers: headers,
      body: body,
    );
    if (reply.status >= 200 && reply.status < 300) return reply;
    if (reply.status == 401 && tokenOf != null && !again) {
      // The token expired or was dropped on the relay: one new token, one
      // more try.
      _tokens.remove(b64(tokenOf));
      return _call(
        method,
        route,
        tokenOf: tokenOf,
        query: query,
        json: json,
        bytes: bytes,
        again: true,
      );
    }
    throw _refusal(reply, family);
  }

  RelayRefused _refusal(ServerReply reply, _Family family) {
    Map<String, Object?> body = const {};
    try {
      final decoded = jsonDecode(utf8.decode(reply.body));
      if (decoded is Map<String, Object?>) body = decoded;
    } on FormatException {
      // Not the JSON of section 3.6 (a proxy's page): the status alone.
    }
    final limit = body['limit'] is int ? body['limit']! as int : null;
    switch (reply.status) {
      case 413:
        return RelayQuotaExceeded(limit: limit);
      case 429:
        var wait = body['retry_after'] is int
            ? body['retry_after']! as int
            : int.tryParse(reply.headers['retry-after'] ?? '') ?? 60;
        if (wait < 1) wait = 1;
        if (family == _Family.data && wait > maxDataPause.inSeconds) {
          wait = maxDataPause.inSeconds;
        }
        _pausedUntil[family] = _now().add(Duration(seconds: wait));
        return RelayRateLimited(retryAfter: wait, limit: limit);
      case 410:
        return const RelaySnapshotNeeded();
      case 402:
        return const RelayPaymentRequired();
    }
    // A `5xx`, with or without the JSON of section 3.6 (a proxy's page in
    // front of a relay that restarts), is the relay out of service for now,
    // as `503` is: tried again, never a refusal for good.
    if (reply.status >= 500 && reply.status < 600) {
      return const RelayRefused('unavailable');
    }
    final code = body['error'];
    if (code is String && _codes.contains(code)) return RelayRefused(code);
    return RelayRefused(_byStatus[reply.status] ?? 'server_error');
  }

  static _Family _familyOf(String route) {
    if (route.startsWith('/v1/invites')) return _Family.invites;
    if (route.startsWith('/v1/spaces')) return _Family.data;
    return _Family.anonymous;
  }

  static const _codes = {
    'bad_request',
    'unauthorized',
    'forbidden',
    'not_found',
    'conflict',
    'unavailable',
  };

  static const _byStatus = {
    400: 'bad_request',
    401: 'unauthorized',
    403: 'forbidden',
    404: 'not_found',
    405: 'bad_request',
    409: 'conflict',
    415: 'bad_request',
  };

  static Map<String, Object?> _json(ServerReply reply) {
    try {
      final decoded = jsonDecode(utf8.decode(reply.body));
      if (decoded is Map<String, Object?>) return decoded;
    } on FormatException {
      // Below.
    }
    throw const RelayRefused('bad_answer');
  }
}

/// The families of routes a `429` pauses apart: the invitations, the routes
/// without a token (`info`, the token, recovery), the data of a space.
enum _Family { invites, anonymous, data }

/// A relay address that is not `https://` (plain HTTP is taken only
/// towards a loopback address, in a debug build).
class RelayAddressRefused implements Exception {
  const RelayAddressRefused();

  @override
  String toString() => 'RelayAddressRefused';
}

/// `413`: over the quota of the space (or a size limit); [limit] in bytes
/// when the relay gives it.
class RelayQuotaExceeded extends RelayRefused {
  const RelayQuotaExceeded({this.limit}) : super('too_large');

  final int? limit;

  @override
  String toString() => 'RelayQuotaExceeded(limit: $limit)';
}

/// `429`: too many requests. No request goes to this relay for
/// [retryAfter] seconds; a call made before throws this again at once.
class RelayRateLimited extends RelayRefused {
  const RelayRateLimited({required this.retryAfter, this.limit})
    : super('rate_limited');

  final int retryAfter;
  final int? limit;

  @override
  String toString() => 'RelayRateLimited(retryAfter: $retryAfter)';
}

/// `410`: the batches after the cursor are gone from the relay; load the
/// snapshot and pull after its `covers`.
class RelaySnapshotNeeded extends RelayRefused {
  const RelaySnapshotNeeded() : super('gone');

  @override
  String toString() => 'RelaySnapshotNeeded';
}

/// `402`: the relay asks for an entitlement (docs/protocol.md section 3.5):
/// what this phone sends is refused, what it reads is not. Not an error of
/// the sync: the changes stay in the queue and go once the space is paid
/// (lot 7, `FamilySync`).
class RelayPaymentRequired extends RelayRefused {
  const RelayPaymentRequired() : super('payment_required');

  @override
  String toString() => 'RelayPaymentRequired';
}

/// The answer of `GET /v1/info`.
class RelayInfo {
  const RelayInfo({
    required this.protocols,
    required this.features,
    required this.entitlementRequired,
    required this.apns,
    required this.fcm,
    required this.limits,
    this.unifiedPush = false,
    this.vapid,
  });

  final List<int> protocols;
  final List<String> features;
  final bool entitlementRequired;
  final bool apns;
  final bool fcm;

  /// The relay wakes UnifiedPush endpoints (lot 6e4b), signed with the
  /// VAPID key [vapid] (87 characters of base64url).
  final bool unifiedPush;
  final String? vapid;

  /// What the relay wakes, for the choice of the channel.
  RelayPush get push =>
      RelayPush(apns: apns, fcm: fcm, unifiedPush: unifiedPush, vapid: vapid);

  /// The limits the relay announces, by name (`space_bytes`...).
  final Map<String, int> limits;

  /// Whether this app can speak to the relay: protocol 1.
  bool get speaksV1 => protocols.contains(1);

  factory RelayInfo.fromJson(Map<String, Object?> json) {
    final push = json['push'];
    final limits = json['limits'];
    final protocols = json['protocols'];
    final features = json['features'];
    if ((protocols != null && protocols is! List) ||
        (features != null && features is! List) ||
        (push != null && push is! Map) ||
        (limits != null && limits is! Map)) {
      throw const RelayRefused('bad_answer');
    }
    return RelayInfo(
      protocols: [
        for (final p in (protocols as List?) ?? const [])
          if (p is int) p,
      ],
      features: [
        for (final f in (features as List?) ?? const [])
          if (f is String) f,
      ],
      entitlementRequired: json['entitlement_required'] == true,
      apns: push is Map && push['apns'] == true,
      fcm: push is Map && push['fcm'] == true,
      unifiedPush: push is Map && push['unifiedpush'] == true,
      // A key of another form is never given to a distributor.
      vapid: switch (json['vapid']) {
        final String v when RegExp(r'^[A-Za-z0-9_-]{87}$').hasMatch(v) => v,
        _ => null,
      },
      limits: {
        if (limits is Map)
          for (final MapEntry(:key, :value) in limits.entries)
            if (key is String && value is int) key: value,
      },
    );
  }
}
