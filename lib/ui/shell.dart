// SPDX-License-Identifier: AGPL-3.0-only

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/repository.dart';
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
                                icon: const HcIcon(HcIcons.add),
                                label: label,
                              )
                            else if (icon == HcIcons.stock)
                              _StockDestination(
                                key: const Key('nav-stock'),
                                icon: icon,
                                label: label,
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

/// The destination of Stock with the number of articles to buy on its icon,
/// as the web's bar (`shell/navigation.html`, web ADR 0108): a badge from one
/// article on, nothing at zero, 99+ past 99. The count is spoken once, as the
/// hint of the destination (\"Stock, Tab 4 of 5, 2 to buy\"): the badge itself
/// says nothing, so that the label of the bar and the count do not repeat.
class _StockDestination extends StatefulWidget {
  const _StockDestination({super.key, required this.icon, required this.label});

  final HcIcons icon;
  final String label;

  @override
  State<_StockDestination> createState() => _StockDestinationState();
}

class _StockDestinationState extends State<_StockDestination> {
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
    _count = home == null
        ? Future.value(0)
        : state.repository
              .articles(home.id, low: true)
              .then((entries) => entries.length);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FutureBuilder<int>(
      future: _count,
      builder: (context, snapshot) {
        final count = snapshot.data ?? 0;
        final icon = HcIcon(widget.icon);
        return NavigationDestination(
          icon: count == 0
              ? icon
              : Semantics(
                  hint: l10n.navStockToBuy(count),
                  child: ExcludeSemantics(
                    child: Badge(
                      key: const Key('nav-stock-badge'),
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
