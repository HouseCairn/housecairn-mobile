# 0018. Sync with the family in the background

- Status: proposed (lot 6e4)
- Date: 2026-12-01

## Context

Until lot 6e3 the app syncs with the relay of its family only in the foreground
(`AppState.syncWithFamily`: at the opening, on resume, after a change, from "Sync now"). The
plan (lot 6, scope) asks for the background sync. The wake-up push (APNs, FCM) is lot 6e4b and is
not part of this record: nothing here wakes the app at once.

## Decision

**The package `workmanager` 0.10.10** (Flutter Community, MIT, with its federated packages
`workmanager_android`, `workmanager_apple`, `workmanager_platform_interface`, `workmanager_web`
and `workmanager_linux`, all MIT; checked by `tool/check_licenses.dart`). It is the one package
that drives both systems from Dart: WorkManager (JobScheduler) on Android, `BGTaskScheduler` on
iOS, and starts a background Flutter engine that runs a Dart entry point. Writing the two native
schedulers and the engine start by hand would redo what it does (P1, nothing reinvented). No
other package of the app does background work.

**What runs** (`lib/sync/background_task.dart`, `lib/sync/background_sync.dart`):

- One periodic task, `app.housecairn.mobile.familySync`, scheduled while the phone is in a family
  (`AppState.enterFamily`, and again at each opening) and cancelled when it leaves
  (`AppState.leaveFamily`) or at an opening outside a family. Asked period: 15 minutes, with
  network. Kept when it already exists (`ExistingPeriodicWorkPolicy.keep`).
- The entry point opens the phone as the app does (`lib/phone.dart`: the database, the secure
  store, the mark of the install), then runs `AppState.syncInBackground`: nothing outside a
  family or during a leave; otherwise one round of `FamilySync.syncNow`, cut after
  **25 seconds**. A round can stop anywhere (cursor moved only after a page is applied, `op_log`
  pruned only once the relay took the batch), so the next round goes on from there. The task
  answers `false` (try again later) on an error other than the cut.
- **Never at the same time as the app.** The two run in two isolates with two connections to
  the database, so `FamilySync`'s own guard (one call at a time) does not cover them. A lease in
  `local_settings` (`Repository.takeSyncLease`), taken by one SQL statement, is held by the app
  for its round (2 minutes at most, given back at the end) and by the task for its budget plus 10
  seconds. The task does nothing when the app holds it; the app waits up to 35 seconds for the
  task to end, then runs its round all the same (a task killed by the system leaves a lease that
  ends by itself). Leaving the family takes it too (holder `leave`, 40 seconds of waiting at most)
  before the mark of the leave and gives it back at the end, so that a round of the task that
  started before the mark does not go on with the old link while the keys, the cursor and the log
  are forgotten; the task reads the mark again once it holds the lease.
- **The limit of the lease.** The task is cut at 25 seconds, but the round it cut (`syncNow`) is
  not stopped: it stays in flight in its isolate. The lease ends 35 seconds after the task took
  it and the leave goes on at 40 seconds at the latest, so a round still running past that can
  outlive the forgetting, and an entry in a family after it (another family, or the same one
  again). The next point is what keeps such a round from writing anything.
- **One check before each write.** Each entry in a family (a start, a join, a recovery, the
  phone back in the family it left) writes a new random entry token (`family_entry` in
  `local_settings`) in the transaction that writes the space (`Repository.setFamily`, which also
  clears the cursor and the pause); the leave clears it (`forgetFamily`). A token never comes
  back once changed. A round of `FamilySync` takes the token at its start
  (`Repository.familyEntry`, `null` when the space stored is not the space of the round or
  `family_leaving` is set: the round does not start), and a `FamilySync` runs only under the
  token of its first round. One function, `FamilySync._stillMine`, checks that the token is
  unchanged and that `family_leaving` is not set (`Repository.holdsFamilyEntry`, one statement),
  and runs before every write of the round: in the database (the maintenance of the start of the
  round, the purge of a home, the marks of a file, a file stored, `op_log` acknowledged, what
  lost on the other side, a page pulled, the rows a restart reconciles, the files swept), in the
  secure store (a blob key) and on the relay (a batch, a blob sent or deleted, an orphan deleted,
  a snapshot, and each read of the log, which may rotate the key of an admin phone). When it
  fails the round throws `RoundAborted` and ends there with `FamilySyncResult.aborted`: no sweep,
  no snapshot, nothing else. The page pulled is checked inside the transaction that applies it,
  and the cursor and the pause stay one conditional statement each, now on the token
  (`advanceSyncCursor`, `pauseSyncUntil`). Since a token never comes back, a check that passes
  also says that everything the round read since its start (the cursor, the rows of a snapshot,
  the files a sweep keeps) was of its own entry. **What remains possible:** a request to the
  relay whose check passed before the leave is marked can still reach the relay after the leave
  (a request in flight cannot be recalled): it goes to the family of the round, under its keys,
  and holds what the database held for that family when the check passed, never anything of a
  family entered after. A write of the database or the secure store follows its check with no
  request to the relay in between; only a whole leave run by the other isolate between the two
  statements would let it land after the forgetting (the cursor, the pause and a page applied
  are not exposed to this: their check and their write are one statement or one transaction).
  Writes outside a round (the admin actions of the screens, `FamilySync.purgeHome`) are not
  under this check: the leave waits for the round of the app, not for them.
