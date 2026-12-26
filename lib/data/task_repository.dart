// SPDX-License-Identifier: AGPL-3.0-only

part of 'repository.dart';

/// Rows on a page of the list of tasks and of the history (`PAGE_SIZE` of
/// `tasks/views.py`).
const taskPageSize = 30;

/// How many rows the section In season takes at most (`ROW_LIMIT` of
/// `tasks/agenda.py`).
const seasonRowLimit = 200;

/// How far the week of the state banner of Today reaches
/// (`SUMMARY_WEEK_DAYS` of `tasks/agenda.py`).
const todaySummaryDays = 7;

/// The state of the home: how many open tasks are late, how many fall within
/// the week, and how many are open (`TodaySummary`).
class TodaySummary {
  const TodaySummary({
    required this.late,
    required this.week,
    required this.total,
  });

  final int late;
  final int week;
  final int total;

  /// The share of what is open that is not late, for the ring; all of it
  /// when nothing is open.
  double get shareOnTime => total == 0 ? 1 : (total - late) / total;
}

/// A page of open occurrences, and what is not on it.
class TaskListPage {
  const TaskListPage({
    required this.rows,
    required this.total,
    required this.hidden,
    required this.page,
  });

  final List<TodayEntry> rows;

  /// Open occurrences matching the filter, on every page.
  final int total;

  /// Open occurrences hidden until their date gets closer, when they are not
  /// shown (`hidden_count` of `TaskListView`).
  final int hidden;

  /// The page shown, from 1.
  final int page;

  int get pages => total == 0 ? 1 : (total + taskPageSize - 1) ~/ taskPageSize;
}

/// Which closed occurrences to look at (`HistoryFilter` of
/// `tasks/agenda.py`); every field is optional. Who did it comes with the
/// members of the family (lot 5).
class HistoryFilter {
  const HistoryFilter({
    this.roomId,
    this.itemId,
    this.contractorId,
    this.query = '',
    this.status = '',
    this.after,
    this.before,
  });

  final String? roomId;
  final String? itemId;
  final String? contractorId;
  final String query;

  /// `''` (done or skipped), `done` or `skipped`.
  final String status;
  final Day? after;
  final Day? before;

  bool get active => criteria > 0 || query.trim().isNotEmpty;

  /// How many criteria of the sheet Filters apply (the search field is not
  /// one of them), the count of "Filters (2)".
  int get criteria => [
    roomId,
    itemId,
    contractorId,
    status.isEmpty ? null : status,
    after,
    before,
  ].nonNulls.length;
}

/// A closed occurrence of the history, with where it happened and who was
/// involved (`where_and_who` of `tasks/templatetags/tasks_extras.py`).
class HistoryEntry {
  const HistoryEntry({
    required this.occurrence,
    required this.task,
    required this.closedOn,
    this.roomName,
    this.itemName,
    this.contractorName,
    this.cost = costs.noCost,
  });

  final OccurrenceRow occurrence;

  /// Its real cost (lib/domain/costs.dart): the stock used and the rest.
  final costs.OccurrenceCost cost;
  final TaskRow task;

  /// The day it was done; a skipped one has none, the day it was closed
  /// stands for it (`closed_on`).
  final Day closedOn;
  final String? roomName;
  final String? itemName;
  final String? contractorName;

  String get whereAndWho => [
    ?roomName,
    ?itemName,
    ?contractorName,
  ].where((p) => p.isNotEmpty).join(' · ');
}

/// The real cost of a selection, over the occurrences where one was typed
/// (`Cost` of `tasks/agenda.py`).
class HistoryCost {
  const HistoryCost(this.total, this.withCost, this.count);

  final Decimal total;
  final int withCost;
  final int count;
}

/// A page of the history and the cost of the whole selection.
class HistoryPage {
  const HistoryPage({
    required this.rows,
    required this.cost,
    required this.page,
  });

  final List<HistoryEntry> rows;
  final HistoryCost cost;
  final int page;

  int get pages =>
      cost.count == 0 ? 1 : (cost.count + taskPageSize - 1) ~/ taskPageSize;
}

