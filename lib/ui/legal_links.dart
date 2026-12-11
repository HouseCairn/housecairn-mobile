// SPDX-License-Identifier: AGPL-3.0-only

import 'package:material_ui/material_ui.dart';

import '../design/tokens.dart';
import '../design/widgets.dart';
import '../l10n/app_localizations.dart';
import '../version.dart';
import 'state.dart';

/// The links to the privacy policy and the terms of use, in the language of
/// the app, opened in the browser of the system ([AppState.openUrl]). On the
/// subscription screen they are under the offers, before the purchase (App
/// Review Guideline 3.1.2 and the subscription requirements of the Apple
/// Developer Program License Agreement); in About, in the first card. The
/// keys are `<prefix>-privacy` and `<prefix>-terms`.
class LegalLinks extends StatelessWidget {
  const LegalLinks({super.key, required this.prefix});

  final String prefix;

  Future<void> _open(BuildContext context, LegalPage page) async {
    final l10n = AppLocalizations.of(context);
    final state = AppScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final language = Localizations.localeOf(context).languageCode;
    if (!await state.openUrl(legalAddress(page, language))) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.aboutBetaCannotOpen)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Wrap(
      spacing: HcSpace.s6,
      children: [
        HcLink(
          l10n.legalPrivacy,
          key: Key('$prefix-privacy'),
          onTap: () => _open(context, LegalPage.privacy),
        ),
        HcLink(
          l10n.legalTerms,
          key: Key('$prefix-terms'),
          onTap: () => _open(context, LegalPage.terms),
        ),
      ],
    );
  }
}
