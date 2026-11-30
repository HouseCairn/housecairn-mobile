// SPDX-License-Identifier: AGPL-3.0-only

import 'dart:typed_data';

import '../../core/crypto.dart';
import 'keys.dart';
import 'wire.dart';

/// The key envelope of docs/protocol.md section 2.6: the key of one epoch,
/// sealed for one device and signed by an admin device.
///
/// `{"epoch": e, "device": b64, "sealed": b64(seal(E[e], device box_pk)),
/// "by": b64, "sig": b64}`, `sig` over
/// `"hckey1" || space || u32(epoch) || device || sealed`.
class KeyEnvelope {
  const KeyEnvelope({
    required this.epoch,
    required this.device,
    required this.sealed,
    required this.by,
    required this.signature,
  });

  final int epoch;

  /// The device the key is sealed for (16 bytes).
  final Uint8List device;
  final Uint8List sealed;

  /// The admin device that signed it (16 bytes).
  final Uint8List by;
  final Uint8List signature;

  /// Seals [key] for the device [device] of box key [boxPublicKey], signed by
  /// the admin device [by] with [signSecretKey].
  factory KeyEnvelope.seal(
    Crypto crypto, {
    required Uint8List space,
    required EpochKey key,
    required Uint8List device,
    required Uint8List boxPublicKey,
    required Uint8List by,
    required Uint8List signSecretKey,
  }) {
    _id(space, 'space');
    _id(device, 'device');
    _id(by, 'by');
    final sealed = crypto.seal(publicKey: boxPublicKey, message: key.key);
    return KeyEnvelope(
      epoch: key.epoch,
      device: device,
      sealed: sealed,
      by: by,
      signature: crypto.sign(
        secretKey: signSecretKey,
        message: signed(space, key.epoch, device, sealed),
      ),
    );
  }

  /// The bytes `sig` covers.
  static Uint8List signed(
    Uint8List space,
    int epoch,
    Uint8List device,
    Uint8List sealed,
  ) => concat([ascii('hckey1'), space, u32(epoch), device, sealed]);

  Map<String, Object?> toJson() => {
    'epoch': epoch,
    'device': b64(device),
    'sealed': b64(sealed),
    'by': b64(by),
    'sig': b64(signature),
  };

  /// Reads an envelope; throws [FormatRejected] on a wrong shape. The
  /// signature is checked by [open].
  factory KeyEnvelope.fromJson(Object? json) {
    if (json is! Map<String, Object?>) {
      throw const FormatRejected('envelope is not an object');
    }
    final epoch = headerInt(json, 'epoch', min: 1);
    if (epoch > 0xffffffff) throw const FormatRejected('envelope epoch');
    return KeyEnvelope(
      epoch: epoch,
      device: unb64(json['device'], length: 16, what: 'device'),
      sealed: unb64(json['sealed'], length: 32 + 48, what: 'sealed'),
      by: unb64(json['by'], length: 16, what: 'by'),
      signature: unb64(json['sig'], length: 64, what: 'sig'),
    );
  }

  /// The epoch key, after checking that the envelope is for [device] in
  /// [space], that [signerPublicKey] (the key of `by` in the membership log)
  /// signed it, and that it opens with [boxKeys]. Throws [FormatRejected].
  EpochKey open(
    Crypto crypto, {
    required Uint8List space,
    required Uint8List device,
    required Uint8List signerPublicKey,
    required KeyPair boxKeys,
  }) {
    if (!sameBytes(this.device, device)) {
      throw const FormatRejected('envelope is for another device');
    }
    if (!crypto.verify(
      publicKey: signerPublicKey,
      message: signed(space, epoch, this.device, sealed),
      signature: signature,
    )) {
      throw const FormatRejected('envelope signature');
    }
    final Uint8List key;
    try {
      key = crypto.openSealed(
        publicKey: boxKeys.publicKey,
        secretKey: boxKeys.secretKey,
        box: sealed,
      );
    } on CryptoException {
      throw const FormatRejected('envelope does not open');
    }
    if (key.length != 32) throw const FormatRejected('envelope key length');
    return EpochKey(epoch, key);
  }

  static void _id(Uint8List id, String what) {
    if (id.length != 16) throw ArgumentError('$what is 16 bytes');
  }
}
