// SPDX-License-Identifier: AGPL-3.0-only

import 'package:decimal/decimal.dart';
import 'package:material_ui/material_ui.dart';

import '../data/database.dart';
import '../data/repository.dart';
import '../design/icons.dart';
import '../design/theme.dart';
import '../design/tokens.dart';
import '../design/values.dart';
import '../design/widgets.dart';
import '../domain/choices.dart';
import '../domain/budget.dart' as budget;
import '../domain/day.dart';
import '../domain/recurrence.dart' as recurrence;
import '../domain/labels.dart';
import '../l10n/app_localizations.dart';
import 'autosave.dart';
import 'budget_screens.dart' show BudgetScreen;
import 'choices.dart';
import 'equipment_screen.dart';
import 'home_selector.dart';
import 'item_screens.dart';
import 'label_screens.dart';
import 'messages.dart';
import 'occurrence_actions.dart';
import 'parts.dart';
import 'photos.dart';
import 'project_screens.dart' show ProjectScreen, ProjectsScreen;
import 'budget_parts.dart' show moneyIn;
import 'report_screens.dart';
import 'guide_screens.dart';
import 'state.dart';
import 'stock_format.dart';
import 'stock_screens.dart';
import 'task_screen.dart';
import 'templates_screen.dart';
import 'help_button.dart';

/// Home (docs/spec.md, "Screens of v1"; web ADR 0104, `rooms/room_list.html`):
/// the rooms of the current home as tiles, each with its state (late, soon,
/// up to date) and its next task, in the household's order; its second tab,
/// every item of the home (lib/ui/equipment_screen.dart); and, under the
/// rooms, the rows that lead to the equipment, the projects and the budget,
/// which are views of Home as on the web. The stock has an entry of its own
/// in the bar ([StockScreen]).
class RoomsScreen extends StatefulWidget {
  const RoomsScreen({super.key});

  @override
  State<RoomsScreen> createState() => _RoomsScreenState();
}

class _RoomsScreenState extends State<RoomsScreen> {
  int _tab = 0;

  /// The four views of Home as chips, as the web's (`rooms/_views.html`):
  /// Rooms and Equipment are in place, Projects and Costs are their own
  /// screens, which the Back button leaves.
  Widget _views(AppLocalizations l10n) => HcViewChips(
    key: const Key('rooms-tabs'),
    chips: [
      HcViewChip(
        label: l10n.roomsTab,
        selected: _tab == 0,
        chipKey: const Key('home-rooms'),
        onTap: () => setState(() => _tab = 0),
      ),
      HcViewChip(
        label: l10n.equipmentTab,
        selected: _tab == 1,
        chipKey: const Key('home-equipment'),
        onTap: () => setState(() => _tab = 1),
      ),
      HcViewChip(
        label: l10n.navProjects,
        chipKey: const Key('home-projects'),
        onTap: () =>
            Navigator.of(context).push(hcRoute(const ProjectsScreen())),
      ),
      HcViewChip(
        label: l10n.navCosts,
        chipKey: const Key('home-budget'),
        onTap: () => Navigator.of(context).push(hcRoute(const BudgetScreen())),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = AppScope.of(context);
    final home = state.current;
    final writable = home != null && home.archivedAt == null;
    final tabs = _views(l10n);
    return HcScaffold(
      title: l10n.navRooms,
      brand: true,
      brandBar: const HomeSwitch(),
      actions: const [HelpButton(page: HelpPages.rooms)],
      body: home == null
          ? const SizedBox.shrink()
          : _tab == 1
          ? EquipmentList(
              key: ValueKey('equipment-${home.id}'),
              home: home,
              tabs: tabs,
            )
          : DataView<(List<RoomRow>, Map<String, int>, HomeOverview)>(
              key: ValueKey(home.id),
              load: (r) async => (
                await r.rooms(home.id),
                await r.itemCounts(home.id),
                await r.homeOverview(home.id),
              ),
              builder: (context, data) {
                final (rooms, counts, overview) = data;
                return HcScreenList(
                  children: [
                    // What the home holds and what is overdue, in a line
                    // under the title (the web's `.lead`).
                    if (rooms.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: HcSpace.s3),
                        child: Text(
                          l10n.homeSummary(rooms.length, overview.late),
                          key: const Key('home-overdue'),
                          style: HcText.body.copyWith(
                            color: HcColors.textMuted,
                          ),
                        ),
                      ),
                    tabs,
                    if (rooms.isEmpty)
                      HcEmpty(l10n.roomsEmpty)
                    else
                      HcTileGrid(
                        children: [
                          for (final room in rooms)
                            RoomTile(
                              key: Key('room-tile-${room.id}'),
                              room: room,
                              items: counts[room.id] ?? 0,
                              state:
                                  overview.rooms[room.id] ?? const RoomState(),
                              onTap: () => Navigator.of(context).push(
                                hcRoute(
                                  RoomScreen(homeId: home.id, roomId: room.id),
                                ),
                              ),
                            ),
                        ],
                      ),
                    // After the tiles, secondary and as wide as its label,
                    // as on the web (`rooms/room_list.html`).
                    if (writable)
                      HcAddButton(
                        key: const Key('room-add'),
                        label: l10n.addRoom,
                        primary: false,
                        block: false,
                        onPressed: () =>
                            Navigator.of(context)
                                .push(hcRoute(RoomFormScreen(homeId: home.id))),
                      ),
                  ],
                );
              },
            ),
    );
  }
}

/// A room of Home as a tile (`rooms/_tile.html`, `.tile`): the icon of its
/// kind, its name, its state as a pill, and its next task with its date, or
/// that nothing is planned. The whole tile opens the room.
class RoomTile extends StatelessWidget {
  const RoomTile({
    super.key,
    required this.room,
    required this.items,
    required this.state,
    required this.onTap,
  });

