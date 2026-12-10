// SPDX-License-Identifier: AGPL-3.0-only

// The system of the phone, for the tests of the app lock (lot 8): what it can
// check, what it answers, what the app asked, and what was flagged secret.

import 'package:housecairn_mobile/core/app_lock.dart';

class FakeAuth implements SystemAuth {
  FakeAuth({this.hasAuth = true, this.accepts = true});

  /// The phone has a biometric or a code.
  bool hasAuth;

  /// What the system answers when asked.
  bool accepts;

  /// The reasons shown, one per prompt.
  final asked = <String>[];

  @override
  Future<bool> available() async => hasAuth;

  @override
  Future<bool> authenticate(String reason) async {
    asked.add(reason);
    return accepts;
  }
}

class FakePrivacy implements ScreenPrivacy {
  /// Every call, in order: `true` hidden, `false` shown again.
  final calls = <bool>[];

  bool get hidden => calls.isNotEmpty && calls.last;

  @override
  Future<void> secure(bool on) async => calls.add(on);
}

/// A clock the test moves.
class TestClock {
  TestClock([DateTime? start]) : now = start ?? DateTime.utc(2026, 12, 10, 12);

  DateTime now;

  DateTime call() => now;

  void advance(Duration by) => now = now.add(by);
}