/// The real cost of done occurrences, by the one rule of the web
/// (lib/domain/costs.dart, web ADR 0090, 0091, 0092).
extension OccurrenceCosts on Repository {
  /// The real cost of each of [occurrences] of [homeId], by id: [costs.noCost]
  /// for one that is not done.
  ///
  /// With a server, the prices of the draws and the plan are those the server
  /// kept (read only, schema 13). An occurrence marked done on this phone that
  /// the server has not taken yet (its status, or one of its draws, still
  /// waits in `op_log`) has none: it is estimated with the prices of the
  /// articles and the plan of its task of now, the way the web counts a
  /// closing, and the next sync replaces the estimate with the server's
  /// values. Without a server (the phone alone, the example home of the
  /// guide), nothing else keeps them: the figures are those of now.
  Future<Map<String, costs.OccurrenceCost>> costsOf(
    String homeId,
    Iterable<OccurrenceRow> occurrences,
  ) async {
    final rows = [
      for (final o in occurrences)
        if (o.status == 'done' && o.deletedAt == null) o,
    ];
    final found = {for (final o in occurrences) o.id: costs.noCost};
    if (rows.isEmpty) return found;
    final server =
        !await isExampleHome(homeId) && await serverRole(homeId) != null;
    final waitingStatus = <String>{};
    final waitingDraws = <String>{};
    if (server) {
      for (final r
          in await db
              .customSelect(
                "SELECT json_extract(body, '\$.t') AS t, "
                "json_extract(body, '\$.id') AS id, body FROM op_log "
                "WHERE json_extract(body, '\$.t') IN "
                "('tasks.occurrence', 'tasks.materialdraw')",
              )
              .get()) {
        final id = r.data['id'] as String?;
        if (id == null) continue;
        if (r.data['t'] == 'tasks.materialdraw') {
          waitingDraws.add(id);
          continue;
        }
        final op = jsonDecode(r.data['body'] as String);
        final fields = op is Map ? op[Op.fields] : null;
        if (fields is Map && fields.containsKey('status')) {
          waitingStatus.add(id);
        }
      }
    }
    final wanted = {for (final o in rows) o.id};
    final draws = await (db.select(
      db.materialDraws,
    )..where((d) => d.homeId.equalsValue(homeId) & d.deletedAt.isNull())).get();
    final articles = {
      for (final a in await (db.select(
        db.articles,
      )..where((a) => a.homeId.equalsValue(homeId))).get())
        a.id: a,
    };
    Decimal? amount(String? text) => text == null ? null : Decimal.parse(text);
    final drawsOf = <String, List<MaterialDrawRow>>{};
    for (final d in draws) {
      if (wanted.contains(d.occurrenceId)) {
        (drawsOf[d.occurrenceId] ??= []).add(d);
      }
    }
    final tasks = <String, TaskRow?>{};
    final plans = <String, costs.Planned>{};
    Future<costs.Planned> planOf(String taskId) async {
      if (plans[taskId] case final plan?) return plan;
      final task = tasks[taskId] ??= await (db.select(
        db.tasks,
      )..where((t) => t.id.equalsValue(taskId))).getSingleOrNull();
      if (task == null) return plans[taskId] = costs.noPlan;
      final inProject = await db
          .customSelect(
            'SELECT 1 FROM project_tasks l JOIN projects p ON p.id = '
            'l.project_id WHERE l.task_id = ? AND l.deleted_at IS NULL AND '
            'p.deleted_at IS NULL',
            variables: [Variable<Uint8List>(uuidBytes(taskId))],
          )
          .getSingleOrNull();
      final lines =
          await (db.select(db.taskMaterials)..where(
                (m) => m.taskId.equalsValue(taskId) & m.deletedAt.isNull(),
              ))
              .get();
      final plan = budget.stockPlan([
        for (final m in lines)
          if (articles[m.articleId] case final a? when a.deletedAt == null)
            (stock.readQuantity(m.quantity), amount(a.unitPrice)),
      ]);
      return plans[taskId] = costs.planWhenDone(
        inProject: inProject != null,
        labourBudget: amount(task.labourBudget),
        materialBudget: amount(task.materialBudget),
        materialFromStock: plan.priced > 0,
      );
    }

    for (final o in rows) {
      final mine = drawsOf[o.id] ?? const <MaterialDrawRow>[];
      final waiting = waitingStatus.contains(o.id);
      var estimated = server && waiting;
      final used = costs.stockUsed([
        for (final d in mine)
          if (!server || waiting || waitingDraws.contains(d.id))
            (
              stock.readQuantity(d.drawn),
              amount(articles[d.articleId]?.unitPrice),
            )
          else
            (stock.readQuantity(d.drawn), amount(d.unitPrice)),
      ]);
      if (server && mine.any((d) => waitingDraws.contains(d.id))) {
        estimated = true;
      }
      final planned = !server || waiting
          ? await planOf(o.taskId)
          : costs.Planned(amount(o.plannedLabour), amount(o.plannedMaterial));
      found[o.id] = costs.OccurrenceCost(
        amount(o.actualCost),
        used,
        planned,
        estimated,
      );
    }
    return found;
  }
}

