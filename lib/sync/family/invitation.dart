// SPDX-License-Identifier: AGPL-3.0-only

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kDebugMode;

import '../../core/crypto.dart';
import '../crypto/wire.dart';
import 'relay_http_rule.dart';

/// The invitation of docs/protocol.md section 2.7, shown as a QR code by an
/// admin phone:
///
/// `hcinvite:1:` + `b64` of `{"r": relay, "s": space, "i": invite_id,
/// "k": secret(32), "p": inviter sign_pk}`.
class Invitation {
  Invitation({
    required this.relay,
    required this.space,
    required this.invite,
    required this.secret,
    required this.inviterSignPublicKey,
  }) {
    if (space.length != 16 || invite.length != 16) {
      throw ArgumentError('space and invite are 16 bytes');
    }
    if (secret.length != 32 || inviterSignPublicKey.length != 32) {
      throw ArgumentError('secret and key are 32 bytes');
    }
  }

  /// A new invitation of [space], with a random id and secret.
  factory Invitation.create(
    Crypto crypto, {
    required String relay,
    required Uint8List space,
    required Uint8List inviterSignPublicKey,
  }) => Invitation(
    relay: relay,
    space: space,
    invite: crypto.randomBytes(16),
    secret: crypto.randomBytes(32),
    inviterSignPublicKey: inviterSignPublicKey,
  );

  static const prefix = 'hcinvite:1:';

  /// An invitation is valid 15 minutes at most (docs/protocol.md 3.4).
  static const lifetime = Duration(minutes: 15);

  final String relay;
  final Uint8List space;
  final Uint8List invite;
  final Uint8List secret;
  final Uint8List inviterSignPublicKey;

  /// The text of the QR code. The JSON keys are written in a fixed order.
  String toText() =>
      prefix +
      b64(
        utf8.encode(
          jsonEncode({
            'r': relay,
            's': b64(space),
            'i': b64(invite),
            'k': b64(secret),
            'p': b64(inviterSignPublicKey),
          }),
        ),
      );

  /// Reads the text of a scanned QR code. Throws [FormatRejected] for
  /// anything that is not an invitation of version 1, a relay address that
  /// is not `https://` included (see below).
  ///
  /// [debug] says whether this is a debug build (the default): only then is
  /// `http://` taken, and only towards a loopback address
  /// ([relayPlainHttpAllowed], the rule of `RelayTransport`).
  factory Invitation.parse(String text, {bool debug = kDebugMode}) {
    if (!text.startsWith(prefix)) {
      throw const FormatRejected('invitation prefix');
    }
    final bytes = unb64(text.substring(prefix.length), what: 'invitation');
    final Object? json;
    try {
      json = jsonDecode(utf8.decode(bytes));
    } on FormatException {
      throw const FormatRejected('invitation is not JSON');
    }
    if (json is! Map<String, Object?>) {
      throw const FormatRejected('invitation is not an object');
    }
    final relay = json['r'];
    final uri = relay is String ? Uri.tryParse(relay) : null;
    final ok =
        uri != null &&
        uri.host.isNotEmpty &&
        (uri.scheme == 'https' ||
            (uri.scheme == 'http' &&
                relayPlainHttpAllowed(uri.host, debug: debug)));
    if (!ok) {
      throw const FormatRejected('invitation relay');
    }
    return Invitation(
      relay: relay! as String,
      space: unb64(json['s'], length: 16, what: 'space'),
      invite: unb64(json['i'], length: 16, what: 'invite'),
      secret: unb64(json['k'], length: 32, what: 'secret'),
      inviterSignPublicKey: unb64(json['p'], length: 32, what: 'inviter key'),
    );
  }

  /// `proof = hash(32, key = secret, "hcclaim" || invite_id)`: what the
  /// inviter registers with the relay and the joiner sends back. The relay
  /// never sees the secret.
  Uint8List proof(Crypto crypto) =>
      crypto.hash(concat([ascii('hcclaim'), invite]), key: secret);

  /// `kdf(secret, 1, "hcinvite")`: the key of the joiner's request.
  Uint8List requestKey(Crypto crypto) =>
      crypto.kdf(key: secret, id: 1, context: 'hcinvite');

  /// The joiner's request, sealed: `box = aead(requestKey, nonce,
  /// ad = invite_id, {"sign_pk", "box_pk", "device", "name"})`. [nonce] is
  /// random unless given (test vectors).
  ({Uint8List nonce, Uint8List box}) sealRequest(
    Crypto crypto,
    JoinRequest request, {
    Uint8List? nonce,
  }) {
    final n = nonce ?? crypto.randomBytes(24);
    return (
      nonce: n,
      box: crypto.aeadEncrypt(
        key: requestKey(crypto),
        nonce: n,
        message: request.toBytes(),
        additionalData: invite,
      ),
    );
  }

  /// The joiner's request from the [nonce] and [box] the relay gives the
  /// inviter. Throws [FormatRejected] when it does not open or has not the
  /// shape of a request.
  JoinRequest openRequest(Crypto crypto, Uint8List nonce, Uint8List box) {
    if (nonce.length != 24) throw const FormatRejected('request nonce');
    final Uint8List plain;
    try {
      plain = crypto.aeadDecrypt(
        key: requestKey(crypto),
        nonce: nonce,
        ciphertext: box,
        additionalData: invite,
      );
    } on CryptoException {
      throw const FormatRejected('request does not open');
    }
    return JoinRequest.fromBytes(plain);
  }

  /// The six-digit code both phones show: the first 4 bytes of
  /// `hash(32, key = secret, inviter_sign_pk || joiner_sign_pk ||
  /// joiner_box_pk)`, read as a big-endian unsigned integer (section 1:
  /// integers are big-endian), modulo 1 000 000, with leading zeros.
  String shortCode(Crypto crypto, JoinRequest request) {
    final digest = crypto.hash(
      concat([
        inviterSignPublicKey,
        request.signPublicKey,
        request.boxPublicKey,
      ]),
      key: secret,
    );
    final value = ByteData.sublistView(digest, 0, 4).getUint32(0);
    return (value % 1000000).toString().padLeft(6, '0');
  }
}

/// What a joining phone sends, sealed under the invitation's secret.
class JoinRequest {
  JoinRequest({
    required this.signPublicKey,
    required this.boxPublicKey,
    required this.device,
    required this.name,
  }) {
    if (signPublicKey.length != 32 || boxPublicKey.length != 32) {
      throw ArgumentError('public keys are 32 bytes');
    }
    if (device.length != 16) throw ArgumentError('device is 16 bytes');
  }

  final Uint8List signPublicKey;
  final Uint8List boxPublicKey;
  final Uint8List device;

  /// The name the person gave for themselves on the new phone.
  final String name;

  Uint8List toBytes() => utf8.encode(
    jsonEncode({
      'sign_pk': b64(signPublicKey),
      'box_pk': b64(boxPublicKey),
      'device': b64(device),
      'name': name,
    }),
  );

  factory JoinRequest.fromBytes(Uint8List bytes) {
    final Object? json;
    try {
      json = jsonDecode(utf8.decode(bytes));
    } on FormatException {
      throw const FormatRejected('request is not JSON');
    }
    if (json is! Map<String, Object?> || json['name'] is! String) {
      throw const FormatRejected('request shape');
    }
    return JoinRequest(
      signPublicKey: unb64(json['sign_pk'], length: 32, what: 'sign_pk'),
      boxPublicKey: unb64(json['box_pk'], length: 32, what: 'box_pk'),
      device: unb64(json['device'], length: 16, what: 'device'),
      name: json['name']! as String,
    );
  }
}
