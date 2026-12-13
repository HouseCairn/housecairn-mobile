// SPDX-License-Identifier: AGPL-3.0-only

import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../core/crypto.dart';
import '../data/repository.dart';
import '../design/adaptive.dart';
import '../design/theme.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import '../l10n/app_localizations.dart';
import '../sync/crypto/backup.dart';
import '../sync/crypto/wire.dart';

// The screens of the encrypted export and its import (lot 5b2e,
// docs/plan.md lot 5; docs/protocol.md section 5). They work on
// `lib/data/backup_repository.dart`; the file goes out and comes in through
// [ExportScreen.share] and [ImportScreen.pick], the share sheet and the
// picker of the system, from the rows of Settings (`backup_rows.dart`, lot 8).
// The passphrase is never logged nor put in a message.

/// The name of an export file made on [day].
String backupFileName(DateTime day) {
  String two(int n) => n.toString().padLeft(2, '0');
  return 'housecairn-${day.year}-${two(day.month)}-${two(day.day)}.hcbackup';
}

Widget _errorLine(String? text) => text == null
    ? const SizedBox.shrink()
    : Padding(
        padding: const EdgeInsets.only(top: HcSpace.s3),
        child: Text(
          text,
          key: const Key('backup-error'),
          style: HcText.body.copyWith(color: HcColors.danger),
        ),
      );

/// The export: a passphrase typed twice, then the encrypted file of every
/// home of this phone handed to [share].
class ExportScreen extends StatefulWidget {
  const ExportScreen({
    super.key,
    required this.repo,
    required this.crypto,
    required this.appVersion,
    required this.limits,
    required this.share,
    required this.now,
  });

  final Repository repo;
  final Crypto crypto;
  final String appVersion;

  /// The Argon2id limits of the file: libsodium's `MODERATE` in the app.
  final ({int ops, int mem}) limits;

  /// Hands the file to the system (the share sheet: Files, a drive, a
  /// message).
  final Future<void> Function(Uint8List bytes, String name) share;
  final DateTime Function() now;

  @override
  State<ExportScreen> createState() => _ExportScreenState();
}

class _ExportScreenState extends State<ExportScreen> {
  final _passphrase = TextEditingController();
  final _again = TextEditingController();
  bool _busy = false;
  bool _done = false;
  String? _error;

  @override
  void dispose() {
    _passphrase.dispose();
    _again.dispose();
    super.dispose();
  }

  Future<void> _export() async {
    final l10n = AppLocalizations.of(context);
    final passphrase = _passphrase.text;
    String? problem;
    if (passphrase.trim().isEmpty) {
      problem = l10n.backupPassphraseRequired;
    } else if (passphrase != _again.text) {
      problem = l10n.backupPassphrasesDiffer;
    }
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _done = false;
    });
    try {
      final plaintext = await widget.repo.exportPlaintext(
        appVersion: widget.appVersion,
      );
      final file = BackupContents.seal(
        widget.crypto,
        plaintext,
        passphrase: passphrase,
        limits: widget.limits,
      );
      await widget.share(file, backupFileName(widget.now()));
      _passphrase.clear();
      _again.clear();
      if (mounted) setState(() => _done = true);
    } on Object {
      if (mounted) setState(() => _error = l10n.backupExportFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.backupExportTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(HcSpace.s4),
          children: [
            Text(l10n.backupExportHelp, style: HcText.body),
            const SizedBox(height: HcSpace.s4),
            HcField(
              label: l10n.backupPassphraseLabel,
              child: TextField(
                key: const Key('export-passphrase'),
                controller: _passphrase,
                obscureText: true,
                autocorrect: false,
                enableSuggestions: false,
              ),
            ),
            HcField(
              label: l10n.backupPassphraseAgainLabel,
              child: TextField(
                key: const Key('export-passphrase-again'),
                controller: _again,
                obscureText: true,
                autocorrect: false,
                enableSuggestions: false,
                onSubmitted: (_) => _export(),
              ),
            ),
            FilledButton(
              key: const Key('export-go'),
              onPressed: _busy ? null : _export,
              child: Text(l10n.backupExportGo),
            ),
            if (_busy) ...[
              const SizedBox(height: HcSpace.s3),
              Text(l10n.backupWorking, style: HcText.body),
            ],
            if (_done) ...[
              const SizedBox(height: HcSpace.s3),
              Text(
                l10n.backupExportDone,
                key: const Key('export-done'),
                style: HcText.body,
              ),
            ],
            _errorLine(_error),
          ],
        ),
      ),
    );
  }
}

/// The import: a file picked, its passphrase, then either a restore of
/// every home of the file (on a phone that holds none of them) or one home
/// added as a copy, next to the homes of this phone. Each asks once before
/// anything is written.
class ImportScreen extends StatefulWidget {
  const ImportScreen({
    super.key,
    required this.repo,
    required this.crypto,
    required this.maxLimits,
    required this.pick,
    required this.onImported,
    this.restore = true,
  });

  final Repository repo;
  final Crypto crypto;

  /// The highest Argon2id limits a file may ask: libsodium's `SENSITIVE`.
  final ({int ops, int mem}) maxLimits;

  /// The bytes of the file the person picked, `null` when they cancelled.
  final Future<Uint8List?> Function() pick;

  /// Called once rows were written, for the app to read its homes again.
  final VoidCallback onImported;

  /// Whether "Restore everything" is offered: alone on the phone only. In a
  /// family a restore would write its rows as if received from the family,
  /// which the phone never sends: a home comes in as a copy only.
  final bool restore;

  @override
  State<ImportScreen> createState() => _ImportScreenState();
}