extension TaskListsRepository on Repository {
  /// Runs [body] in one transaction: all or none.
  Future<T> atomic<T>(Future<T> Function() body) => db.transaction(body);

  Future<Map<String, String>> _roomNames(Iterable<String> homeIds) async => {
    for (final r in await (db.select(
      db.rooms,
    )..where((t) => t.homeId.isInValues(homeIds) & t.deletedAt.isNull())).get())
      r.id: r.name,
  };

  Future<Map<String, String>> _itemNames(Iterable<String> homeIds) async => {
    for (final i in await (db.select(
      db.items,
    )..where((t) => t.homeId.isInValues(homeIds) & t.deletedAt.isNull())).get())
      i.id: i.name,
  };

  /// The open occurrences of [homeId], the oldest due date first and no date
  /// last, 30 to a page; the hidden ones only with [showHidden], and only
  /// those of [roomId] when it is given (`TaskListView`, status open).
  Future<TaskListPage> openTasks(
    String homeId, {
    String? roomId,
    bool showHidden = false,
    int page = 1,
    String query = '',
  }) async {
    final home = await this.home(homeId);
    if (home == null) throw const Refused(Refusal.notFound);
    final today = this.today();
    Expression<bool> open(AppDatabase db) =>
        db.occurrences.deletedAt.isNull() &
        db.tasks.deletedAt.isNull() &
        db.occurrences.status.isIn(openStatuses) &
        db.occurrences.homeId.equalsValue(homeId);
    Expression<bool> shown(AppDatabase db) =>
        db.occurrences.visibleFrom.isNull() |
        db.occurrences.visibleFrom.isSmallerOrEqualValue(today.iso);
    JoinedSelectStatement<HasResultSet, dynamic> select() =>
        db.select(db.occurrences).join([
          innerJoin(db.tasks, db.tasks.id.equalsExp(db.occurrences.taskId)),
        ]);
    Expression<bool> filter(AppDatabase db) {
      var where = open(db);
      if (!showHidden) where = where & shown(db);
      if (roomId != null) where = where & db.tasks.roomId.equalsValue(roomId);
      return where;
    }

    Future<int> count(Expression<bool> where) async {
      final total = countAll();
      final row =
          await (db.selectOnly(db.occurrences).join([
                  innerJoin(
                    db.tasks,
                    db.tasks.id.equalsExp(db.occurrences.taskId),
                  ),
                ])
                ..addColumns([total])
                ..where(where))
              .getSingle();
      return row.read(total)!;
    }

    final needle = foldForSearch(query.trim());
    var hidden = 0;
    if (!showHidden) {
      hidden = await count(open(db)) - await count(open(db) & shown(db));
    }
    final rooms = await _roomNames([homeId]);
    final items = await _itemNames([homeId]);
    final order = [
      OrderingTerm(expression: db.occurrences.dueOn, nulls: NullsOrder.last),
      OrderingTerm.asc(db.occurrences.createdAt),
      OrderingTerm.asc(db.occurrences.id),
    ];
    // The page of rows is read first, then the tasks that come from a
    // report with a photo, in one query for the page.
    var photos = <String>{};
    TodayEntry entry(TypedResult row) => TodayEntry(
      occurrence: row.readTable(db.occurrences),
      task: row.readTable(db.tasks),
      home: home,
      roomName: rooms[row.readTable(db.tasks).roomId],
      itemName: items[row.readTable(db.tasks).itemId],
      hasReportPhoto: photos.contains(row.readTable(db.tasks).id),
    );

    if (needle.isNotEmpty) {
      // A search compares the folded title, room and item: the rows are read
      // once, ordered, and kept in memory for the page.
      final all =
          await (select()
                ..where(filter(db))
                ..orderBy(order))
              .get();
      final found = <TypedResult>[
        for (final row in all)
          if (matchesSearch(needle, [
            foldForSearch(row.readTable(db.tasks).title),
            foldForSearch(rooms[row.readTable(db.tasks).roomId] ?? ''),
            foldForSearch(items[row.readTable(db.tasks).itemId] ?? ''),
          ]))
            row,
      ];
      final pages = found.isEmpty
          ? 1
          : (found.length + taskPageSize - 1) ~/ taskPageSize;
      final shownPage = page.clamp(1, pages);
      final shown = found
          .skip((shownPage - 1) * taskPageSize)
          .take(taskPageSize)
          .toList();
      photos = await tasksWithReportPhoto([
        for (final row in shown) row.readTable(db.tasks).id,
      ]);
      return TaskListPage(
        rows: [for (final row in shown) entry(row)],
        total: found.length,
        hidden: hidden,
        page: shownPage,
      );
    }

    final total = await count(filter(db));
    final pages = total == 0 ? 1 : (total + taskPageSize - 1) ~/ taskPageSize;
    final shownPage = page.clamp(1, pages);
    final rows =
        await (select()
              ..where(filter(db))
              ..orderBy(order)
              ..limit(taskPageSize, offset: (shownPage - 1) * taskPageSize))
            .get();
    photos = await tasksWithReportPhoto([
      for (final row in rows) row.readTable(db.tasks).id,
    ]);
    return TaskListPage(
      rows: [for (final row in rows) entry(row)],
      total: total,
      hidden: hidden,
      page: shownPage,
    );
  }

