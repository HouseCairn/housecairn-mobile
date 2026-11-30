// SPDX-License-Identifier: AGPL-3.0-only

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart' as flutter_test;

/// `testWidgets` of flutter_test, which also undoes
/// `debugDefaultTargetPlatformOverride` at the end of the body.
///
/// The tests that set the override undo it with `addTearDown`. Flutter 3.47,
/// on which the app stays for now (docs/adr/0016-libsodium-binding.md),
/// checks its debug variables before the callbacks of `addTearDown`, and
/// fails such a test with "The value of a foundation debug variable was
/// changed by the test". A test file that sets the override imports
/// flutter_test with `hide testWidgets` and this one instead.
void testWidgets(
  String description,
  flutter_test.WidgetTesterCallback callback, {
  bool? skip,
  flutter_test.Timeout? timeout,
  bool semanticsEnabled = true,
  flutter_test.TestVariant<Object?> variant =
      const flutter_test.DefaultTestVariant(),
  dynamic tags,
  int? retry,
}) {
  flutter_test.testWidgets(
    description,
    (tester) async {
      try {
        await callback(tester);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    },
    skip: skip,
    timeout: timeout,
    semanticsEnabled: semanticsEnabled,
    variant: variant,
    tags: tags,
    retry: retry,
  );
}
