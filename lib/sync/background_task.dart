// SPDX-License-Identifier: AGPL-3.0-only

import 'dart:ui' show DartPluginRegistrant;

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:workmanager/workmanager.dart';

import '../phone.dart';
import '../ui/state.dart';
import 'background_sync.dart';

/// The background sync through `workmanager` (docs/adr/0018): WorkManager on
/// Android, `BGTaskScheduler` (an app refresh task) on iOS.
class WorkmanagerScheduler implements BackgroundScheduler {
  WorkmanagerScheduler._();

  static Future<WorkmanagerScheduler> initialize() async {
    await Workmanager().initialize(familySyncDispatcher);
    return WorkmanagerScheduler._();
  }

  @override
  Future<void> setInFamily(bool inFamily) async {
    if (!inFamily) {
      await Workmanager().cancelByUniqueName(familySyncTask);
      return;
    }
    await Workmanager().registerPeriodicTask(
      familySyncTask,
      familySyncTask,
      // The shortest period WorkManager takes. iOS does not read it: the
      // handler registered at launch by ios/Runner/AppDelegate.swift asks
      // the same 15 minutes as the earliest time of the next run, and the
      // system decides (docs/adr/0018).
      frequency: const Duration(minutes: 15),
      constraints: Constraints(networkType: NetworkType.connected),
      // Scheduled again at each opening: the one waiting is kept.
      existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
    );
  }
}

/// The entry of the background engine the system starts: opens the phone as
/// the app does, runs one bounded round, closes the database.
@pragma('vm:entry-point')
void familySyncDispatcher() {
  Workmanager().executeTask((task, _) async {
    DartPluginRegistrant.ensureInitialized();
    final phone = await openPhone();
    try {
      final state = AppState(
        phone.repository,
        store: phone.secrets,
        installMark: phone.installMark,
      );
      return await state.syncInBackground();
    } on Object catch (e) {
      // Nothing of the family in a log: the type only.
      debugPrint('background sync: ${e.runtimeType}');
      return false;
    } finally {
      await phone.repository.db.close();
    }
  });
}