  /// The state of the home in numbers (`today_summary` of `tasks/agenda.py`):
  /// the open occurrences that are late, those due from today to a week from
  /// now, and all of them, of [homeId] or of every active home. Hidden ones
  /// are left out, as in [todayEntries].
  Future<TodaySummary> todaySummary({String? homeId}) async {
    final homes = [
      for (final h in await activeHomes(includeExample: homeId != null))
        if (homeId == null || h.id == homeId) h.id,
    ];
    if (homes.isEmpty) return const TodaySummary(late: 0, week: 0, total: 0);
    final today = this.today();
    final weekEnd = today.addDays(todaySummaryDays).iso;
    final rows =
        await (db.select(db.occurrences).join([
              innerJoin(db.tasks, db.tasks.id.equalsExp(db.occurrences.taskId)),
            ])..where(
              db.occurrences.deletedAt.isNull() &
                  db.tasks.deletedAt.isNull() &
                  db.occurrences.status.isIn(openStatuses) &
                  db.occurrences.homeId.isInValues(homes) &
                  (db.occurrences.visibleFrom.isNull() |
                      db.occurrences.visibleFrom.isSmallerOrEqualValue(
                        today.iso,
                      )),
            ))
            .get();
    var late = 0, week = 0;
    for (final row in rows) {
      final due = row.readTable(db.occurrences).dueOn;
      if (due == null) continue;
      if (due.compareTo(today.iso) < 0) {
        late++;
      } else if (due.compareTo(weekEnd) <= 0) {
        week++;
      }
    }
    return TodaySummary(late: late, week: week, total: rows.length);
  }

  /// The section In season of Today: the open occurrences of a task limited
  /// to a season that is on, due beyond the horizon of Today or without a
  /// date (`today_sections` of `tasks/agenda.py`).
  Future<List<TodayEntry>> seasonEntries({String? homeId}) async {
    final homes = {
      for (final h in await activeHomes(includeExample: homeId != null))
        h.id: h,
    };
    if (homeId != null) homes.removeWhere((id, _) => id != homeId);
    if (homes.isEmpty) return [];
    final today = this.today();
    final horizon = today.addDays(todayHorizonDays).iso;
    final rows =
        await (db.select(db.occurrences).join([
                innerJoin(
                  db.tasks,
                  db.tasks.id.equalsExp(db.occurrences.taskId),
                ),
              ])
              ..where(
                db.occurrences.deletedAt.isNull() &
                    db.tasks.deletedAt.isNull() &
                    db.occurrences.status.isIn(openStatuses) &
                    db.occurrences.homeId.isInValues(homes.keys) &
                    db.tasks.seasonStartMonth.isNotNull() &
                    (db.occurrences.visibleFrom.isNull() |
                        db.occurrences.visibleFrom.isSmallerOrEqualValue(
                          today.iso,
                        )) &
                    (db.occurrences.dueOn.isNull() |
                        db.occurrences.dueOn.isBiggerThanValue(horizon)),
              )
              ..orderBy([
                OrderingTerm(
                  expression: db.occurrences.dueOn,
                  nulls: NullsOrder.last,
                ),
                OrderingTerm.asc(db.occurrences.createdAt),
                OrderingTerm.asc(db.occurrences.id),
              ]))
            .get();
    final rooms = await _roomNames(homes.keys);
    final items = await _itemNames(homes.keys);
    final photos = await tasksWithReportPhoto([
      for (final row in rows) row.readTable(db.tasks).id,
    ]);
    return [
      for (final row in rows)
        if (homes[row.readTable(db.tasks).homeId] != null &&
            recurrence.inSeason(
              Repository._ruleOf(row.readTable(db.tasks)),
              today,
            ))
          TodayEntry(
            occurrence: row.readTable(db.occurrences),
            task: row.readTable(db.tasks),
            home: homes[row.readTable(db.tasks).homeId]!,
            roomName: rooms[row.readTable(db.tasks).roomId],
            itemName: items[row.readTable(db.tasks).itemId],
            hasReportPhoto: photos.contains(row.readTable(db.tasks).id),
          ),
    ].take(seasonRowLimit).toList();
  }

