// SPDX-License-Identifier: AGPL-3.0-only

import '../../data/repository.dart';
import '../crypto/wire.dart';
import '../engine.dart';
import '../files.dart' show Thumbnailer;
import '../transport.dart' show RoundAborted, RoundGuard;
import 'entitlement.dart';
import 'family_space.dart';
import 'relay_transport.dart' show RelayPaymentRequired, RelayRateLimited;
import 'sealed_transport.dart';
import 'space_relay.dart' show RelayRefused;

/// What one call of [FamilySync.syncNow] did.
class FamilySyncResult {
  const FamilySyncResult({
    this.report,
    this.snapshotSent = false,
    this.orphansDeleted = 0,
    this.pausedFor,
    this.snapshotRefused,
    this.aborted = false,
    this.entitlement,
    this.paymentRequired = false,
  });

  /// What the head of the space said of the subscription at the end of the
  /// round (docs/protocol.md section 3.5); `null` when the head could not be
  /// read (the round itself went through).
  final Entitlement? entitlement;

  /// The relay refused with `402` what this phone sent in this round: the
  /// space is read only for it. The changes stay in the queue; the round was
  /// not an error.
  final bool paymentRequired;

  /// The round of the engine; `null` when none ran (a pause asked by the
  /// relay), or when it stopped part way ([aborted]).
  final SyncReport? report;

  /// Whether this phone sent a new snapshot of the space.
  final bool snapshotSent;

  /// Blobs of no row this phone deleted from the relay.
  final int orphansDeleted;

  /// The relay asked to wait (`429`): no request goes to it before this
  /// is over, and the round did not run, or stopped where it was.
  final Duration? pausedFor;

  /// The code of the refusal (`too_large` for a `413`, `unavailable`...) the
  /// relay gave to the snapshot of this round; `null` when it was not
  /// refused, or not sent. The round is not an error: the rows and the files
  /// went, and the snapshot is tried again later (see
  /// [FamilySync.snapshotRetryAfter]).
  final String? snapshotRefused;

  /// The round stopped before one of its writes, or did not start: the phone
  /// is no longer in the entry of the family this sync was made for (it
  /// left, is leaving, or entered a family again since). Nothing of the
  /// round was written after that check.
  final bool aborted;
}

/// The sync of the relay way for one family space (docs/plan.md, lot 6):
/// one call runs a round of [SyncEngine] over [SealedRelayTransport] (the
/// files of this phone up, its operations as sealed batches, the batches
/// after its cursor pulled and applied, the files of the others down; after
/// a `410`, the latest snapshot and the batches after its `covers`), then
/// sends a snapshot when the space needs one, and once a day deletes the
/// blobs no row refers to any more.
///
/// A round can stop anywhere (a cut connection, the app closed): the cursor
/// moves only after a page is applied, operations leave `op_log` only once
/// the relay took their batch, and a batch whose answer never came goes
/// again with the same bytes, which the relay recognises. Applying a page
/// twice changes nothing (the field rules of docs/adr/0003 keep the write
/// with the greater clock).
///
/// A round belongs to one entry in the family (docs/adr/0018-background-sync.md,
/// "One check before each write"): it takes the entry token of the database
/// at its start ([Repository.familyEntry]), and [_stillMine] checks it before
/// each of its writes, in the database, the secure store and on the relay.
/// Once the phone left that family, is leaving it, or entered a family again
/// (another, or the same one), the round stops with [FamilySyncResult.aborted]
/// and writes nothing more. A sync is made for one entry: a round asked after
/// another entry does not start.
///
/// Called by the app in the foreground (lot 6e3, `AppState.syncWithFamily`):
/// at the opening, on resume, after a change made on the phone and from
/// "Sync now"; and by the background task the system starts now and then
/// (lot 6e4, `AppState.syncInBackground`), in another isolate, never at the
/// same time (`Repository.takeSyncLease`). One call at a time: a call made
/// while one runs gets its result.
class FamilySync {
  FamilySync(
    this.repository,
    this.transport, {
    this.snapshotEvery = defaultSnapshotEvery,
    Thumbnailer? thumbnailer,
    DateTime Function()? now,
  }) : _engine = SyncEngine(repository, transport, thumbnailer: thumbnailer),
       _now = now ?? DateTime.now;

  final Repository repository;
  final SealedRelayTransport transport;
  final SyncEngine _engine;
  final DateTime Function() _now;

  /// The batches after the latest snapshot beyond which a phone up to date
  /// sends a new one (docs/protocol.md section 2.4, "When a snapshot is
  /// made"): one page of the relay client (`RelayTransport.batchPage`).
  final int snapshotEvery;

