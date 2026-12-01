// SPDX-License-Identifier: AGPL-3.0-only

import 'dart:convert';
import 'dart:typed_data';

import '../crypto/wire.dart';

/// What a phone of the relay way keeps of its last sending so that a
/// restart of the app changes nothing on the relay (docs/protocol.md
/// section 3.3): the `seq` of its last sealed batch in [space] as [device],
/// and the batches sealed for the operations [ops] (each as the JSON text
/// it was sealed from), in the order sent.
///
/// The relay takes a batch it already holds (same device, `seq` and bytes)
/// as the position it gave it. A phone that restarts with its operations
/// still in `op_log` sends these same bytes again, under the same numbers,
/// instead of sealing them again under new ones; and its next batch takes
/// the `seq` after the last one, never one the relay already holds.
typedef SendingState = ({
  Uint8List space,
  Uint8List device,
  int seq,
  List<String> ops,
  List<Uint8List> batches,
});

/// Where [SendingState] lives. [SealedRelayTransport] writes it before a
/// batch leaves the phone, and reads it once, before its first push.
abstract interface class SendingStore {
  Future<SendingState?> read();

  Future<void> write(SendingState state);
}

/// Kept in memory: the tests, and a transport that needs no restart.
class MemorySendingStore implements SendingStore {
  SendingState? _state;

  @override
  Future<SendingState?> read() async => _state;

  @override
  Future<void> write(SendingState state) async => _state = state;
}

/// The text form of [SendingState], for a store that keeps text (the
/// `local_settings` of the database). `null` for a text that is not one.
abstract final class SendingText {
  static String encode(SendingState state) => jsonEncode({
    'space': b64(state.space),
    'device': b64(state.device),
    'seq': state.seq,
    'ops': state.ops,
    'batches': [for (final b in state.batches) b64(b)],
  });

  static SendingState? decode(String? text) {
    if (text == null) return null;
    try {
      final json = jsonDecode(text);
      if (json is! Map<String, Object?>) return null;
      final seq = json['seq'];
      final ops = json['ops'];
      final batches = json['batches'];
      if (seq is! int || seq < 0 || ops is! List || batches is! List) {
        return null;
      }
      return (
        space: unb64(json['space']! as String, length: 16),
        device: unb64(json['device']! as String, length: 16),
        seq: seq,
        ops: [for (final op in ops) op as String],
        batches: [for (final b in batches) unb64(b as String)],
      );
    } on Object {
      return null;
    }
  }
}
