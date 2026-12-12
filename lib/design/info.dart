// SPDX-License-Identifier: AGPL-3.0-only

import 'package:cupertino_ui/cupertino_ui.dart' show showCupertinoModalPopup;
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'icons.dart';
import 'page.dart';
import 'theme.dart';
import 'tokens.dart';

// The help that opens on demand (docs/writing.md, principle 3): an ⓘ beside a
// figure, a field or a choice opens a short sheet, three sentences at most.
// The screen keeps the action and the state; the why and the how go here.
// The "?" of the bar (`HelpButton`) stays the way to the documentation of the
// whole screen.

/// The ⓘ button: a 48 px target, read by screen readers as
/// "[subject]: more information", which opens [text] in a sheet titled
/// [subject].
class HcInfoButton extends StatelessWidget {
  const HcInfoButton({super.key, required this.subject, required this.text});

  /// What the sheet is about: its title, and the name the button is read
  /// with. Usually the label or the title it sits beside.
  final String subject;

  /// The content of the sheet: an ARB message listed in the help sheets of
  /// `test/writing_rules_test.dart`.
  final String text;

  @override
  Widget build(BuildContext context) {
    final label = AppLocalizations.of(context).infoButton(subject);
    return IconButton(
      tooltip: label,
      constraints: const BoxConstraints.tightFor(
        width: HcLayout.touchTargetLg,
        height: HcLayout.touchTargetLg,
      ),
      padding: EdgeInsets.zero,
      icon: const HcIcon(HcIcons.info, color: HcColors.primary),
      onPressed: () => showHcInfoSheet(context, title: subject, text: text),
    );
  }
}

/// Opens the sheet of an ⓘ: the sheet of iOS from the bottom on an iPhone,
/// the bottom sheet of Material on Android, as the sheet of filters. It closes
/// with its button, a swipe down, a tap outside or the back of the system.
Future<void> showHcInfoSheet(
  BuildContext context, {
  required String title,
  required String text,
}) {
  Widget sheet(BuildContext context) => _InfoSheet(title: title, text: text);
  if (hcCupertino(Theme.of(context).platform)) {
    return showCupertinoModalPopup<void>(
      context: context,
      builder: (context) =>
          Material(type: MaterialType.transparency, child: sheet(context)),
    );
  }
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: HcColors.surface,
    builder: sheet,
  );
}

class _InfoSheet extends StatelessWidget {
  const _InfoSheet({required this.title, required this.text});

  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final height = MediaQuery.sizeOf(context).height;
    return ColoredBox(
      key: const Key('info-sheet'),
      color: HcColors.surface,
      child: SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: height * 0.85),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              HcSpace.s4,
              HcSpace.s4,
              HcSpace.s4,
              HcSpace.s4,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    title,
                    key: const Key('info-sheet-title'),
                    style: HcText.cardTitle,
                  ),
                ),
                const SizedBox(height: HcSpace.s2),
                Text(
                  text,
                  key: const Key('info-sheet-text'),
                  style: HcText.body,
                ),
                const SizedBox(height: HcSpace.s4),
                OutlinedButton(
                  key: const Key('info-sheet-close'),
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(l10n.infoClose),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
