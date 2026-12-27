// SPDX-License-Identifier: AGPL-3.0-only

import 'package:material_ui/material_ui.dart';

import '../data/repository.dart';
import '../design/icons.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import '../l10n/app_localizations.dart';
import 'about.dart';
import 'app_lock_screens.dart';
import 'backup_rows.dart';
import 'contractor_screens.dart';
import 'guide_screens.dart';
import 'home_selector.dart';
import 'homes_screen.dart';
import 'label_screens.dart';
import 'report_screens.dart';
import 'reminders_row.dart';
import 'rooms.dart';
import 'shell.dart';
import 'state.dart';
import 'stock_screens.dart' show StockScreen;
import 'today.dart';
import 'ways.dart';
import 'help_button.dart';

/// The root screen of a section.
Widget sectionRoot(Section section) => switch (section) {
  Section.today => const TodayScreen(),
  Section.rooms => const RoomsScreen(),
  Section.stock => const StockScreen(),
  Section.more => const MoreScreen(),
};

/// More, in the groups of the web and in their order (design/patterns.md of
/// the web, More): Home, Me, Help, then the group of the app, last. An entry
/// has its icon and its name; the line under it shows a state (the current
/// home, on or off) or nothing, never a definition of the name
/// (docs/writing.md, principle 2). An entry the app does not have yet is left
/// out, never moved to another group.
class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = AppScope.of(context);
    void open(Widget screen) => Navigator.of(context).push(hcRoute(screen));
    return HcScaffold(
      title: l10n.navMore,
      brand: true,
      brandBar: const HomeSwitch(),
      actions: const [HelpButton(page: HelpPages.more)],
      body: HcScreenList(
        children: [
          HcSectionHeading(l10n.moreHomeGroup),
          HcCardList(
            children: [
              if (AppScope.of(context).current case final home?)
                _ReportsRow(
                  homeId: home.id,
                  onTap: () => open(ReportsScreen(homeId: home.id)),
                ),
              HcRow(
                key: const Key('more-contractors'),
                leading: const HcIcon(HcIcons.hardhat, color: HcColors.primary),
                title: l10n.contractors,
                onTap: () => open(const ContractorsScreen()),
              ),
              if (AppScope.of(context).current case final home?
                  when !home.isExample) ...[
                HcRow(
                  key: const Key('more-labels'),
                  leading: const HcIcon(HcIcons.qr, color: HcColors.primary),
                  title: l10n.qrLabels,
                  onTap: () => open(LabelsScreen(homeId: home.id)),
                ),
              ],
              HcRow(
                key: const Key('more-homes'),
                leading: const HcIcon(HcIcons.homes, color: HcColors.primary),
                title: l10n.homes,
                text: state.current?.name,
                onTap: () => open(const HomesScreen()),
              ),
            ],
          ),
          HcSectionHeading(l10n.moreMeGroup),
          HcCardList(
            children: [
              HcRow(
                key: const Key('more-notifications'),
                leading: const HcIcon(
                  HcIcons.reminders,
                  color: HcColors.primary,
                ),
                title: l10n.notifications,
                text: state.remindersOn
                    ? l10n.notificationsOn
                    : l10n.notificationsOff,
                onTap: () => open(const NotificationsScreen()),
              ),
              // The optional lock of the app (lot 8), where the app has one.
              if (state.appLock case final lock?)
                ListenableBuilder(
                  listenable: lock,
                  builder: (context, _) => HcRow(
                    key: const Key('more-app-lock'),
                    leading: const HcIcon(
                      HcIcons.lock,
                      color: HcColors.primary,
                    ),
                    title: l10n.appLockTitle,
                    text: lock.enabled ? l10n.appLockOn : l10n.appLockOff,
                    onTap: () => open(AppLockScreen(lock: lock)),
                  ),
                ),
            ],
          ),
          HcSectionHeading(l10n.moreHelpGroup),
          HcCardList(
            children: [
              // The interactive guide, before About as on the web
              // (`core/more.py`, Help).
              HcRow(
                key: const Key('more-guide'),
                leading: const HcIcon(HcIcons.book, color: HcColors.primary),
                title: l10n.guide,
                onTap: () => openGuide(context),
              ),
              HcRow(
                key: const Key('more-about'),
                leading: const HcIcon(HcIcons.info, color: HcColors.primary),
                title: l10n.about,
                onTap: () => open(const AboutScreen()),
              ),
            ],
          ),
          HcSectionHeading(l10n.waysGroup),
          const WaysRows(),
          // The encrypted export and its import (lot 8), after the ways.
          const BackupRows(),
        ],
      ),
    );
  }
}

/// Reports in More, with the number of reports that wait, as the web's
/// "Reports (2)" (`core/more.py`, `waiting_for`); nothing after the name when
/// none waits.
class _ReportsRow extends StatefulWidget {
  const _ReportsRow({required this.homeId, required this.onTap});

  final String homeId;
  final VoidCallback onTap;

  @override
  State<_ReportsRow> createState() => _ReportsRowState();
}

class _ReportsRowState extends State<_ReportsRow> {
  Future<int>? _waiting;
  (int, String)? _for;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reload();
  }

  @override
  void didUpdateWidget(_ReportsRow old) {
    super.didUpdateWidget(old);
    _reload();
  }

  void _reload() {
    final state = AppScope.of(context);
    final key = (state.revision, widget.homeId);
    if (_for == key) return;
    _for = key;
    _waiting = state.repository.reportsWaiting(widget.homeId);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FutureBuilder<int>(
      future: _waiting,
      builder: (context, snapshot) {
        final waiting = snapshot.data ?? 0;
        return HcRow(
          key: const Key('more-reports'),
          leading: const HcIcon(HcIcons.flag, color: HcColors.primary),
          title: waiting > 0 ? '${l10n.reports} ($waiting)' : l10n.reports,
          onTap: widget.onTap,
        );
      },
    );
  }
}
