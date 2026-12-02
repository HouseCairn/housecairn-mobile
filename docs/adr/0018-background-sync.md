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
  outlive the forgetting, and the join of another family after it. What it can no longer do:
  write the cursor or a pause of the family it belongs to once that family is not the one stored
  on the phone. `advanceSyncCursor` and `pauseSyncUntil` take the space (`family_space`, `b64`)
  of the round and are one statement that writes nothing when `family_leaving` is set or when
  the space stored is not that one (none after the leave, another after a join). A write either
  lands before the mark and is forgotten by the leave, or finds the mark, no space or the space
  of another family and is refused; a round that is refused when it moves the cursor stops. The
  join, start or recovery of a family also clears the cursor and the pause in the transaction
  that writes its space (`Repository.setFamily`), so that nothing left there is read as the
  position of the new family. Nothing of a round of the family left reaches the family joined:
  no cursor, no pause, no operation. What it can still do, at most until the end of the page or
  request it is in: apply a page it already pulled on this phone (rows of the family left, on
  homes already left), and send to the old relay, to the old family, a batch it already sealed
  for it (a request in flight cannot be recalled). It stops at its next write of the cursor.
- **One pause for both.** The pause a relay asks for (`429`, `Retry-After`) is kept in
  `local_settings` (`family_sync_paused_until`), not in memory: a pause received by the app also
  stops the task, and the other way round. Leaving the family clears it.
- iOS: `fetch` in `UIBackgroundModes`, the identifier in `BGTaskSchedulerPermittedIdentifiers`,
  and in `AppDelegate` `WorkmanagerPlugin.registerLaunchHandlers()` (the handler must be
  registered before the launch ends, which the UIScene lifecycle of the app requires) and the
  plugin registrant of the background engine. The keys of the family are kept with
  `first_unlock_this_device`, so the task reads them while the phone is locked, after its first
  unlock since a restart.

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
  watches. It is not a required check and its outcome is reported, not enforced.