  final RoomRow room;
  final int items;
  final RoomState state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // A room with nothing dated counts as up to date, as on the web.
    final (pill, tone) = switch (state.state) {
      RoomStateKind.late => (
        HcPill(l10n.tileOverdue(state.late), tone: HcPillTone.danger),
        HcPillTone.danger,
      ),
      RoomStateKind.soon => (
        HcPill(l10n.tileSoon, tone: HcPillTone.warning),
        HcPillTone.warning,
      ),
      _ => (
        HcPill(l10n.tileUpToDate, tone: HcPillTone.success),
        HcPillTone.neutral,
      ),
    };
    final next = state.next;
    return Semantics(
      container: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: HcColors.surface,
          border: Border.all(color: HcColors.border),
          borderRadius: BorderRadius.circular(HcRadius.lg),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(HcRadius.lg),
            child: Padding(
              padding: const EdgeInsets.all(HcSpace.s3),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  HcRoomIcon(kind: room.kind, tone: tone),
                  const SizedBox(height: HcSpace.s2),
                  Text(room.name, style: HcText.rowTitle),
                  const SizedBox(height: HcSpace.s1),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: pill,
                  ),
                  const SizedBox(height: HcSpace.s2),
                  Text(
                    next == null
                        ? l10n.tileNothingPlanned
                        : l10n.tileNext(next.$1, formatDay(context, next.$2)),
                    key: Key('room-next-${room.id}'),
                    style: HcText.rowText,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The tasks of a room or an item, as the rows of To do (a round Done, the
/// date and how often in pills), and the button that adds one.
class TaskRows extends StatelessWidget {
  const TaskRows({
    super.key,
    required this.homeId,
    this.roomId,
    this.itemId,
    required this.writable,
    this.heading,
    this.withTemplates = true,
    this.beforeAdd = const [],
  });

  final String homeId;
  final String? roomId;
  final String? itemId;
  final bool writable;

  /// The heading of the list; Tasks when none is given.
  final String? heading;

  /// Whether the button that adds common tasks is here, or in the fold of
  /// the page.
  final bool withTemplates;

  /// What comes under the list and above the add button: the bands of the
  /// projects of a room, as the mock-up and the web draw them.
  final List<Widget> beforeAdd;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final today = AppScope.of(context).repository.today();
    return DataView<List<TaskEntry>>(
      load: (r) => r.tasksOf(roomId: roomId, itemId: itemId),
      builder: (context, entries) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HcSectionHeading(heading ?? l10n.tasks),
          if (entries.isEmpty)
            HcEmpty(roomId != null ? l10n.noTaskYet : l10n.tasksEmpty)
          else
            HcCardList(
              children: [
                for (final entry in entries)
                  _taskRow(context, l10n, today, entry),
              ],
            ),
          ...beforeAdd,
          // After the tasks, secondary and the width of the column, as on
          // the web (`rooms/room_detail.html`, `rooms/item_detail.html`).
          if (writable) ...[
            HcAddButton(
              key: const Key('task-add'),
              label: l10n.addTaskHere,
              icon: HcIcons.add,
              primary: false,
              gap: entries.isEmpty ? HcSpace.s2 : HcSpace.s3,
              onPressed: () => Navigator.of(context).push(
                hcRoute(
                  TaskScreen(homeId: homeId, roomId: roomId, itemId: itemId),
                ),
              ),
            ),
            if (withTemplates)
              HcAddButton(
                key: const Key('task-from-template'),
                label: l10n.addFromTemplate,
                primary: false,
                onPressed: () => Navigator.of(context).push(
                  hcRoute(TemplatesScreen(homeId: homeId, roomId: roomId)),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _taskRow(
    BuildContext context,
    AppLocalizations l10n,
    Day today,
    TaskEntry entry,
  ) {
    final occurrence = entry.occurrence;
    final due = entry.dueOn;
    final task = entry.task;
    return HcTaskRow(
      key: Key('task-row-${task.id}'),
      title: task.title,
      // The date and how often in pills, as the rows of To do.
      pill: occurrence == null
          ? null
          : due == null
          ? HcPill(l10n.todayNoDate, tone: HcPillTone.ghost)
          : duePill(
              context,
              due,
              today,
              postponed: occurrence.status == 'postponed',
            ),
      extraPills: [
        if (task.repeatMode != recurrence.once)
          HcPill(
            everyLabel(l10n, task.repeatInterval, task.repeatUnit),
            tone: HcPillTone.success,
          ),
      ],
      overdue: due != null && due < today,
      strongDone: due != null && due <= today,
      doneLabel: l10n.actionDone,
      onDone: occurrence == null || writable == false
          ? null
          : () => markDone(context, occurrence.id, task.title),
      onTap: () =>
          Navigator.of(context)
              .push(hcRoute(TaskScreen(homeId: homeId, taskId: task.id))),
    );
  }
}

/// A room (`rooms/room_detail.html`): what it is and Report a problem, what
/// is to do there, its projects, its items, its memory, its stock and its
/// photos.
class RoomScreen extends StatelessWidget {
  const RoomScreen({super.key, required this.homeId, required this.roomId});

  final String homeId;
  final String roomId;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = AppScope.of(context);
    final home = state.homes.where((h) => h.id == homeId).firstOrNull;
    final writable = home != null && home.archivedAt == null;
    return DataView<
      (
        RoomRow?,
        List<ItemRow>,
        ArticleEntry?,
        List<ArticleEntry>,
        List<(ProjectRow, Decimal, int)>,
      )
    >(
      load: (r) async {
        final room = await r.room(roomId);
        final paint = room?.paintArticleId == null
            ? null
            : await r.article(room!.paintArticleId!);
        return (
          room,
          await r.itemsOf(roomId),
          paint == null
              ? null
              : ArticleEntry(paint, await r.stockLevel(paint.id)),
          await r.articlesOfRoom(roomId),
          // Each project with what it plans and how many tasks it has, for
          // its band (`projband` of the mock-up).
          [
            for (final project in await r.activeProjectsOfRoom(roomId))
              (
                project,
                (await r.projects(project.homeId))
                        .where((e) => e.project.id == project.id)
                        .firstOrNull
                        ?.amounts
                        .planned ??
                    budget.zero,
                (await r.tasksOfProject(project.id)).length,
              ),
          ],
        );
      },
      builder: (context, data) {
        final (room, items, paint, stockRows, projects) = data;
        if (room == null) {
          // Deleted meanwhile (here or on another phone): back to the list.
          return HcScaffold(
            body: HcScreenList(children: [HcEmpty(l10n.errNotFound)]),
          );
        }
        // The short values of the memory on lines of label and value, in
        // the order of the web; its notes, a long text, under their label.
        final memory = [
          (l10n.paintColour, room.paintColour),
          (l10n.paintBrand, room.paintBrand),
          (l10n.paintReference, room.paintReference),
          (l10n.paintBatch, room.paintBatch),
        ].where((m) => m.$2.isNotEmpty).toList();
        final coverings = [
          (l10n.floorCovering, room.floorCovering),
          (l10n.wallCovering, room.wallCovering),
        ].where((m) => m.$2.isNotEmpty).toList();
        void open(Widget screen) => Navigator.of(context).push(hcRoute(screen));
        final hasMemory =
            memory.isNotEmpty ||
            coverings.isNotEmpty ||
            paint != null ||
            room.memoryNotes.isNotEmpty;
        return HcScaffold(
          belowTitle: ExampleHomeBanner(homeId: homeId),
          title: room.name,
          drawsTitle: false,
          actions: actionsOrHelp([
            if (writable)
              HcBarAction(
                label: l10n.edit,
                onPressed: () =>
                    open(RoomFormScreen(homeId: homeId, roomId: roomId)),
              ),
          ], HelpPages.room),
          body: HcScreenList(
            children: [
              // The icon of its kind before the name, as the web's page
              // title (`rooms/room_detail.html`).
              HcIconTitle(
                title: room.name,
                icon: HcRoomIcon(kind: room.kind),
              ),
              if (room.notes.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: HcSpace.s2),
                  child: HcFact(l10n.fieldNotes, factText(room.notes)),
                ),
              // What is to do first (the rows of To do, the project of the
              // room, one add); nothing empty is drawn, the other adds are
              // in one fold (docs/screens/room.md of the web).
              TaskRows(
                homeId: homeId,
                roomId: roomId,
                writable: writable,
                heading: l10n.roomTodoHere,
                withTemplates: false,
                // The projects going on in the room, as bands, before the
                // button that adds a task.
                beforeAdd: [
                  for (final (project, planned, tasks) in projects)
                    HcBand(
                      key: Key('room-project-${project.id}'),
                      title: l10n.partOfProjectTitle(project.title),
                      text: [
                        if (planned != budget.zero)
                          moneyIn(context, home?.currency ?? 'EUR', planned),
                        l10n.projectTasksCount(tasks),
                      ].join(' · '),
                      onTap: () => open(
                        ProjectScreen(homeId: homeId, projectId: project.id),
                      ),
                    ),
                ],
              ),
              // What is to buy for the room, with Bought.
              if (home != null)
                ToBuySection(
                  key: ValueKey('room-to-buy-$roomId'),
                  home: home,
                  roomId: roomId,
                ),
              if (items.isNotEmpty) ...[
                HcSectionHeading(l10n.items),
                HcCardList(
                  children: [
                    for (final item in items)
                      HcRow(
                        leading: const HcTitleIcon(HcIcons.item, small: true),
                        title: item.name,
                        text: [
                          item.brand,
                          item.model,
                        ].where((t) => t.isNotEmpty).join(' · '),
                        pills: [
                          if (Repository.warrantyState(
                                item,
                                state.repository.today(),
                              ) ==
                              'active')
                            HcPill(l10n.itemWarranty, tone: HcPillTone.sand),
                        ],
                        onTap: () =>
                            open(ItemScreen(homeId: homeId, itemId: item.id)),
                      ),
                  ],
                ),
              ],
              if (hasMemory) ...[
                HcSectionHeading(l10n.roomMemory),
                HcCard(
                  key: const Key('room-memory'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (memory.isNotEmpty ||
                          coverings.isNotEmpty ||
                          paint != null)
                        HcValueList(
                          children: [
                            for (final (label, value) in memory)
                              HcValueRow(label, value),
                            // The paint left over, from the stock (lot 3b),
                            // after the batch as on the web.
                            if (paint != null)
                              HcValueRow(
                                l10n.paintArticle,
                                '',
                                child: HcValueLink(
                                  '${paint.article.name} · ${amountOf(l10n, localeOf(context), paint.article, paint.level)}',
                                  key: const Key('room-paint'),
                                  onTap: () => open(
                                    ArticleScreen(
                                      homeId: homeId,
                                      articleId: paint.article.id,
                                    ),
                                  ),
                                ),
                              ),
                            for (final (label, value) in coverings)
                              HcValueRow(label, value),
                          ],
                        ),
                      if (room.memoryNotes.isNotEmpty) ...[
                        if (memory.isNotEmpty ||
                            coverings.isNotEmpty ||
                            paint != null)
                          const SizedBox(height: HcSpace.s3),
                        HcFact(l10n.memoryNotes, factText(room.memoryNotes)),
                      ],
                    ],
                  ),
                ),
              ],
              // The stock of the room (`rooms/room_detail.html`,
              // `room_articles`): kept there, fitting one of its items, or
              // its paint left over.
              if (stockRows.isNotEmpty) ...[
                HcSectionHeading(l10n.stock),
                HcCardList(
                  key: const Key('room-stock'),
                  children: [
                    for (final entry in stockRows)
                      HcRow(
                        key: Key('room-article-${entry.article.id}'),
                        leading: const HcTitleIcon(HcIcons.stock, small: true),
                        title: entry.article.name,
                        text: [
                          amountOf(
                            l10n,
                            localeOf(context),
                            entry.article,
                            entry.level,
                          ),
                          if (entry.article.storageLocation.isNotEmpty)
                            entry.article.storageLocation,
                        ].join(' · '),
                        pills: [
                          if (entry.low)
                            HcPill(
                              l10n.articleLowStock,
                              tone: HcPillTone.warning,
                            ),
                        ],
                        onTap: () => open(
                          ArticleScreen(
                            homeId: homeId,
                            articleId: entry.article.id,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
              PhotoSection(homeId: homeId, roomId: roomId, writable: writable),
              // Every other gesture, in one fold: none of them is the first
              // thing to do in a room.
              HcFoldSection(
                key: const Key('room-more-actions'),
                title: l10n.moreActions,
                children: [
                  RecordActions(
                    children: [
                      if (writable) ...[
                        OutlinedButton(
                          key: const Key('task-from-template'),
                          onPressed: () => open(
                            TemplatesScreen(homeId: homeId, roomId: roomId),
                          ),
                          child: Text(l10n.addFromTemplate),
                        ),
                        OutlinedButton(
                          key: const Key('item-add'),
                          onPressed: () => open(
                            ItemFormScreen(homeId: homeId, roomId: roomId),
                          ),
                          child: Text(l10n.addItem),
                        ),
                        OutlinedButton(
                          key: const Key('room-memory-edit'),
                          onPressed: () => open(
                            RoomFormScreen(
                              homeId: homeId,
                              roomId: roomId,
                              memory: true,
                            ),
                          ),
                          child: Text(l10n.editMemory),
                        ),
                      ],
                      LabelButton(
                        homeId: homeId,
                        kind: LabelKind.room,
                        targetId: roomId,
                      ),
                      OutlinedButton(
                        key: const Key('room-report'),
                        onPressed: () => open(
                          ReportFormScreen(homeId: homeId, roomId: roomId),
                        ),
                        child: Text(l10n.reportProblem),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

/// The action row of a record page (design/patterns.md of the web, Record
/// page): buttons as wide as their label, on lines that wrap, never stacked
/// to the full width.
class RecordActions extends StatelessWidget {
  const RecordActions({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: HcSpace.s3),
    child: Wrap(
      spacing: HcSpace.s2,
      runSpacing: HcSpace.s2,
      children: children,
    ),
  );
}

/// The form of a room, as the web has two: its name, kind and notes (Edit),
/// or its memory, what was used and fitted in it (Edit the memory,
/// `rooms/room_memory_form.html`).
class RoomFormScreen extends StatefulWidget implements HcFormScreen {
  @override
  bool get opensAsSheet => true;

  const RoomFormScreen({
    super.key,
    required this.homeId,
    this.roomId,
    this.memory = false,
    this.fill = const {},
  });

  final String homeId;

  /// The values of **Fill in for me** of the guide: `name` and `kind`, shown
  /// on the example home only.
  final GuideFill fill;

  /// `null` for a new room.
  final String? roomId;

  /// Whether the form is the memory of the room (an existing room only).
  final bool memory;

  @override
  State<RoomFormScreen> createState() => _RoomFormScreenState();
}

class _RoomFormScreenState extends State<RoomFormScreen>
    with AutosaveSheet<RoomFormScreen> {
  final _form = GlobalKey<FormState>();

  @override
  GlobalKey<FormState> get sheetForm => _form;

  @override
  bool get existing => widget.roomId != null;

  @override
  Future<void> writeSheet(Repository repository) async {
    await repository.updateRoom(widget.roomId!, _input());
    await repository.setPaintArticle(widget.roomId!, _paintArticle);
  }

  final _name = TextEditingController();
  final _notes = TextEditingController();
  final _paintColour = TextEditingController();
  final _paintBrand = TextEditingController();
  final _paintReference = TextEditingController();
  final _paintBatch = TextEditingController();
  final _floor = TextEditingController();
  final _wall = TextEditingController();
  final _memoryNotes = TextEditingController();
  String _kind = 'other';
  bool _loaded = false;

  /// The stock article of the paint left over (`paint_article`), and the
  /// articles of the home to choose it from.
  String? _paintArticle;
  List<ArticleEntry> _articles = const [];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    final repository = AppScope.of(context).repository;
    repository.articles(widget.homeId).then((articles) {
      if (mounted) setState(() => _articles = articles);
    });
    if (widget.roomId == null) {
      _applyFill();
      return;
    }
    repository.room(widget.roomId!).then((room) {
      if (room == null || !mounted) return;
      final input = RoomInput.of(room);
      setState(() {
        _paintArticle = room.paintArticleId;
        _name.text = input.name;
        _kind = input.kind;
        _notes.text = input.notes;
        _paintColour.text = input.paintColour;
        _paintBrand.text = input.paintBrand;
        _paintReference.text = input.paintReference;
        _paintBatch.text = input.paintBatch;
        _floor.text = input.floorCovering;
        _wall.text = input.wallCovering;
        _memoryNotes.text = input.memoryNotes;
        _applyFill();
      });
      sheetLoaded();
    });
  }

  @override
  void dispose() {
    for (final c in [
      _name,
      _notes,
      _paintColour,
      _paintBrand,
      _paintReference,
      _paintBatch,
      _floor,
      _wall,
      _memoryNotes,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  /// The values of the guide that this form takes (`prefill_fields` of the
  /// web's room form): a type the list has, a name that is not empty.
  void _applyFill() {
    final fill = widget.fill;
    if (!fillsHere(context, widget.homeId, fill)) return;
    if (fill['kind'] case final String kind when roomKinds.contains(kind)) {
      _kind = kind;
    }
    if (fill['name'] case final String name when name.trim().isNotEmpty) {
      _name.text = name;
    }
  }

  /// Choosing a type fills the name in with the label of the type, as the web
  /// does, while the name is empty or still the label of the previous type;
  /// a name that was typed stays.
  void _chooseKind(String kind) {
    final l10n = AppLocalizations.of(context);
    final typed = _name.text.trim();
    final automatic = typed.isEmpty || typed == roomKindLabel(l10n, _kind);
    setState(() {
      _kind = kind;
      if (automatic && kind != 'other') _name.text = roomKindLabel(l10n, kind);
    });
    sheetChanged();
  }

  RoomInput _input() => RoomInput(
    name: _name.text,
    kind: _kind,
    notes: _notes.text,
    paintColour: _paintColour.text,
    paintBrand: _paintBrand.text,
    paintReference: _paintReference.text,
    paintBatch: _paintBatch.text,
    floorCovering: _floor.text,
    wallCovering: _wall.text,
    memoryNotes: _memoryNotes.text,
  );

  Future<void> _save() async {
    cancelAutosave();
    if (!_form.currentState!.validate()) return;
    final navigator = Navigator.of(context);
    final saved = await runChange(context, (r) async {
      if (widget.roomId == null) {
        final input = _input();
        final position = (await r.rooms(widget.homeId)).length;
        final id = await r.createRoom(
          widget.homeId,
          name: input.name,
          kind: input.kind,
          position: position,
        );
        await r.updateRoom(id, input);
        await r.setPaintArticle(id, _paintArticle);
      } else {
        await r.updateRoom(widget.roomId!, _input());
        await r.setPaintArticle(widget.roomId!, _paintArticle);
      }
    });
    if (saved) navigator.pop();
  }

  Future<void> _delete() async {
    final l10n = AppLocalizations.of(context);
    final navigator = Navigator.of(context);
    if (!await confirmDelete(
      context,
      title: l10n.deleteRoom,
      body: l10n.deleteRoomBody,
    )) {
      return;
    }
    if (!mounted) return;
    if (await runChange(context, (r) => r.deleteRoom(widget.roomId!))) {
      // The form and the room it was opened from.
      navigator.pop();
      navigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return HcScaffold(
      belowTitle: ExampleHomeBanner(homeId: widget.homeId),
      title: widget.memory
          ? l10n.roomMemory
          : widget.roomId == null
          ? l10n.newRoom
          : l10n.editRoom,
      actions: [
        Center(child: savedStatus()),
        HcBarAction(label: l10n.save, onPressed: _save),
      ],
      body: Form(
        key: _form,
        onChanged: sheetChanged,
        child: HcScreenList(
          children: [
            const SizedBox(height: HcSpace.s2),
            if (!widget.memory)
              HcCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    hcChoice<String>(
                      l10n.fieldType,
                      _kind,
                      [for (final k in roomKinds) (k, roomKindLabel(l10n, k))],
                      _chooseKind,
                      key: const Key('room-kind'),
                    ),
                    hcText(
                      l10n.fieldName,
                      _name,
                      key: const Key('room-name'),
                      validator: (v) => (v ?? '').trim().isEmpty
                          ? l10n.errTitleRequired
                          : null,
                    ),
                    hcText(l10n.fieldNotes, _notes, minLines: 2, maxLines: 6),
                  ],
                ),
              ),
            if (widget.memory)
              HcCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    hcText(l10n.paintColour, _paintColour),
                    hcText(l10n.paintBrand, _paintBrand),
                    hcText(l10n.paintReference, _paintReference),
                    hcText(l10n.paintBatch, _paintBatch),
                    if (_articles.isNotEmpty)
                      hcChoice<String?>(
                        l10n.paintArticle,
                        _articles.any((a) => a.article.id == _paintArticle)
                            ? _paintArticle
                            : null,
                        [
                          (null, l10n.paintArticleNone),
                          for (final a in _articles)
                            (a.article.id, a.article.name),
                        ],
                        (v) => setState(() => _paintArticle = v),
                        key: const Key('room-paint-article'),
                      ),
                    hcText(l10n.floorCovering, _floor),
                    hcText(l10n.wallCovering, _wall),
                    hcText(
                      l10n.memoryNotes,
                      _memoryNotes,
                      minLines: 2,
                      maxLines: 6,
                    ),
                  ],
                ),
              ),
            if (widget.roomId != null && !widget.memory) ...[
              HcDeleteButton(
                key: const Key('room-delete'),
                label: l10n.deleteRoom,
                onPressed: _delete,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