  /// The done and skipped occurrences of [homeId], the most recent first,
  /// filtered, 30 to a page, with the real cost of the whole selection
  /// (`history` and `cost_of` of `tasks/agenda.py`).
  Future<HistoryPage> history(
    String homeId,
    HistoryFilter selection, {
    int page = 1,
  }) async {
    final rows =
        await (db.select(db.occurrences).join([
              innerJoin(db.tasks, db.tasks.id.equalsExp(db.occurrences.taskId)),
            ])..where(
              db.occurrences.deletedAt.isNull() &
                  db.tasks.deletedAt.isNull() &
                  db.occurrences.homeId.equalsValue(homeId) &
                  db.occurrences.status.isIn(closedStatuses),
            ))
            .get();
    final rooms = await _roomNames([homeId]);
    final items = await _itemNames([homeId]);
    final names = {for (final c in await contractors(homeId)) c.id: c.name};
    final query = foldForSearch(selection.query.trim());
    final real = await costsOf(homeId, [
      for (final row in rows) row.readTable(db.occurrences),
    ]);
    final entries = <HistoryEntry>[];
    for (final row in rows) {
      final occurrence = row.readTable(db.occurrences);
      final task = row.readTable(db.tasks);
      if (selection.status.isNotEmpty &&
          occurrence.status != selection.status) {
        continue;
      }
      if (selection.roomId != null && task.roomId != selection.roomId) continue;
      if (selection.itemId != null && task.itemId != selection.itemId) continue;
      if (selection.contractorId != null &&
          task.contractorId != selection.contractorId) {
        continue;
      }
      if (!matchesSearch(query, [
        foldForSearch(task.title),
        foldForSearch(occurrence.completionNote),
        foldForSearch(rooms[task.roomId] ?? ''),
        foldForSearch(items[task.itemId] ?? ''),
      ])) {
        continue;
      }
      final closedOn = occurrence.completedOn != null
          ? Day.parse(occurrence.completedOn!)
          : Day.of(
              DateTime.fromMillisecondsSinceEpoch(
                occurrence.updatedAt,
                isUtc: true,
              ).toLocal(),
            );
      if (selection.after != null && closedOn < selection.after!) continue;
      if (selection.before != null && closedOn > selection.before!) continue;
      entries.add(
        HistoryEntry(
          occurrence: occurrence,
          task: task,
          closedOn: closedOn,
          roomName: rooms[task.roomId],
          itemName: items[task.itemId],
          contractorName: names[task.contractorId],
          cost: real[occurrence.id] ?? costs.noCost,
        ),
      );
    }
    entries.sort((a, b) {
      final byDay = b.closedOn.compareTo(a.closedOn);
      if (byDay != 0) return byDay;
      final byUpdate = b.occurrence.updatedAt.compareTo(a.occurrence.updatedAt);
      return byUpdate != 0
          ? byUpdate
          : b.occurrence.id.compareTo(a.occurrence.id);
    });
    var total = Decimal.zero;
    var withCost = 0;
    for (final e in entries) {
      final cost = e.cost.total;
      if (cost == null) continue;
      total += cost;
      withCost++;
    }
    final pages = entries.isEmpty
        ? 1
        : (entries.length + taskPageSize - 1) ~/ taskPageSize;
    final shown = page.clamp(1, pages);
    return HistoryPage(
      rows: entries
          .skip((shown - 1) * taskPageSize)
          .take(taskPageSize)
          .toList(),
      cost: HistoryCost(total, withCost, entries.length),
      page: shown,
    );
  }

