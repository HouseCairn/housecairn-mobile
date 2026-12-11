// SPDX-License-Identifier: AGPL-3.0-only

import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'core/app_lock.dart';
import 'core/document_source.dart';
import 'core/local_notifier.dart';
import 'core/code_camera.dart';
import 'core/photo_source.dart';
import 'design/fonts.dart';
import 'phone.dart';
import 'subscription/in_app_billing.dart';
import 'sync/background_sync.dart';
import 'sync/background_task.dart';
import 'sync/push/push_wake.dart';
import 'sync/push/system_push.dart';
import 'sync/server_connection.dart';
import 'ui/state.dart';

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  // Started by the UnifiedPush connector for a wake-up, the app closed
  // (lot 6e4b): no screen, only the round of the background task.
  if (args.contains(unifiedPushBackgroundArgument)) {
    await wakeInBackground();
    return;
  }
  registerFontLicences();
  // Opens (or creates and migrates) the database of the phone before the
  // first screen, so that a failure shows at start.
  final phone = await openPhone();
  // The background sync with the family (lot 6e4): scheduled by the app
  // only while it is in a family.
  BackgroundScheduler? background;
  try {
    background = await WorkmanagerScheduler.initialize();
  } on Object {
    background = null;
  }
  // The camera, the gallery and the local notifications: each asks for its
  // permission at the moment of use, never here.
  late final AppState state;
  final notifier = LocalNotifier(
    onOpen: (payload) => state.openReminder(payload),
  );
  state = AppState(
    phone.repository,
    photoSource: ImagePickerSource(),
    codeCamera: PluginCodeCamera.new,
    documentSource: const FilePickerSource(),
    notifier: notifier,
    store: phone.secrets,
    installMark: phone.installMark,
    background: background,
    // The store of the phone; none in the `foss` Android build.
    billing: systemStoreBilling(),
    // The optional lock of the app, in the secure store of the phone.
    appLock: AppLock(store: phone.secrets, auth: LocalAuthSystemAuth()),
    pushSource: await _pushSource(
      onRenewed: (target) => state.pushRenewed(target),
      onWake: () => state.onPushWake(),
    ),
  );
  // Before the app's navigator: the end of a sign-in in the browser comes
  // back as a link to the app, which is not a route (lot 4b).
  SignInCallbacks.instance.listen();
  runApp(HousecairnApp(state: state));
}

/// The wake-up push of the system (lot 6e4b, docs/adr/0019); none when the
/// plugin cannot start, and the background sync remains.
Future<PushSource?> _pushSource({
  required void Function(PushTarget target) onRenewed,
  required Future<bool> Function() onWake,
}) async {
  try {
    return await systemPushSource(onRenewed: onRenewed, onWake: onWake);
  } on Object {
    return null;
  }
}

/// The engine the UnifiedPush connector starts for a message while the app
/// is closed: the phone opened as the app does, and each wake-up runs one
/// round of the background task (its lease, its guard). The engine is the
/// system's to stop.
Future<void> wakeInBackground() async {
  final phone = await openPhone();
  final state = AppState(
    phone.repository,
    store: phone.secrets,
    installMark: phone.installMark,
  );
  await UnifiedPushSource.initialize(
    onRenewed: (target) => state.pushRenewed(target),
    onWake: () => state.syncInBackground(),
  );
}
