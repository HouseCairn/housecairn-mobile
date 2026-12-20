// SPDX-License-Identifier: AGPL-3.0-only

/// Address of the source code, shown on the About screen (AGPL-3.0,
/// section 13: the source of a modified version must be offered).
///
/// The version of the app is not here: the About screen reads it from the
/// platform at run time (package_info_plus), where it comes from the
/// `version` of pubspec.yaml.
const sourceAddress = 'github.com/HouseCairn/housecairn-mobile';

/// Address of the public iPhone beta (TestFlight), shown on the About screen
/// with two actions: open it, copy it. The only place that writes it.
const testFlightAddress = 'https://testflight.apple.com/join/eygTuxTT';

/// The links of the About screen, as the web's `core/about_links.py`: the
/// project site and the repositories. The documentation is
/// `docsAddress` (help_button.dart); the Android store has no address yet.
const siteAddress = 'https://housecairn.app';
const webSourceAddress = 'https://github.com/HouseCairn/housecairn';
const addonAddress = 'https://github.com/HouseCairn/home-assistant-addons';
const integrationAddress =
    'https://github.com/HouseCairn/home-assistant-housecairn';

/// The support address of the project, opened as an e-mail from the
/// subscription screen. The only place that writes it.
const supportAddress = 'support@housecairn.app';

/// The e-mail to [supportAddress]: a short subject, nothing of the person or
/// of the purchase.
final supportUri = Uri(
  scheme: 'mailto',
  path: supportAddress,
  queryParameters: const {'subject': 'HouseCairn'},
);

/// The two legal pages of the app and of the hosted relay, published on the
/// project site (`src/pages/privacy` and `src/pages/terms` of
/// HouseCairn/website).
enum LegalPage { privacy, terms }

/// The address of [page] in the language of the app: the site publishes
/// English, its source language, at the root and French under `/fr/`; any
/// other language gets the English page. Shown on the subscription screen,
/// before the purchase (App Review Guideline 3.1.2), and in About.
Uri legalAddress(LegalPage page, String languageCode) =>
    Uri.parse('$siteAddress/${languageCode == 'fr' ? 'fr/' : ''}${page.name}/');

/// The address of the relay the maintainer hosts, given to the build
/// (`--dart-define=HC_HOSTED_RELAY=https://…`), never written in the
/// repository: the one relay of the way "Family sync"
/// (docs/adr/0006-subscription.md). No screen shows it or lets the person
/// change it; to host everything themselves, people use a HouseCairn
/// server. A development build may name a relay of its own here; empty in a
/// build that names none, where Family sync is not available.
const hostedRelayAddress = String.fromEnvironment('HC_HOSTED_RELAY');
