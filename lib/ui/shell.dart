// SPDX-License-Identifier: AGPL-3.0-only

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/repository.dart';
import '../design/carnet.dart' show HcAddButton;
import '../design/icons.dart';
import '../design/page.dart';
import '../design/theme.dart';
import '../design/tokens.dart';
import '../l10n/app_localizations.dart';
import 'add_sheet.dart';
import 'sections.dart';
import 'server_sync.dart';
import 'state.dart';
import 'subscription_screen.dart';

/// The sections of the bar at the bottom, in this order: To do, Home, the "+"
/// that is not a section but the sheet of what can be added, Stock, More
/// (web ADR 0104, docs/adr/0022). Projects and Budget are views of Home, as
/// on the web.
enum Section { today, rooms, stock, more }

/// The app shell: one navigator per section, so that each section keeps its
/// own screens when another one is opened, and the bottom bar.
class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  Section _current = Section.today;
  final _navigators = {
    for (final section in Section.values) section: GlobalKey<NavigatorState>(),
  };

  /// The slot of the "+" in the bar, between Home and Stock.
  static const _addSlot = 2;

  /// The slot of a section in the bar: the "+" takes the third one.
  static int _slotOf(Section section) =>
      section.index >= _addSlot ? section.index + 1 : section.index;

  /// What the "+" adds, for the current home: a sheet of five entries, then
  /// the form of the one chosen, on the navigator of the section on screen,
  /// so that Back returns there. Without a home, or on an archived one, which
  /// nothing can be added to, it does nothing.
  Future<void> _add() async {
    final home = AppScope.of(context).current;
    if (home == null || home.archivedAt != null) return;
    final entry = await showAddSheet(context);
    final navigator = _navigators[_current]!.currentState;
    if (entry == null || navigator == null || !navigator.mounted) return;
    await openAddEntry(navigator, entry, home.id);
  }

  void _select(int slot) {
    if (slot == _addSlot) {
      unawaited(_add());
      return;
    }
    final section = Section.values[slot > _addSlot ? slot - 1 : slot];
    if (section == _current) {
      // A second tap on the current section goes back to its root.
      _navigators[section]!.currentState?.popUntil((route) => route.isFirst);
    } else {
      setState(() => _current = section);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final navigator = _navigators[_current]!.currentState;
        if (navigator != null && navigator.canPop()) {
          // `maybePop`, not `pop`: a screen that cannot be left (the
          // recovery code, until it is written down) says so with a
          // `PopScope`, which `pop` would walk through.
          await navigator.maybePop();
        } else if (_current != Section.today) {
          setState(() => _current = Section.today);
        } else {
          await SystemNavigator.pop();
        }
      },
      child: Scaffold(
        body: IndexedStack(
          index: _current.index,
          children: [
            for (final section in Section.values)
              Navigator(
                key: _navigators[section],
                observers: [HcBackTitles()],
                onGenerateRoute: (settings) => MaterialPageRoute<void>(
                  settings: settings,
                  builder: (context) => sectionRoot(section),
                ),
              ),
          ],
        ),
        // The bar of the web (`.nav`): white, a line above, the five
        // sections with the icons of the web, the current one in bold.
        bottomNavigationBar: DecoratedBox(
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: HcColors.border)),
          ),
          // The labels of the bar keep their size whatever the text size of
          // the phone, as the tab bar of iOS does: five labels must stay side
          // by side on 360 px (docs/adr/0011).
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // In the third way, what the sync needs from the person
              // (lot 4b); nothing otherwise.
              const ServerSyncBanner(),
              // On a home of the server where the account only views: said
              // on every screen, as the web does, and nothing else changes.
              const _ViewOnlyBanner(),
              // In the second way, a space the relay holds read only (lot 7).
              const SubscriptionBanner(),
              MediaQuery.withNoTextScaling(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final destinations = [
                      (HcIcons.today, l10n.navToday),
                      (HcIcons.home, l10n.navRooms),
                      (HcIcons.add, l10n.navAdd),
                      (HcIcons.stock, l10n.stock),
                      (HcIcons.more, l10n.navMore),
                    ];
                    // The rule of HcWholeWords: on a phone narrower than the
                    // longest word of a label (Aujourd'hui on 320 px), all
                    // the labels come down together until it fits, in the
                    // bold of the current one, rather than be cut in two.
                    final fitted = hcWholeWordsScaler(
                      context,
                      [for (final (_, label) in destinations) label],
                      [
                        HcText.navLabel,
                        HcText.navLabel.copyWith(fontWeight: HcFont.heavy),
                      ],
                      constraints.maxWidth / destinations.length,
                    );
                    return MediaQuery(
                      data: MediaQuery.of(context).copyWith(textScaler: fitted),
                      child: NavigationBar(
                        selectedIndex: _slotOf(_current),
                        onDestinationSelected: _select,
                        destinations: [
                          for (final (i, (icon, label)) in destinations.indexed)
                            if (i == _addSlot)
                              NavigationDestination(
                                key: const Key('nav-add'),
                                icon: const HcAddButton(),
                                label: label,
                              )
                            else if (icon == HcIcons.stock)
                              _CountDestination(
                                key: const Key('nav-stock'),
                                badgeKey: const Key('nav-stock-badge'),
                                icon: icon,
                                label: label,
                                count: (state, home) => state.repository
                                    .toBuyRows(home)
                                    .then((rows) => rows.length),
                                hint: l10n.navStockToBuy,
                              )
                            else if (icon == HcIcons.today)
                              _CountDestination(
                                key: const Key('nav-today'),
                                badgeKey: const Key('nav-today-badge'),
                                icon: icon,
                                label: label,
                                count: (state, home) => state.repository
                                    .todaySummary(homeId: home)
                                    .then((summary) => summary.late),
                                hint: l10n.summaryOverdue,
                              )
                            else
                              NavigationDestination(
                                icon: HcIcon(icon),
                                label: label,
                              ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A destination of the bar with a number on its icon, as the web's bar
/// (`shell/navigation.html`, web ADR 0108): a badge from one on, nothing at
/// zero, 99+ past 99. Stock counts the articles to buy, To do the tasks
/// overdue (the badge of the mock-up). The count is spoken once, as the hint
/// of the destination ("Stock, Tab 4 of 5, 2 to buy"): the badge itself says
/// nothing, so that the label of the bar and the count do not repeat.
class _CountDestination extends StatefulWidget {
  const _CountDestination({
    super.key,
    required this.badgeKey,
    required this.icon,
    required this.label,
    required this.count,
    required this.hint,
  });

  final Key badgeKey;
  final HcIcons icon;
  final String label;

  /// The count for a home of the current state.
  final Future<int> Function(AppState state, String homeId) count;

  /// What the count is, spoken: "2 to buy".
  final String Function(int count) hint;

  @override
  State<_CountDestination> createState() => _CountDestinationState();
}

class _CountDestinationState extends State<_CountDestination> {
  Future<int>? _count;
  (int, String?)? _for;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = AppScope.of(context);
    final home = state.current;
    final key = (state.revision, home?.id);
    if (_for == key) return;
    _for = key;
    _count = home == null ? Future.value(0) : widget.count(state, home.id);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<int>(
      future: _count,
      builder: (context, snapshot) {
        final count = snapshot.data ?? 0;
        final icon = HcIcon(widget.icon);
        return NavigationDestination(
          icon: count == 0
              ? icon
              : Semantics(
                  hint: widget.hint(count),
                  child: ExcludeSemantics(
                    child: Badge(
                      key: widget.badgeKey,
                      label: Text(count > 99 ? '99+' : '$count'),
                      child: icon,
                    ),
                  ),
                ),
          label: widget.label,
        );
      },
    );
  }
}

/// The note of a home the signed-in account can see and not change (web
/// `homes/_view_only_banner.html`): under every screen of that home.
class _ViewOnlyBanner extends StatefulWidget {
  const _ViewOnlyBanner();

  @override
  State<_ViewOnlyBanner> createState() => _ViewOnlyBannerState();
}

class _ViewOnlyBannerState extends State<_ViewOnlyBanner> {
  Future<bool>? _viewOnly;
  (int, String?)? _for;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = AppScope.of(context);
    final home = state.current;
    final key = (state.revision, home?.id);
    if (_for == key) return;
    _for = key;
    _viewOnly = home == null
        ? Future.value(false)
        : state.repository.serverRole(home.id).then((r) => r == 'read_only');
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: _viewOnly,
      builder: (context, snapshot) {
        if (snapshot.data != true) return const SizedBox.shrink();
        return Semantics(
          key: const Key('view-only-banner'),
          container: true,
          child: ColoredBox(
            color: HcColors.sageSoft,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: HcSpace.s4,
                vertical: HcSpace.s2,
              ),
              child: Text(
                AppLocalizations.of(context).viewOnlyBanner,
                style: HcText.body,
              ),
            ),
          ),
        );
      },
    );
  }
}
