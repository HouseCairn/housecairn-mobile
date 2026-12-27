// SPDX-License-Identifier: AGPL-3.0-only

import 'package:material_ui/material_ui.dart';

import '../design/theme.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import '../l10n/app_localizations.dart';
import 'bought_sheet.dart' show showHcSheet;
import 'state.dart';

/// The sheet that shares the list to buy, as the mock-up draws it: the plain
/// text that will be sent, Share (the share sheet of the system) and Close.
/// The household already sees the list in the app: this is for a message to
/// someone who does not.
Future<void> showShareListSheet(BuildContext context, {required String text}) =>
    showHcSheet<void>(context, (context) => ShareListSheet(text: text));

class ShareListSheet extends StatelessWidget {
  const ShareListSheet({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = AppScope.of(context);
    return ColoredBox(
      key: const Key('share-list-sheet'),
      color: HcColors.surface,
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(HcSpace.s4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text(l10n.toBuyShare, style: HcText.cardTitle),
              ),
              const SizedBox(height: HcSpace.s1),
              Text(
                l10n.toBuyShareHint,
                style: HcText.bodySmall.copyWith(color: HcColors.textMuted),
              ),
              const SizedBox(height: HcSpace.s3),
              HcCard(
                child: SelectableText(
                  text,
                  key: const Key('share-list-text'),
                  style: HcText.body,
                ),
              ),
              const SizedBox(height: HcSpace.s3),
              FilledButton(
                key: const Key('share-list-send'),
                onPressed: () async {
                  final navigator = Navigator.of(context);
                  await state.shareText(text);
                  if (navigator.mounted) navigator.pop();
                },
                child: Text(l10n.toBuyShareSend),
              ),
              const SizedBox(height: HcSpace.s2),
              OutlinedButton(
                key: const Key('share-list-close'),
                onPressed: () => Navigator.of(context).pop(),
                child: Text(l10n.addSheetClose),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