- **One pause for both.** The pause a relay asks for (`429`, `Retry-After`) is kept in
  `local_settings` (`family_sync_paused_until`), not in memory: a pause received by the app also
  stops the task, and the other way round. Leaving the family clears it.
- iOS: `fetch` in `UIBackgroundModes`, the identifier in `BGTaskSchedulerPermittedIdentifiers`,
  and in `AppDelegate`, before `didFinishLaunchingWithOptions` returns, at every launch:
  `WorkmanagerPlugin.registerPeriodicTask(withIdentifier:earliestBeginInSeconds:)` for each
  identifier of that list (15 minutes as the earliest next run), then
  `WorkmanagerPlugin.registerLaunchHandlers()`, and the plugin registrant of the background
  engine. Apple requires every permitted identifier to have its handler before the launch ends.
  `workmanager_apple` 0.9.11 would otherwise register it when Dart first schedules the task,
  after the launch; iOS raises an Objective-C exception for that, which ends the app (the
  TestFlight build of `ac3f074` closed when a phone joined a family, then at every opening).
  `.github/scripts/check_background_tasks.py`, run by CI, fails if an identifier of the list is
  not registered there or if `familySyncTask` is not in the list. The keys of the family are
  kept with `first_unlock_this_device`, so the task reads them while the phone is locked, after
  its first unlock since a restart.

## What each system grants (sources read on 2026-12-01)

Nothing below is a promise of the app: the system decides.

**Android.** WorkManager runs periodic work no more often than every 15 minutes
(`PeriodicWorkRequest`'s minimum interval), and runs it as a job of JobScheduler, under the
limits of the app's standby bucket
([Power management resource limits](https://developer.android.com/topic/performance/power/power-details)):

| Bucket | Regular jobs |
| --- | --- |
| Active | up to 20 minutes in a rolling 60 minutes |
| Working set | up to 10 minutes in a rolling 4 hours |
| Frequent | up to 10 minutes in a rolling 12 hours |
| Rare | up to 10 minutes in a rolling 24 hours |
| Restricted | once a day, up to 10 minutes |

With the screen off and Doze active, jobs wait for a maintenance window; a charging phone has no
execution limit except in the restricted bucket. The bucket follows how often the person opens
the app. Some makers add their own battery savers that stop background work further. In
practice: from about every 15 minutes for an app used every day, down to once a day.

**iOS.** The app refresh task (`BGAppRefreshTask`) runs when the system decides, from how and
when the person uses the app, the battery, Low Power Mode and the "Background App Refresh"
setting; the period asked is only the earliest date of the next run. Apple's sessions on
background execution give about 30 seconds of run time to an app refresh task, which the
25-second budget stays under; the documentation of `workmanager` says the same ("iOS: 30-second
limit, execution depends on user patterns and device state"). iOS guarantees no run at all: for
an app opened rarely it can be once a day or less, and with "Background App Refresh" off, never.

## Consequences

- A change made on another phone can reach this one without opening it, at the system's pace;
  the push of lot 6e4b is what will make it prompt.
- **Not verified on a device** in this lot: the background engine start, the plugins in it and
  the real delays are left to the "Device" criterion of the plan (lot 6). The tests run
  `syncInBackground` on the same database as the app, in the same isolate, with the in-memory
  relay.
- A failing task never stops the foreground sync, which stays as in lot 6e3.
- `workmanager_apple` (every release since 0.9.6) uses `BGContinuedProcessingTask`, of the iOS 26
  SDK: Xcode 16 does not compile it. The required check "iOS build (unsigned)" moves from
  `macos-15` (Xcode 16.4) to `macos-26` with Xcode 26.6, the Xcode the TestFlight builds already
  use (`ios-testflight.yml`). The diagnostic Flutter 3.50 build moves with it (`macos-26`,
  Xcode 26.6): on `macos-15` it would fail on `workmanager` before it reached the `sodium` hook it
  watches. It is not a required check and its outcome is reported, not enforced. Since
  2026-12-25 the three macOS jobs run on the `xcode-27` image with Xcode 27.2, for the iOS 27 SDK
  App Store Connect requires from April 2027 ([ADR 0009](0009-early-testflight-builds.md)).