  static const defaultSnapshotEvery = 500;

  /// A blob no row refers to is deleted once it is this old: an upload
  /// whose batch never came (docs/protocol.md section 2.9, "Orphans").
  static const orphanAge = Duration(days: 7);

  /// The sweep of the orphans runs at most this often.
  static const sweepEvery = Duration(days: 1);

  FamilyDevice get phone => transport.phone;

  /// After a snapshot the relay refused (the quota, most often: `413`), the
  /// next try waits this long, or until [snapshotEvery] more batches came
  /// than at the refusal, whichever is first. A snapshot is built and
  /// sealed from the whole state, and the upload is the largest request of
  /// the sync: asking again at every round (a pull to refresh, a push that
  /// wakes the app) would send it again for the same answer. Six hours
  /// leaves the daily sweep of the orphans (which frees room) and the person's
  /// own deletions time to act, and a snapshot only shortens the start of a
  /// new phone: it is not urgent, the batches are all still there.
  static const snapshotRetryAfter = Duration(hours: 6);

  Future<FamilySyncResult>? _running;
  DateTime? _sweptAt;

  /// The entry token of the first round of this sync: its device and keys
  /// are those of that entry, so a round under another token never starts.
  String? _entry;

  /// When the relay refused a snapshot: the time and the cursor of that
  /// refusal. Kept in memory: an app that restarts tries again once.
  ({DateTime at, int cursor})? _snapshotRefusedAt;

  /// Runs one round now (the app in the foreground, the person pulling to
  /// refresh). Throws what stops the round other than a pause of the relay
  /// or the end of its entry in the family ([SnapshotUnavailable], a refusal
  /// for good, the relay out of reach).
  Future<FamilySyncResult> syncNow() =>
      _running ??= _run().whenComplete(() => _running = null);

  /// The one check of a round, before each of its writes: the entry token
  /// is still [entry] and no leave is marked ([Repository.holdsFamilyEntry],
  /// one statement). Throws [RoundAborted] otherwise.
  Future<void> _stillMine(String entry) async {
    if (!await repository.holdsFamilyEntry(entry)) throw const RoundAborted();
  }

  Future<FamilySyncResult> _run() async {
    final entry = await repository.familyEntry(b64(phone.space));
    if (entry == null || (_entry != null && entry != _entry)) {
      return const FamilySyncResult(aborted: true);
    }
    _entry = entry;
    // Read from the database: the app and the background task, two
    // isolates, keep to the same pause.
    final paused = await repository.syncPausedUntil();
    if (paused != null) {
      final left = paused.difference(_now());
      if (left > Duration.zero) return FamilySyncResult(pausedFor: left);
    }
    Future<void> guard() => _stillMine(entry);
    transport.guard = guard;
    try {
      if (paused != null) {
        await guard();
        await repository.setSyncPausedUntil(null);
      }
      final report = await _engine.sync(guard: guard, entry: entry);
      // The subscription of the space, read on the head at each round
      // (lot 7). A space the relay holds read only takes no write more: no
      // sweep of the orphans, no snapshot.
      final entitlement = await _readEntitlement();
      final paymentRequired =
          transport.paymentRequired || (entitlement?.readOnly ?? false);
      // The orphans first: what they free may be what the snapshot needs.
      var orphans = 0;
      final swept = _sweptAt;
      if (!paymentRequired &&
          (swept == null || _now().difference(swept) >= sweepEvery)) {
        try {
          orphans = await sweepOrphans(guard: guard);
          _sweptAt = _now();
        } on RelayPaymentRequired {
          // Paid for no more since the head was read: nothing more to do.
        }
      }
      var snapshotSent = false;
      String? refused;
      try {
        if (!paymentRequired) {
          snapshotSent = await sendSnapshotIfDue(guard: guard);
        }
      } on RelayRateLimited {
        rethrow;
      } on RelayRefused catch (e) {
        // The relay will not take the snapshot (the quota, a busy relay):
        // the rows and files of this round went all the same.
        refused = e.code;
        _snapshotRefusedAt = (
          at: _now(),
          cursor: await repository.syncCursor() ?? 0,
        );
      }
      return FamilySyncResult(
        report: report,
        snapshotSent: snapshotSent,
        orphansDeleted: orphans,
        snapshotRefused: refused,
        entitlement: entitlement,
        paymentRequired: paymentRequired,
      );
    } on RoundAborted {
      return const FamilySyncResult(aborted: true);
    } on RelayRateLimited catch (e) {
      final wait = Duration(seconds: e.retryAfter);
      // One statement, on the entry token, as the cursor.
      if (!await repository.pauseSyncUntil(_now().add(wait), entry: entry)) {
        return const FamilySyncResult(aborted: true);
      }
      return FamilySyncResult(pausedFor: wait);
    } finally {
      transport.guard = null;
    }
  }

