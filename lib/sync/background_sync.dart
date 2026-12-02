// SPDX-License-Identifier: AGPL-3.0-only

/// The sync with the family while the app is not on screen (lot 6e4,
/// docs/adr/0018-background-sync.md): the system wakes the app now and then,
/// and one round of `FamilySync.syncNow` runs, bounded in time, never at the
/// same time as a round of the app in the foreground.
library;

/// The identifier of the task, on both systems: the unique name of the
/// periodic work on Android, the identifier of the `BGAppRefreshTask` on iOS
/// (`BGTaskSchedulerPermittedIdentifiers` of `ios/Runner/Info.plist`).
const familySyncTask = 'app.housecairn.mobile.familySync';

/// How long a round in the background may run. iOS gives an app refresh
/// about 30 seconds and ends the app past it; the round stops before, and
/// what it did is kept (a round can stop anywhere, `FamilySync`).
const backgroundSyncBudget = Duration(seconds: 25);

/// How long a round of the app in the foreground waits for one in the
/// background to end before it runs: the budget, and a margin.
const foregroundLeaseWait = Duration(seconds: 35);

/// How long leaving a family waits for a round of the background task to
/// end, before it forgets the keys that round works with: the lease of a
/// round lasts its budget and ten seconds, so a lease still held past this
/// is not one of a live round.
const leaveLeaseWait = Duration(seconds: 40);

/// The holders of the lease of the family sync
/// (`Repository.takeSyncLease`).
const foregroundHolder = 'app';
const backgroundHolder = 'background';
const leaveHolder = 'leave';

/// Asks the system to wake the app for the family sync, or no longer.
abstract interface class BackgroundScheduler {
  /// [inFamily]: this phone is in a family (the second way), and the task is
  /// scheduled; otherwise it is cancelled.
  Future<void> setInFamily(bool inFamily);
}