  /// Completes what is known of a done occurrence: the day it was done, what
  /// it really cost, a note (`update_occurrence` of `tasks/services.py`). Only
  /// a done occurrence has details; a null argument leaves its field alone.
  Future<void> updateOccurrence(
    String id, {
    Day? completedOn,
    String? actualCost,
    String? note,
  }) async {
    final current = await occurrence(id);
    if (current == null) throw const Refused(Refusal.notFound);
    await _writableHome(current.homeId);
    if (current.status != 'done') throw const Refused(Refusal.notClosed);
    final changes = <String, Object?>{};
    if (completedOn != null && completedOn.iso != current.completedOn) {
      if (completedOn > today()) throw const Refused(Refusal.futureDate);
      _checkDate(completedOn);
      changes['completed_on'] = completedOn;
    }
    if (actualCost != null) {
      final value = BudgetRepository._optionalMoney(actualCost);
      if (value != current.actualCost) changes['actual_cost'] = value;
    }
    if (note != null && note != current.completionNote) {
      if (note.length > 5000) throw const Refused(Refusal.tooLong);
      changes['completion_note'] = note;
    }
    if (changes.isEmpty) return;
    await db.transaction(() => _put('occurrences', id, changes));
  }
}

/// What a room tile of Home says about the room: late, soon or up to date,
/// and the next task that has a date (`rooms/overview.py` of the web).
class RoomState {
  const RoomState({this.state = RoomStateKind.none, this.late = 0, this.next});

  final RoomStateKind state;

  /// How many of its open tasks are overdue.
  final int late;

  /// The open task with the nearest date: its title and its date.
  final (String, Day)? next;
}

/// The state of a room (`LATE`, `SOON`, `OK` of the web); none when the room
/// has no open task with a date.
enum RoomStateKind { none, late, soon, ok }

/// What the screen Home says: the state of each room and the arrears of the
/// whole home.
class HomeOverview {
  const HomeOverview({this.rooms = const {}, this.late = 0});

  final Map<String, RoomState> rooms;

  /// Open tasks overdue in the whole home, with or without a room.
  final int late;
}

/// A task due within this many days makes its room "soon"
/// (`SOON_DAYS` of `rooms/overview.py`).
const roomSoonDays = 7;

extension HomeOverviewRepository on Repository {
  /// The state of the rooms of [homeId]: its open occurrences that have a
  /// date and are not hidden until a later day, the nearest first. A room is
  /// late when its nearest one is past, soon within [roomSoonDays] days, up
  /// to date after that.
  Future<HomeOverview> homeOverview(String homeId) async {
    final today = this.today();
    final soonUntil = today.addDays(roomSoonDays);
    final query =
        db.select(db.occurrences).join([
            innerJoin(db.tasks, db.tasks.id.equalsExp(db.occurrences.taskId)),
          ])
          ..where(
            db.occurrences.deletedAt.isNull() &
                db.tasks.deletedAt.isNull() &
                db.occurrences.homeId.equalsValue(homeId) &
                db.occurrences.status.isIn(openStatuses) &
                db.occurrences.dueOn.isNotNull() &
                (db.occurrences.visibleFrom.isNull() |
                    db.occurrences.visibleFrom.isSmallerOrEqualValue(
                      today.iso,
                    )),
          )
          ..orderBy([
            OrderingTerm.asc(db.occurrences.dueOn),
            OrderingTerm.asc(db.tasks.title),
            OrderingTerm.asc(db.occurrences.id),
          ]);
    final first = <String, (String, Day)>{};
    final late = <String, int>{};
    var lateTotal = 0;
    for (final row in await query.get()) {
      final task = row.readTable(db.tasks);
      final due = Day.parse(row.readTable(db.occurrences).dueOn!);
      final isLate = due.iso.compareTo(today.iso) < 0;
      if (isLate) lateTotal++;
      final room = task.roomId;
      if (room == null) continue;
      first.putIfAbsent(room, () => (task.title, due));
      if (isLate) late[room] = (late[room] ?? 0) + 1;
    }
    return HomeOverview(
      late: lateTotal,
      rooms: {
        for (final MapEntry(key: room, value: next) in first.entries)
          room: RoomState(
            state: next.$2.iso.compareTo(today.iso) < 0
                ? RoomStateKind.late
                : next.$2.iso.compareTo(soonUntil.iso) <= 0
                ? RoomStateKind.soon
                : RoomStateKind.ok,
            late: late[room] ?? 0,
            next: next,
          ),
      },
    );
  }
}
