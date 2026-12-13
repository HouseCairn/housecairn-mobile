// SPDX-License-Identifier: AGPL-3.0-only

import 'dart:async';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../data/repository.dart';
import '../design/icons.dart';
import '../design/info.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import '../l10n/app_localizations.dart';
import '../sync/crypto/backup.dart';
import '../sync/mode.dart';
import 'backup_screens.dart';
import 'state.dart';

/// The two rows of Settings (More, the group of the app) that open the
/// encrypted export and its import (docs/spec.md, "Export and import";
/// lot 8). Alone on the phone: export, and import as a restore or as a copy.
/// In a family: export, and import as a copy only (docs/adr/0008: a home
/// moves between families by an export and an import as a copy). With a
/// Housecairn server: none, since every home is on the server, which keeps
/// its own copies, and an import would put homes on the phone that the
/// server does not have (docs/adr/0010, "one way at a time").
class BackupRows extends StatelessWidget {
  const BackupRows({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = AppScope.of(context);
    if (state.syncMode == SyncMode.server) return const SizedBox.shrink();
    final family = state.syncMode == SyncMode.relay;
    Widget end(Key key, String subject, String text) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        HcInfoButton(key: key, subject: subject, text: text),
        const HcIcon(
          HcIcons.chevron,
          size: HcComponent.chevronSize,
          color: HcColors.textMuted,
        ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.only(top: HcSpace.s3),
      child: HcCardList(
        children: [
          HcRow(
            key: const Key('more-export'),
            title: l10n.backupExportRow,
            trailing: end(
              const Key('more-export-info'),
              l10n.backupExportRow,
              l10n.backupExportInfo,
            ),
            onTap: () => openExport(context),
          ),
          HcRow(
            key: const Key('more-import'),
            title: l10n.backupImportRow,
            trailing: end(
              const Key('more-import-info'),
              l10n.backupImportRow,
              family ? l10n.backupImportInfoFamily : l10n.backupImportInfo,
            ),
            onTap: () => openImport(context),
          ),
        ],
      ),
    );
  }
}

/// Opens the export with the limits the app writes ([Backup.exportLimits]),
/// the file handed to the share sheet of the system.
Future<void> openExport(BuildContext context) async {
  final state = AppScope.of(context);
  final navigator = Navigator.of(context);
  final version = await state.appVersion();
  await navigator.push(
    hcRoute(
      ExportScreen(
        repo: state.repository,
        crypto: state.crypto,
        appVersion: version,
        limits: Backup.exportLimits,
        now: state.repository.clock.now,
        share: (bytes, name) => shareExport(state, bytes, name),
      ),
    ),
  );
}

/// Opens the import of a file picked in the system's picker, with
/// [Backup.importMaxLimits] as the most a file may ask; a restore only alone
/// on the phone ([BackupRows]).
Future<void> openImport(BuildContext context) {
  final state = AppScope.of(context);
  return Navigator.of(context).push(
    hcRoute(
      ImportScreen(
        repo: state.repository,
        crypto: state.crypto,
        maxLimits: Backup.importMaxLimits,
        pick: state.pickBackup,
        restore: state.syncMode == SyncMode.alone,
        onImported: () => unawaited(state.refresh()),
      ),
    ),
  );
}

/// Hands the export [bytes] to the share sheet as [name], from a file of
/// the app's private directory removed once the sheet is closed. Nothing
/// goes to the network: the person picks where the file goes. Throws when
/// no app took it, so that the screen says nothing was shared.
Future<void> shareExport(AppState state, Uint8List bytes, String name) async {
  final path = state.repository.writeExportFile(bytes, name);
  try {
    final shared = await state.openFile(
      path,
      name: name,
      type: 'application/octet-stream',
    );
    if (!shared) throw const ExportNotShared();
  } finally {
    state.repository.removeExportFile(path);
  }
}

/// No app of the share sheet took the export file.
class ExportNotShared implements Exception {
  const ExportNotShared();
}
