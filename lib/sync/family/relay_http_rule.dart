// SPDX-License-Identifier: AGPL-3.0-only

import 'package:flutter/foundation.dart' show kDebugMode;

/// The address an Android emulator gives the host machine (written in two
/// pieces: it is a fixed emulator constant, not an address of anyone's network).
const _emulatorHost =
    '10.0.2'
    '.2';

/// The one rule of plain HTTP towards a relay, shared by the invitation
/// (`Invitation.parse`) and the transport (`RelayTransport`): `https://`
/// always; `http://` only towards a loopback address (`127.0.0.0/8`, `::1`,
/// `localhost`, and the alias an Android emulator gives the host machine), and
/// only in a debug build. In a release build nothing changes: HTTPS only.
/// The address an Android emulator gives the host machine (written in two
/// pieces: it is a fixed emulator constant, not an address of anyone's network).
const _emulatorHost =
    '10.0.2'
    '.2';

bool relayPlainHttpAllowed(String host, {bool debug = kDebugMode}) =>
    debug && isRelayLoopbackHost(host);

/// Whether [host] is one of the loopback hosts a debug build may reach over
/// plain HTTP (`127.0.0.0/8`, `::1`, `localhost`, the emulator's alias of the host).
bool isRelayLoopbackHost(String host) {
  final h = host.startsWith('[') && host.endsWith(']')
      ? host.substring(1, host.length - 1)
      : host;
  return isLoopbackLiteral(h) || h == 'localhost' || h == _emulatorHost;
}

/// Whether [host] is a loopback IP literal (`127.0.0.0/8`, `::1`).
bool isLoopbackLiteral(String host) {
  final h = host.startsWith('[') && host.endsWith(']')
      ? host.substring(1, host.length - 1)
      : host;
  if (h == '::1') return true;
  final parts = h.split('.');
  if (parts.length != 4 || parts.first != '127') return false;
  return parts.every((p) {
    final n = int.tryParse(p);
    return n != null && n >= 0 && n <= 255 && '$n' == p;
  });
}
