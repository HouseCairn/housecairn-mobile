// SPDX-License-Identifier: AGPL-3.0-only

import 'package:material_ui/material_ui.dart';

import '../design/theme.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import '../l10n/app_localizations.dart';

// What the relay sees (lot 8): every sentence below is in docs/threat-model.md
// ("Compromised or curious relay", "Store (Apple, Google) and push services")
// and docs/protocol.md. A sentence that promises more than they hold does not
// go in; test/relay_sees_test.dart keeps the screen to this list.

/// A short screen, from the start of a family space and from Settings: what
/// the relay cannot read, what it does see, and what it can still do.
class RelaySeesScreen extends StatelessWidget {
  const RelaySeesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return HcScaffold(
      title: l10n.relaySeesTitle,
      body: HcScreenList(
        children: [
          const SizedBox(height: HcSpace.s2),
          Text(l10n.relaySeesIntro, style: HcText.body),
          HcSectionHeading(l10n.relaySeesCannotHeading),
          _Points(
            keyPrefix: 'relay-cannot',
            points: [
              l10n.relaySeesCannotContent,
              l10n.relaySeesCannotNames,
              l10n.relaySeesCannotForge,
            ],
          ),
          HcSectionHeading(l10n.relaySeesSeesHeading),
          _Points(
            keyPrefix: 'relay-sees',
            points: [
              l10n.relaySeesSeesSpace,
              l10n.relaySeesSeesRhythm,
              l10n.relaySeesSeesAddress,
              l10n.relaySeesSeesDeleted,
              l10n.relaySeesSeesSubscription,
            ],
          ),
          HcSectionHeading(l10n.relaySeesCanHeading),
          _Points(keyPrefix: 'relay-can', points: [l10n.relaySeesCanHarm]),
          const SizedBox(height: HcSpace.s4),
          Text(
            l10n.relaySeesOwnServer,
            key: const Key('relay-sees-own-server'),
            style: HcText.body,
          ),
        ],
      ),
    );
  }
}

class _Points extends StatelessWidget {
  const _Points({required this.keyPrefix, required this.points});

  final String keyPrefix;
  final List<String> points;

  @override
  Widget build(BuildContext context) {
    return HcCard(
      child: Padding(
        padding: const EdgeInsets.all(HcSpace.s4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < points.length; i++)
              Padding(
                padding: EdgeInsets.only(
                  bottom: i == points.length - 1 ? 0 : HcSpace.s3,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('•  ', style: HcText.body),
                    Expanded(
                      child: Text(
                        points[i],
                        key: Key('$keyPrefix-$i'),
                        style: HcText.body,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
