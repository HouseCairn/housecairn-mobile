// SPDX-License-Identifier: AGPL-3.0-only

import 'package:material_ui/material_ui.dart';

import '../data/database.dart';
import '../data/repository.dart';
import '../design/adaptive.dart';
import '../design/icons.dart';
import '../design/theme.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import '../domain/recurrence.dart' as recurrence;
import 'budget_parts.dart';
import 'guide_screens.dart';
import 'help_button.dart';
import '../l10n/app_localizations.dart';
import 'messages.dart';
import 'state.dart';

/// Homes (docs/spec.md, "Homes"): the active homes, then the archived ones;
/// create, rename, change currency or hemisphere, archive, unarchive, delete.
class HomesScreen extends StatelessWidget {
  const HomesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = AppScope.of(context);
    final active = state.homes.where((h) => h.archivedAt == null);
    final archived = state.homes.where((h) => h.archivedAt != null);
    final example = state.exampleHome;
    void open(HomeRow? home) =>
        Navigator.of(context).push(hcRoute(HomeScreen(homeId: home?.id)));
    return HcScaffold(
      title: l10n.homes,
      icon: HcIcons.homes,
      actions: const [HelpButton(page: HelpPages.homes)],
      body: HcScreenList(
        children: [
          const SizedBox(height: HcSpace.s2),
          HcCardList(
            children: [
              for (final home in active)
                HcRow(
                  leading: const HcTitleIcon(HcIcons.home, small: true),
                  title: home.name,
                  text: home.currency,
                  onTap: () => open(home),
                ),
              // The example home of the guide after the real ones, with its
              // mark (`homes/home_list.html`); the only list that shows it.
              if (example != null)
                HcRow(
                  key: const Key('homes-example'),
                  leading: const HcTitleIcon(HcIcons.home, small: true),
                  title: example.name,
                  text: example.currency,
                  pills: [HcPill(l10n.exampleMark, tone: HcPillTone.info)],
                  onTap: () => open(example),
                ),
            ],
          ),
          // After the homes in use, secondary, as on the web
          // (`homes/home_list.html`).
          HcAddButton(
            key: const Key('home-add'),
            label: l10n.addHome,
            primary: false,
            onPressed: () => open(null),
          ),
          if (archived.isNotEmpty) ...[
            HcSectionHeading(l10n.homesArchived),
            HcCardList(
              children: [
                for (final home in archived)
                  HcRow(
                    title: home.name,
                    text: home.currency,
                    onTap: () => open(home),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// A home: its form, and archive, unarchive, delete. Without [homeId], a new
/// home. An archived home is read only: only unarchive and delete.
///
/// The example home of the guide has its banner, which deletes it, and no
/// Archive nor Delete at the bottom (`homes/home_detail.html`). Opened from
/// the first step of the guide ([guide]), a new home is filled in with the
/// example home of `design/guide.json` and saving makes the example home.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.homeId, this.guide = false});

  final String? homeId;

  /// The form of step 1 of the guide: a new home that is the example home.
  final bool guide;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _currency = TextEditingController(text: 'EUR');
  String _hemisphere = recurrence.north;
  bool _loaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    final state = AppScope.of(context);
    final home = _home(state);
    if (home != null) {
      _name.text = home.name;
      _currency.text = home.currency;
      _hemisphere = home.hemisphere;
    } else if (widget.guide) {
      final language = Localizations.localeOf(context).toLanguageTag();
      state.guideContent().then((content) {
        if (!mounted) return;
        final guide = content.guide;
        final example = guide.home;
        setState(() {
          _name.text =
              '${guide.text(example['name'], guide.languageFor(language))}';
          if (example['currency'] case final String currency) {
            _currency.text = currency;
          }
          if (example['hemisphere'] case final String hemisphere
              when hemisphere == recurrence.north ||
                  hemisphere == recurrence.south) {
            _hemisphere = hemisphere;
          }
        });
      });
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _currency.dispose();
    super.dispose();
  }

  HomeRow? _home(AppState state) => widget.homeId == null
      ? null
      : state.isExample(widget.homeId)
      ? state.exampleHome
      : state.homes.where((h) => h.id == widget.homeId).firstOrNull;

  Future<void> _act(Future<void> Function(Repository repository) action) async {
    final state = AppScope.of(context);
    final navigator = Navigator.of(context);
    try {
      await action(state.repository);
    } on Refused catch (refused) {
      if (mounted) showRefusal(context, refused);
      return;
    }
    await state.refresh();
    navigator.pop();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final name = _name.text;
    final currency = _currency.text.trim().toUpperCase();
    if (widget.homeId == null && widget.guide) {
      final state = AppScope.of(context);
      final language = Localizations.localeOf(context).toLanguageTag();
      final guide = (await state.guideContent()).guide;
      await _act(
        (repository) => repository.createExampleHome(
          guide,
          language: language,
          name: name,
          currency: currency,
          hemisphere: _hemisphere,
        ),
      );
      return;
    }
    await _act(
      (repository) => widget.homeId == null
          ? repository.createHome(
              name: name,
              currency: currency,
              hemisphere: _hemisphere,
            )
          : repository.updateHome(
              widget.homeId!,
              name: name,
              currency: currency,
              hemisphere: _hemisphere,
            ),
    );
  }

  Future<void> _delete(HomeRow home) async {
    final confirmed = await showHcDialog<String>(
      context,
      (_) => _DeleteDialog(home: home),
    );
    if (confirmed == null) return;
    await _act(
      (repository) => repository.deleteHome(home.id, typedName: confirmed),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = AppScope.of(context);
    final home = _home(state);
    final archived = home?.archivedAt != null;
    final editable = !archived;
    final example = home != null && home.isExample;
    return HcScaffold(
      title: home == null ? l10n.newHome : l10n.editHome,
      icon: HcIcons.home,
      belowTitle: ExampleHomeBanner(homeId: home?.id),
      actions: [if (editable) HcBarAction(label: l10n.save, onPressed: _save)],
      body: Form(
        key: _form,
        child: HcScreenList(
          children: [
            const SizedBox(height: HcSpace.s2),
            if (home == null && widget.guide)
              Padding(
                key: const Key('home-guide-notice'),
                padding: const EdgeInsets.only(bottom: HcSpace.s4),
                child: Text(l10n.exampleNewHomeNotice, style: HcText.body),
              ),
            if (archived)
              Padding(
                padding: const EdgeInsets.only(bottom: HcSpace.s4),
                child: Text(l10n.homeArchivedNotice, style: HcText.body),
              ),
            HcCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  HcField(
                    label: l10n.homeName,
                    child: TextFormField(
                      key: const Key('home-name'),
                      controller: _name,
                      enabled: editable,
                      validator: (value) => (value ?? '').trim().isEmpty
                          ? l10n.errTitleRequired
                          : null,
                    ),
                  ),
                  HcField(
                    label: l10n.homeCurrency,
                    child: TextFormField(
                      key: const Key('home-currency'),
                      controller: _currency,
                      enabled: editable,
                      textCapitalization: TextCapitalization.characters,
                      validator: (value) =>
                          RegExp(r'^[A-Z]{3}$')
                              .hasMatch((value ?? '').trim().toUpperCase())
                          ? null
                          : l10n.errCurrencyInvalid,
                    ),
                  ),
                  HcField(
                    label: l10n.homeHemisphere,
                    child: HcSelect<String>(
                      value: _hemisphere,
                      choices: [
                        (recurrence.north, l10n.hemisphereNorth),
                        (recurrence.south, l10n.hemisphereSouth),
                      ],
                      enabled: editable,
                      onChanged: (value) => setState(() => _hemisphere = value),
                    ),
                  ),
                  fieldHelp(l10n.homeHemisphereHelp),
                ],
              ),
            ),
            // The example home goes from its banner, in one press and one
            // confirmation (web ADR 0084).
            if (home != null && !example) ...[
              // Archive and Delete in one fold, as the web's page of a home
              // (Archive the width of the column, Delete a line in the danger
              // colour).
              HcFoldSection(
                key: const Key('home-more-actions'),
                title: l10n.moreActions,
                children: [
                  if (archived)
                    OutlinedButton(
                      key: const Key('home-unarchive'),
                      onPressed: () => _act((r) => r.unarchiveHome(home.id)),
                      child: Text(l10n.homeUnarchive),
                    )
                  else
                    OutlinedButton(
                      key: const Key('home-archive'),
                      onPressed: () => _act((r) => r.archiveHome(home.id)),
                      child: Text(l10n.homeArchive),
                    ),
                  HcDeleteButton(
                    key: const Key('home-delete'),
                    label: l10n.homeDelete,
                    onPressed: () => _delete(home),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Asks for the exact name of the home before it is deleted
/// (`homes/services.py:239-252`); the button stays off until it matches.
class _DeleteDialog extends StatefulWidget {
  const _DeleteDialog({required this.home});

  final HomeRow home;

  @override
  State<_DeleteDialog> createState() => _DeleteDialogState();
}

class _DeleteDialogState extends State<_DeleteDialog> {
  final _typed = TextEditingController();

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final matches = _typed.text == widget.home.name;
    return HcDialog(
      // Scrolls at large text scales, name field and buttons stay reachable.
      scrollable: true,
      title: l10n.homeDeleteTitle(widget.home.name),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.homeDeleteBody),
          const SizedBox(height: HcSpace.s4),
          HcField(
            label: l10n.homeName,
            child: TextField(
              key: const Key('home-delete-name'),
              controller: _typed,
              onChanged: (_) => setState(() {}),
            ),
          ),
        ],
      ),
      actions: [
        HcDialogAction(
          label: l10n.cancel,
          kind: HcDialogKind.cancel,
          onPressed: () => Navigator.of(context).pop(),
        ),
        // The danger button, kept for the action that destroys
        // (`.button-danger`, design guide of the web).
        HcDialogAction(
          label: l10n.homeDeleteConfirm,
          kind: HcDialogKind.danger,
          onPressed: matches
              ? () => Navigator.of(context).pop(_typed.text)
              : null,
        ),
      ],
    );
  }
}