  /// `entitlement` of the head of the space, or `null` when the relay does
  /// not answer it (the round is not an error for that). A busy relay
  /// (`429`) still pauses the sync as everywhere else.
  Future<Entitlement?> _readEntitlement() async {
    try {
      return (await phone.relay.head(phone.space)).entitlement;
    } on RelayRateLimited {
      rethrow;
    } on RelayRefused {
      return null;
    }
  }

  /// Sends a snapshot of this phone's state when at least [snapshotEvery]
  /// batches came after the latest one, and this phone can make a true
  /// one: nothing of it waits to be sent (a change not in a batch yet
  /// would be in the snapshot and in no batch), and it holds the key of the
  /// current epoch. The snapshot covers the cursor of this phone, the last
  /// batch it applied. [guard] runs just before the upload: a snapshot made
  /// from a database that is no longer of this family never leaves.
  Future<bool> sendSnapshotIfDue({RoundGuard? guard}) async {
    if (!phone.holdsCurrentKey) return false;
    if ((await repository.outgoing()).isNotEmpty) return false;
    final cursor = await repository.syncCursor() ?? 0;
    final head = await phone.relay.head(phone.space);
    if (cursor - head.snapshotCovers < snapshotEvery) return false;
    final refused = _snapshotRefusedAt;
    if (refused != null &&
        _now().difference(refused.at) < snapshotRetryAfter &&
        cursor - refused.cursor < snapshotEvery) {
      return false;
    }
    final bytes = await transport.encodeSnapshot(
      await repository.snapshot(forFamily: true),
      covers: cursor,
    );
    await guard?.call();
    await phone.relay.putSnapshot(phone.space, bytes);
    _snapshotRefusedAt = null;
    return true;
  }

  /// Deletes the blobs of the relay that no row of this phone refers to
  /// (live, or deleted less than 30 days ago) and that are older than
  /// [orphanAge]; a blob a row refers to is never deleted. Only when this
  /// phone's state covers the latest snapshot: a phone behind could miss a
  /// row that refers to a blob (docs/protocol.md section 2.9, "Orphans").
  /// [guard] runs before each deletion.
  Future<int> sweepOrphans({RoundGuard? guard}) async {
    final head = await phone.relay.head(phone.space);
    final cursor = await repository.syncCursor() ?? 0;
    if (cursor < head.snapshotCovers) return 0;
    final referenced = {
      for (final file in await repository.referencedFiles())
        if (SealedRelayTransport.blobIdOf(file) case final id?) b64(id),
    };
    var deleted = 0;
    final blobs = await phone.relay.blobs(phone.space);
    // `created` is the relay's clock: the age is measured on it. Without it
    // (no `Date` header) the phone's clock is trusted only if it is not
    // ahead of the newest `created` seen: a phone with its clock ahead
    // would take young blobs for old ones, and a blob whose batch is still
    // on its way would go. A phone that cannot tell deletes nothing.
    final DateTime now;
    final relayTime = head.time;
    if (relayTime != null) {
      now = relayTime;
    } else {
      now = _now();
      if (blobs.isNotEmpty &&
          now.isAfter(blobs.map((b) => b.created).reduce(_later))) {
        return 0;
      }
    }
    for (final blob in blobs) {
      if (referenced.contains(b64(blob.id))) continue;
      if (now.difference(blob.created) < orphanAge) continue;
      await guard?.call();
      await phone.relay.deleteBlob(phone.space, blob.id);
      deleted++;
    }
    return deleted;
  }

  static DateTime _later(DateTime a, DateTime b) => a.isAfter(b) ? a : b;

  /// Purges the home [home] for the whole family (an admin only), then
  /// deletes at once every blob of its rows: the purging phone does it
  /// (docs/protocol.md section 2.9, "Deletion"), so the `usage` of the
  /// space goes down by their size. The home leaves this phone at the next
  /// round, as on the others. Returns how many blobs went.
  Future<int> purgeHome(String home) async {
    final files = await repository.referencedFiles(home: home);
    await phone.purge(home);
    var deleted = 0;
    for (final file in files) {
      final id = SealedRelayTransport.blobIdOf(file);
      if (id == null) continue;
      await phone.relay.deleteBlob(phone.space, id);
      deleted++;
    }
    return deleted;
  }
}
