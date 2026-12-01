// SPDX-License-Identifier: AGPL-3.0-only

import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'core/document_source.dart';
import 'core/local_notifier.dart';
import 'core/code_camera.dart';
import 'core/photo_source.dart';
import 'design/fonts.dart';
import 'phone.dart';
import 'sync/background_sync.dart';
import 'sync/background_task.dart';
import 'sync/server_connection.dart';
import 'ui/state.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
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
  );
  // Before the app's navigator: the end of a sign-in in the browser comes
  // back as a link to the app, which is not a route (lot 4b).
  SignInCallbacks.instance.listen();
  runApp(HousecairnApp(state: state));
}