class _ImportScreenState extends State<ImportScreen> {
  final _passphrase = TextEditingController();
  Uint8List? _file;
  BackupContents? _contents;
  bool _busy = false;
  bool _done = false;
  bool _homesHere = false;
  String? _error;

  @override
  void dispose() {
    _passphrase.dispose();
    super.dispose();
  }

  String _problem(AppLocalizations l10n, Object error) => switch (error) {
    WrongPassphrase() => l10n.backupWrongPassphrase,
    ArgumentError() => l10n.backupPassphraseRequired,
    BackupTooNew() => l10n.backupTooNew,
    HomesAlreadyHere() => l10n.backupHomesAlreadyHere,
    FormatRejected() => l10n.backupDamaged,
    _ => l10n.backupImportFailed,
  };

  Future<void> _run(Future<void> Function() step) async {
    final l10n = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await step();
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _error = _problem(l10n, e);
          if (e is HomesAlreadyHere) _homesHere = true;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pick() => _run(() async {
    final file = await widget.pick();
    if (file == null || !mounted) return;
    setState(() {
      _file = file;
      _contents = null;
      _homesHere = false;
    });
  });

  Future<void> _open() => _run(() async {
    final contents = BackupContents.open(
      widget.crypto,
      _file!,
      passphrase: _passphrase.text,
      maxLimits: widget.maxLimits,
    );
    widget.repo.checkBackupSchema(contents);
    if (mounted) setState(() => _contents = contents);
  });

  /// Asks before anything is written: [title], [text], Cancel and [action].
  Future<bool> _confirm(String title, String text, String action) async {
    final l10n = AppLocalizations.of(context);
    final ok = await showHcDialog<bool>(
      context,
      (context) => HcDialog(
        key: const Key('import-confirm'),
        scrollable: true,
        title: title,
        content: Text(text),
        actions: [
          HcDialogAction(
            key: const Key('import-confirm-cancel'),
            label: l10n.cancel,
            kind: HcDialogKind.cancel,
            onPressed: () => Navigator.of(context).pop(false),
          ),
          HcDialogAction(
            key: const Key('import-confirm-go'),
            label: action,
            onPressed: () => Navigator.of(context).pop(true),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  Future<void> _restore() async {
    final l10n = AppLocalizations.of(context);
    final ok = await _confirm(
      l10n.backupRestoreConfirmTitle,
      l10n.backupRestoreConfirmText,
      l10n.backupImportRestore,
    );
    if (!ok || !mounted) return;
    await _run(() async {
      await widget.repo.restoreBackup(_contents!);
      _finish();
    });
  }

  Future<void> _copy(String homeId, String name) async {
    final l10n = AppLocalizations.of(context);
    final ok = await _confirm(
      l10n.backupCopyConfirmTitle(name),
      l10n.backupCopyConfirmText,
      l10n.backupImportCopy,
    );
    if (!ok || !mounted) return;
    await _run(() async {
      await widget.repo.importHomeAsCopy(_contents!, homeId);
      _finish();
    });
  }

  void _finish() {
    _passphrase.clear();
    widget.onImported();
    if (mounted) setState(() => _done = true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final contents = _contents;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.backupImportTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(HcSpace.s4),
          children: [
            if (_done)
              Text(
                l10n.backupImportDone,
                key: const Key('import-done'),
                style: HcText.body,
              )
            else if (contents == null) ...[
              Text(l10n.backupImportHelp, style: HcText.body),
              const SizedBox(height: HcSpace.s4),
              OutlinedButton(
                key: const Key('import-pick'),
                onPressed: _busy ? null : _pick,
                child: Text(
                  _file == null
                      ? l10n.backupImportPick
                      : l10n.backupImportPickAnother,
                ),
              ),
              if (_file != null) ...[
                const SizedBox(height: HcSpace.s4),
                HcField(
                  label: l10n.backupPassphraseLabel,
                  child: TextField(
                    key: const Key('import-passphrase'),
                    controller: _passphrase,
                    obscureText: true,
                    autocorrect: false,
                    enableSuggestions: false,
                    onSubmitted: (_) => _open(),
                  ),
                ),
                FilledButton(
                  key: const Key('import-open'),
                  onPressed: _busy ? null : _open,
                  child: Text(l10n.backupImportOpen),
                ),
              ],
            ] else ...[
              Text(
                widget.restore
                    ? l10n.backupImportChoose
                    : l10n.backupImportChooseCopy,
                style: HcText.body,
              ),
              const SizedBox(height: HcSpace.s4),
              if (widget.restore && !_homesHere) ...[
                FilledButton(
                  key: const Key('import-restore'),
                  onPressed: _busy ? null : _restore,
                  child: Text(l10n.backupImportRestore),
                ),
                const SizedBox(height: HcSpace.s4),
              ],
              HcCardList(
                children: [
                  for (final (i, h) in contents.homes.indexed)
                    HcRow(
                      key: Key('import-home-$i'),
                      title: h.name,
                      pills: [if (h.archived) HcPill(l10n.backupArchived)],
                      // Two thirds of the row at most: at twice the text
                      // size the label wraps instead of running off the
                      // screen.
                      trailing: Flexible(
                        flex: 2,
                        child: Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: TextButton(
                            key: Key('import-copy-$i'),
                            onPressed: _busy ? null : () => _copy(h.id, h.name),
                            child: Text(
                              l10n.backupImportCopy,
                              textAlign: TextAlign.end,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
            if (_busy) ...[
              const SizedBox(height: HcSpace.s3),
              Text(l10n.backupWorking, style: HcText.body),
            ],
            _errorLine(_error),
          ],
        ),
      ),
    );
  }
}
