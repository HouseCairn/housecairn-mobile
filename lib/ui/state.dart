// SPDX-License-Identifier: AGPL-3.0-only

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app_lock.dart';
import '../core/document_source.dart';
import '../core/notifier.dart';
import '../core/open_facts.dart';
import '../core/open_facts_http_io.dart';
import '../core/code_camera.dart';
import '../core/photo_source.dart';
import '../core/store.dart';
import '../data/database.dart';
import '../data/repository.dart';
import '../domain/barcode_lookup.dart';
import '../domain/day.dart';
import '../domain/gtin.dart';
import '../domain/guide.dart';
import '../domain/photos.dart';
import '../domain/reminders.dart';
import '../domain/templates.dart';
import '../l10n/app_localizations.dart';
import '../core/crypto.dart';
import '../core/sodium_crypto.dart';
import '../sync/crypto/keys.dart';
import '../sync/crypto/wire.dart';
import '../sync/background_sync.dart';
import '../sync/engine.dart';
import '../sync/family/family_link.dart';
import '../sync/family/family_space.dart';
import '../subscription/billing.dart';
import '../subscription/subscription.dart';
import '../sync/family/entitlement.dart';
import '../sync/family/family_sync.dart';
import '../sync/family/relay_transport.dart'
    show RelayInfo, RelayPaymentRequired, RelayQuotaExceeded;
import '../sync/family/space_relay.dart' show RelayRefused;
import '../sync/files.dart';
import '../sync/push/push_store.dart';
import '../sync/push/push_wake.dart';
import 'family_screens.dart' show FamilyContext;
import '../sync/mode.dart';
import '../sync/server_address.dart';
import '../sync/server_connection.dart';
import '../sync/server_http.dart';
import '../sync/server_http_io.dart';
import '../sync/server_sign_in.dart';
import '../sync/server_transport.dart';
import '../sync/transport.dart';
import '../version.dart' show hostedRelayAddress;

/// Re-encodes a photo off the main isolate (a photo of 12 megapixels takes a
/// second or two); tests give [processPhoto] itself.
typedef PhotoProcessor = Future<ProcessedPhoto> Function(Uint8List bytes);

Future<ProcessedPhoto> processInIsolate(Uint8List bytes) =>
    compute(processPhoto, bytes);

/// The thumbnail of a photo fetched from the server, made in an isolate.
Future<Uint8List?> thumbnailInIsolate(Uint8List bytes) =>
    compute(makeThumbnail, bytes);

/// Opens an address in the app of the phone that handles it (a web page in
/// the browser, `tel:` in the dialler, `mailto:` in the mail app); `false`
/// when none does. Nothing is fetched by Housecairn itself.
typedef UrlOpener = Future<bool> Function(Uri address);

Future<bool> openInSystem(Uri address) async {
  try {
    return await launchUrl(address, mode: LaunchMode.externalApplication);
  } on PlatformException {
    return false;
  }
}

/// Gives a file of the phone to another app that opens it (a PDF viewer, the
/// Files app, Photos), through the share sheet of the system: the only way
/// both systems open a file of an app's own directory. [origin] is where the
/// sheet points from on a tablet. `false` when nothing took it.
typedef FileOpener = Future<bool> Function(
  String path, {
  required String name,
  required String type,
  Rect? origin,
});

Future<bool> shareWithSystem(
  String path, {
  required String name,
  required String type,
  Rect? origin,
}) async {
  try {
    final result = await SharePlus.instance.share(
      ShareParams(
        files: [XFile(path, name: name, mimeType: type)],
        fileNameOverrides: [name],
        sharePositionOrigin: origin,
      ),
    );
    return result.status != ShareResultStatus.unavailable;
  } on PlatformException {
    return false;
  }
}

/// Shares a text (the list to buy) through the share sheet of the system.
/// `false` when nothing took it.
typedef TextSharer = Future<bool> Function(String text, {Rect? origin});

Future<bool> shareTextWithSystem(String text, {Rect? origin}) async {
  try {
    final result = await SharePlus.instance.share(
      ShareParams(text: text, sharePositionOrigin: origin),
    );
    return result.status != ShareResultStatus.unavailable;
  } on PlatformException {
    return false;
  }
}

/// The version of the installed app, as the platform knows it (the `version`
/// of pubspec.yaml), written in the manifest of an export.
Future<String> installedAppVersion() async =>
    (await PackageInfo.fromPlatform()).version;

/// Reads the library of task templates shipped with the app.
Future<TemplateLibrary> loadBundledTemplates() async =>
    parseTemplates(await rootBundle.loadString('assets/task_templates.yaml'));

/// The interactive guide and the glossary its sentences cite (web ADR 0084):
/// byte-for-byte copies of the web files, read from `design/`.
class GuideContent {
  const GuideContent(this.guide, this.glossary);

  final Guide guide;
  final GuideGlossary glossary;
}

/// Reads the guide and the glossary shipped with the app.
Future<GuideContent> loadBundledGuide() async => GuideContent(
  parseGuide(await rootBundle.loadString('design/guide.json')),
  parseGlossary(await rootBundle.loadString('design/glossary.json')),
);

/// The homes of the phone as the screens see them: every home, the active
/// ones, the current one, and whether Today shows all of them
/// (docs/spec.md, "Homes"). Screens read it through [AppScope] and write
/// through [repository], then call [refresh].
///
/// It also holds what the screens of lot 2b use from the phone: where a photo
/// comes from, the local notifications, the task templates.
class AppState extends ChangeNotifier {
  AppState(
    this.repository, {
    this.photoSource,
    this.codeCamera,
    this.documentSource,
    this.notifier,
    this.photoProcessor = processInIsolate,
    this.thumbnailer = thumbnailInIsolate,
    this.loadTemplates = loadBundledTemplates,
    this.loadGuide = loadBundledGuide,
    this.openUrl = openInSystem,
    this.openFile = shareWithSystem,
    this.shareText = shareTextWithSystem,
    this.pickBackup = pickBackupFile,
    this.appVersion = installedAppVersion,
    this.store,
    this.serverHttp = IoServerHttp.new,
    this.openFactsHttp = IoOpenFactsHttp.new,
    this.lookupPoll = const Duration(seconds: 2),
    this.signInCallbacks,
    this.syncDelay = const Duration(seconds: 2),
    Crypto Function()? crypto,
    this._relayClients,
    InstallMark? installMark,
    this.background,
    this.pushSource,
    this.billing,
    this.subscriptionSettle = const Duration(seconds: 3),
    this.appLock,
    this.familyRelay = hostedRelayAddress,
  }) : _cryptoOf = crypto ?? SodiumCrypto.new,
       installMark = installMark ?? MemoryInstallMark();

  final Repository repository;

  /// The optional lock of the app (lot 8, docs/adr/0020-app-lock.md); `null`
  /// where the app has none (the background engine, tests that do not lock).
  final AppLock? appLock;

  // ---------- the subscription of Family sync (lot 7) ----------

  /// The store of the phone: the App Store, Google Play; `null` on the
  /// `foss` build and in tests that buy nothing (docs/adr/0006).
  final StoreBilling? billing;

  /// How long a restoring waits for the store before it says there was
  /// nothing to restore.
  final Duration subscriptionSettle;

  /// What the relay says of the family space, the purchase and the restoring
  /// (`lib/subscription/subscription.dart`). Read at the opening
  /// ([open]); updated after each round of the family sync.
  late final SubscriptionController subscription = SubscriptionController(
    repository: repository,
    billing: billing,
    notifier: notifier,
    words: () => l10n,
    settle: subscriptionSettle,
    now: () => repository.clock.now(),
    syncNow: () async {
      await syncWithFamily();
    },
    target: _subscriptionTarget,
  );

  Future<SubscriptionTarget?> _subscriptionTarget() async {
    final link = await familyLink();
    if (link == null) return null;
    final relay = link.relay;
    if (relay is! EntitlementRelay) return null;
    return (space: link.space, relay: relay as EntitlementRelay);
  }

  // ---------- the second way: a family on a relay (lot 6e3) ----------

  final Crypto Function() _cryptoOf;
  Crypto? _crypto;

  /// The keys of this phone (libsodium), made at the first use.
  Crypto get crypto => _crypto ??= _cryptoOf();

  RelayClients? _relayClients;

  /// The clients of the relay: one per relay and identity.
  RelayClients get relayClients =>
      _relayClients ??= HttpRelayClients(crypto, serverHttp);

  /// The mark of this install in the app's files, which tells the keys of
  /// this install from those an earlier one left in the Keychain.
  final InstallMark installMark;

  SyncKeyStore get _keyStore => SyncKeyStore(crypto, _store, installMark);

  /// What the screens show of the sync with the family.
  final familySync = FamilySyncStatus();

  /// Asks the system to wake the app for the family sync (lot 6e4): told
  /// at the opening, when the phone enters a family and when it leaves.
  /// `null` in tests, and in the background task itself.
  final BackgroundScheduler? background;

  Future<void> _tellBackground(bool inFamily) async {
    try {
      await background?.setInFamily(inFamily);
    } on Object {
      // A system that refuses the task leaves the sync in the foreground.
    }
  }

  /// One round of the family sync in the background (lot 6e4,
  /// docs/adr/0018-background-sync.md), from the task the system starts:
  /// only in a family, only when no round of the app runs (the lease of
  /// the sync), stopped after [budget]. `false` asks the system to try
  /// again later (the relay out of reach, a failure).
  Future<bool> syncInBackground({
    Duration budget = backgroundSyncBudget,
  }) async {
    if (await _notInFamily()) return true;
    // The lease outlives the budget: a round cut by the timeout may still
    // be writing, and the app waits for it.
    if (!await repository.takeSyncLease(
      backgroundHolder,
      budget + const Duration(seconds: 10),
    )) {
      return true;
    }
    try {
      // Read again with the lease: a leave that started since the first
      // read, and ended, leaves no family for this round.
      final link = await _notInFamily() ? null : await familyLink();
      if (link == null) {
        await repository.releaseSyncLease(backgroundHolder);
        return true;
      }
      final result = await (await link.sync()).syncNow().timeout(budget);
      // What the relay says of the subscription is kept for the banner of
      // the next opening (the notices are scheduled by the app on screen).
      if (result.entitlement case final seen?) {
        await repository.setEntitlementSeen(seen);
      }
      await repository.releaseSyncLease(backgroundHolder);
      return true;
    } on TimeoutException {
      // What the round did is kept; the next one goes on from there.
      return true;
    } on Object {
      await repository.releaseSyncLease(backgroundHolder);
      return false;
    }
  }

  // ---------- the wake-up push (lot 6e4b, docs/adr/0019) ----------

  /// The system's side of the push (UnifiedPush, APNs); `null` in tests
  /// that do not need it, and in a build without any.
  final PushSource? pushSource;

  /// What the settings show: the channel that wakes this phone, and the
  /// UnifiedPush distributors it could use.
  final pushStatus = PushStatus();

  /// Whether the app is on screen: a wake-up then runs the round of the
  /// app ([syncWithFamily]), otherwise the round of the background task
  /// ([syncInBackground]). Set by the app's lifecycle (`app.dart`).
  bool onScreen = false;

  Future<void>? _pushing;

  /// Chooses the channel of the wake-up push and keeps this device's target
  /// on the relay of its family (the maintainer's decision: UnifiedPush
  /// first, FCM otherwise, APNs on iOS). At each opening, after an entry in
  /// a family, and when the person picks a distributor. Never throws: a
  /// phone that cannot register keeps the background sync.
  Future<void> refreshPush({String? distributor}) async {
    final running = _pushing;
    if (running != null) await running;
    final step = _refreshPush(distributor);
    _pushing = step;
    try {
      await step;
    } finally {
      if (identical(_pushing, step)) _pushing = null;
    }
  }

  Future<void> _refreshPush(String? distributor) async {
    final source = pushSource;
    if (source == null) return;
    try {
      final offer = await source.offer();
      pushStatus
        ..distributors = offer.distributors
        ..distributor = distributor ?? offer.distributor;
      final link = await familyLink();
      if (link == null) {
        pushStatus.channel = PushChannel.none;
        return;
      }
      final relay = link.relay;
      final entry = await repository.familyEntry(b64(link.space));
      if (entry == null || relay is! PushRelay) return;
      final info = await relayClients.info(link.address);
      pushStatus.channel =
          await PushRegistrar(source, RepositoryPushStore(repository)).refresh(
            space: link.space,
            relay: relay as PushRelay,
            relayPush: info.push,
            entry: entry,
            distributor: distributor,
          );
      final record = await RepositoryPushStore(repository).pushRecord();
      pushStatus.distributor = record?.distributor ?? pushStatus.distributor;
    } on Object catch (e) {
      // Nothing of a token or an endpoint in a log: the type only.
      debugPrint('push registration: ${e.runtimeType}');
    } finally {
      notifyListeners();
    }
  }

  /// A target the system gave on its own (a distributor that changed its
  /// endpoint, a new APNs token), sent to the relay when it differs.
  Future<void> pushRenewed(PushTarget target) async {
    try {
      final link = await familyLink();
      if (link == null) return;
      final relay = link.relay;
      final entry = await repository.familyEntry(b64(link.space));
      if (entry == null || relay is! PushRelay) return;
      await PushRegistrar(
        pushSource ?? const NoPushSource(),
        RepositoryPushStore(repository),
      ).renewed(
        space: link.space,
        relay: relay as PushRelay,
        target: target,
        entry: entry,
      );
    } on Object catch (e) {
      debugPrint('push renewal: ${e.runtimeType}');
    }
  }

  /// A wake-up arrived (the app on screen, in the background, or started
  /// by it): one round of the family sync, with the lease and the guard of
  /// the background task. Nothing of the message is read.
  Future<bool> onPushWake() async {
    if (onScreen) {
      await syncWithFamily();
      return true;
    }
    return syncInBackground();
  }

  Future<bool> _notInFamily() async =>
      await repository.isLeavingFamily() ||
      await repository.syncMode() != SyncMode.relay;

  /// Takes the lease of the sync for the app, waiting at most
  /// [foregroundLeaseWait] for a round of the background task to end.
  Future<void> _takeForegroundLease() async {
    final end = DateTime.now().add(foregroundLeaseWait);
    while (!await repository.takeSyncLease(
      foregroundHolder,
      const Duration(minutes: 2),
    )) {
      if (DateTime.now().isAfter(end)) return;
      await Future<void>.delayed(const Duration(seconds: 1));
    }
  }

  FamilyLink? _family;

  /// The address of the relay of Family sync: the hosted relay the build
  /// names ([hostedRelayAddress]), fixed in the build and never shown nor
  /// changed on a screen (docs/adr/0006-subscription.md). Tests and
  /// development builds give another one here or through the build setting;
  /// empty in a build that names none, where Family sync says it is not
  /// available.
  final String familyRelay;

  /// [familyRelay] as an address; `null` when the build names none.
  ServerAddress? get familyRelayAddress =>
      familyRelay.isEmpty ? null : ServerAddress.parse(familyRelay).$1;

  /// Checks that the relay of Family sync answers as a relay this app
  /// speaks to (`GET /v1/info`), and gives what it says of itself (whether
  /// it asks for a subscription); throws otherwise, [NoFamilyRelay] in a
  /// build that names no relay.
  Future<RelayInfo> checkFamilyRelay() async {
    final address = familyRelayAddress;
    if (address == null) throw const NoFamilyRelay();
    final info = await relayClients.info(address);
    if (!info.speaksV1) throw const RelayNotSpoken();
    return info;
  }

  /// What the screens of the family need for the relay at [address]: this
  /// phone's device id and keys (made at the first call of this install,
  /// kept in the secure store), and its client of that relay.
  Future<FamilyContext> familyContext(ServerAddress address) async {
    final keys = await _keyStore.deviceKeys();
    final id = unb64(repository.deviceB64, length: 16);
    return FamilyContext(
      crypto: crypto,
      relay: relayClients.of(address, id, keys),
      relayAddress: address.display,
      repo: repository,
      deviceId: id,
      keys: keys,
      now: repository.clock.now,
      relayOf: (id, keys) => relayClients.of(address, id, keys),
    );
  }

  /// After a start, a join or a recovery: this phone is in the space of
  /// [device], on [address]. The way, the relay and the space are stored,
  /// and a first sync starts.
  Future<void> enterFamily(ServerAddress address, FamilyDevice device) async {
    final context = await familyContext(address);
    await repository.setFamily(
      relayAddress: address.display,
      space: b64(device.space),
    );
    // A member chosen in another family is asked again ("Who are you?").
    await repository.bindOwnMember(b64(device.space));
    await repository.setSyncMode(SyncMode.relay);
    _family = _linkOf(context, address, device.space)..attach(device);
    familySync.reset();
    await refresh();
    unawaited(_tellBackground(true));
    unawaited(refreshPush());
    unawaited(subscription.load());
    unawaited(syncWithFamily());
  }

  FamilyLink _linkOf(
    FamilyContext context,
    ServerAddress address,
    Uint8List space,
  ) => FamilyLink(
    crypto: crypto,
    clients: relayClients,
    repository: repository,
    keyStore: _keyStore,
    address: address,
    space: space,
    deviceId: context.deviceId,
    keys: context.keys,
    now: repository.clock.now,
    thumbnailer: thumbnailer,
  );

  /// The family of this phone as stored; `null` outside the second way.
  /// Calls made while it is read share that one read: two links would be
  /// two syncs.
  Future<FamilyLink?> familyLink() async {
    if (_leaving) return null;
    if (_family case final link?) return link;
    return _linking ??= _readLink().whenComplete(() => _linking = null);
  }

  Future<FamilyLink?>? _linking;

  Future<FamilyLink?> _readLink() async {
    if (_leaving ||
        await repository.storedSyncMode() != SyncMode.relay ||
        await repository.isLeavingFamily()) {
      return null;
    }
    final address = ServerAddress.stored(await repository.relayAddress());
    final space = await repository.familySpace();
    if (address == null || space == null) return null;
    final context = await familyContext(address);
    return _family ??= _linkOf(context, address, unb64(space, length: 16));
  }

  /// Whether the opening has read what the screens start from (the way,
  /// the recovery code not confirmed): until then the app shows nothing.
  bool opened = false;

  final _ready = Completer<void>();

  /// Completes once [opened], before the syncs of the opening, which may
  /// wait for a relay that does not answer.
  Future<void> get ready => _ready.future;

  /// The recovery code of a space started on an earlier run of the app
  /// that was closed before the person wrote it down; the opening shows it
  /// again until [confirmRecoveryCode].
  String? recoveryCodeToShow;

  /// Keeps the recovery code just made in the secure store, until the
  /// person confirms they wrote it down.
  Future<void> keepRecoveryCode(String text) => _keyStore.putRecoveryCode(text);

  /// The person wrote the recovery code down: it is deleted, for good.
  Future<void> confirmRecoveryCode() async {
    try {
      await _keyStore.clearRecoveryCode();
    } finally {
      // A store that cannot delete it only shows the code once more at
      // the next opening.
      recoveryCodeToShow = null;
      notifyListeners();
    }
  }

  /// Whether this phone is in a family and has no member of it yet (the
  /// person closed the app before "Who are you?").
  Future<bool> needsOwnMember() async =>
      syncMode == SyncMode.relay && await repository.ownMember() == null;

  /// Leaves the family, on this phone only: the data stays here, the keys
  /// of the family (device, epochs, blobs, a recovery code not confirmed)
  /// are forgotten, the relay and the space are no longer kept, and the
  /// phone is back to "Alone on this phone". The family is not told: a
  /// phone that cannot reach the relay, or that the family removed, leaves
  /// all the same; an admin removes it from the phones of the family.
  Future<void> leaveFamily() async {
    _syncSoon?.cancel();
    // First the switch: no new round and no new read of the link take the
    // old one from here on. Then what is in flight ends, so that nothing of
    // it reaches the relay or the cursor after the keys are forgotten.
    _leaving = true;
    // The wake-up push of this device is removed from the relay while the
    // keys that sign the request are still here (lot 6e4b).
    final pushLink = _family;
    _family = null;
    _familyAgain = false;
    try {
      await _linking?.then<void>((_) {}, onError: (_) {});
      await _familySyncing;
      _family = null;
      // A round of the background task, in another isolate, may be in
      // flight with the old link: the lease of the sync is taken before
      // the mark and kept to the end, so that no such round starts or goes
      // on while the keys, the cursor and the log are forgotten.
      await _takeLeaveLease();
      try {
        await _forgetPush(pushLink);
        // Written before anything is forgotten: an app stopped in the
        // middle ends the leave at its next opening ([open]), so that the
        // phone is never alone under the device id the family left knows.
        await repository.markLeavingFamily();
        await _endLeaving();
      } finally {
        await repository.releaseSyncLease(leaveHolder);
      }
    } finally {
      _leaving = false;
    }
    await _tellBackground(false);
    await refresh();
  }

  /// Removes this device's target from the relay of [link] (best effort,
  /// at most a few seconds) and unregisters the app from its channel: no
  /// wake-up of the family left reaches the phone after the leave.
  Future<void> _forgetPush(FamilyLink? held) async {
    var link = held;
    if (link == null && pushSource != null) {
      // Not read since the opening: made for the request only, never kept.
      try {
        final address = ServerAddress.stored(await repository.relayAddress());
        final space = await repository.familySpace();
        if (address != null && space != null) {
          link = _linkOf(
            await familyContext(address),
            address,
            unb64(space, length: 16),
          );
        }
      } on Object {
        link = null;
      }
    }
    final relay = link?.relay;
    await PushRegistrar(
      pushSource ?? const NoPushSource(),
      RepositoryPushStore(repository),
    ).forget(
      space: link?.space,
      relay: relay is PushRelay ? relay as PushRelay : null,
    );
    pushStatus.channel = PushChannel.none;
  }

  /// Takes the lease of the sync for a leave, waiting at most
  /// [leaveLeaseWait] for a round of the background task to end. Past it,
  /// the leave goes on: that round is over or lost, and one that starts
  /// later reads the mark again after taking the lease ([syncInBackground]).
  Future<void> _takeLeaveLease() async {
    final end = DateTime.now().add(leaveLeaseWait);
    while (!await repository.takeSyncLease(
      leaveHolder,
      const Duration(minutes: 2),
    )) {
      if (DateTime.now().isAfter(end)) return;
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
  }

  /// The steps of [leaveFamily] after the mark, each one harmless to run
  /// again: the keys, then what the phone kept of the family and the way
  /// (one transaction), then a new device id, then the mark is cleared.
  Future<void> _endLeaving() async {
    await _keyStore.forget();
    await repository.forgetFamily();
    // The old id is in the log of the family left: a new one, so that
    // this phone can join or recover that family again.
    await repository.takeNewDevice(secrets: store);
    await repository.doneLeavingFamily();
    recoveryCodeToShow = null;
    familySync.reset();
    unawaited(subscription.forget());
  }

  /// Ends a leave of the family that an earlier run of the app started and
  /// did not end (stopped in the middle of [leaveFamily]).
  Future<void> _resumeLeaving() async {
    if (!await repository.isLeavingFamily()) return;
    _leaving = true;
    _family = null;
    try {
      await _takeLeaveLease();
      try {
        await _endLeaving();
      } finally {
        await repository.releaseSyncLease(leaveHolder);
      }
    } finally {
      _leaving = false;
    }
  }

  /// Set while [leaveFamily] runs: the family is not read nor synced.
  bool _leaving = false;

  /// The view of the family space of this phone, read from the relay at
  /// its first use in a start.
  Future<FamilyDevice?> familyDevice() async => (await familyLink())?.device();

  Future<FamilySyncResult?>? _familySyncing;
  bool _familyAgain = false;

  /// One round with the relay of the family: at the opening, when the app
  /// comes back to the front, [syncDelay] after the last change made on the
  /// phone, and from "Sync now". The background task runs its own rounds
  /// ([syncInBackground]), never at the same time. One round at a time; asked
  /// while one runs, another follows it. What stopped it is kept in
  /// [familySync] for the screens.
  Future<FamilySyncResult?> syncWithFamily() async {
    if (_leaving) return null;
    if (_familySyncing case final running?) {
      _familyAgain = true;
      return running;
    }
    final done = Completer<FamilySyncResult?>();
    _familySyncing = done.future;
    FamilySyncResult? result;
    try {
      do {
        _familyAgain = false;
        result = await _familyRound();
      } while (_familyAgain && !_leaving);
    } finally {
      _familySyncing = null;
      try {
        await refresh();
      } finally {
        // After the screens read the new state: a caller that waited for
        // the round sees its rows.
        done.complete(result);
      }
    }
    return result;
  }

  Future<FamilySyncResult?> _familyRound() async {
    final status = familySync;
    // Each round says its own state: nothing of the last one stays.
    status
      ..running = true
      ..unreachable = false
      ..quotaFull = false
      ..removed = false
      ..failed = false
      ..paymentRequired = false
      ..pausedFor = null;
    notifyListeners();
    try {
      final link = await familyLink();
      if (link == null) return null;
      // Never at the same time as the background task (lot 6e4).
      await _takeForegroundLease();
      final FamilySyncResult result;
      try {
        result = await (await link.sync()).syncNow();
      } finally {
        await repository.releaseSyncLease(foregroundHolder);
      }
      status
        ..unreachable = false
        ..failed = false
        ..removed = false
        ..pausedFor = result.pausedFor
        // A photo the relay refused for the quota stays on this phone,
        // marked not synced, until there is room.
        ..quotaFull =
            result.snapshotRefused == 'too_large' ||
            (await repository.fileQueue()).codes.contains('quota_exceeded');
      // A round stopped because the phone left its family synced nothing.
      if (result.pausedFor == null && !result.aborted) {
        status.lastSync = repository.clock.now();
        await subscription.noteRound(result);
      }
      status.paymentRequired = result.paymentRequired;
      return result;
    } on RelayQuotaExceeded {
      status.quotaFull = true;
      return null;
    } on RelayPaymentRequired {
      // The relay refused a write of the round itself (a key an admin phone
      // seals, a record): the space is not paid. Nothing is lost; the banner
      // and the subscription screen say it (lot 7).
      status.paymentRequired = true;
      return null;
    } on RelayRefused catch (e) {
      // A relay down for a moment (`503`) is out of reach as no network is.
      if (e.code == 'unavailable') {
        status.unreachable = true;
      } else {
        status.failed = true;
      }
      return null;
    } on ServerHttpException {
      status.unreachable = true;
      return null;
    } on FormatRejected catch (e) {
      // The log no longer holds this phone: it was removed from the family.
      if (e.reason == 'this phone is not in the log') {
        status.removed = true;
      } else {
        status.failed = true;
      }
      return null;
    } on Object {
      status.failed = true;
      return null;
    } finally {
      status.running = false;
    }
  }

  /// The camera and the gallery; `null` where there are none (tests).
  final PhotoSource? photoSource;

  /// The camera of the scanner of labels, made when the scanner opens;
  /// `null` where there is none (tests that do not scan).
  final CodeCamera Function()? codeCamera;

  /// The Files app (iOS) or the document picker (Android), for the file of a
  /// quote; `null` where there are none (tests).
  final DocumentSource? documentSource;

  /// The local notifications; `null` where there are none (tests).
  final Notifier? notifier;
  final PhotoProcessor photoProcessor;

  /// Makes the thumbnail of a photo fetched from the server.
  final Thumbnailer thumbnailer;
  final Future<TemplateLibrary> Function() loadTemplates;

  /// Reads the guide and its glossary, once ([guideContent]).
  final Future<GuideContent> Function() loadGuide;
  Future<GuideContent>? _guide;

  /// The guide and its glossary, read at the first call.
  Future<GuideContent> guideContent() => _guide ??= loadGuide();
  final UrlOpener openUrl;

  /// Opens a file attached to a task in another app (lot 4d).
  final FileOpener openFile;

  /// Shares a text, the list to buy, through the share sheet of the system.
  final TextSharer shareText;

  /// The export file picked for an import, `null` when cancelled (lot 8).
  final Future<Uint8List?> Function() pickBackup;

  /// The version of the app, for the manifest of an export (lot 8).
  final Future<String> Function() appVersion;

  /// The secrets at rest (the Keychain or the Android Keystore): the access
  /// to a server in the third way; `null` where there is none (tests that
  /// never connect).
  final Store? store;

  /// The connection to the address typed, in the third way.
  final ServerHttp Function(ServerAddress address) serverHttp;

  /// The read of the open databases when the phone is alone, made at a scan
  /// the person allowed (docs/adr/0015-barcode-lookup.md); the tests give a
  /// fake, and no test reaches a real host.
  final OpenFactsHttp Function() openFactsHttp;

  /// How long the phone waits before it asks a server again where the
  /// lookup of a code stands (two seconds, as the web's screen).
  final Duration lookupPoll;

  /// Whether the person allowed the lookup of a scanned code, when the phone
  /// is alone; `null` until they were asked.
  bool? barcodeLookupAllowed;

  Future<void> setBarcodeLookup(bool allowed) async {
    await repository.setBarcodeLookupAllowed(allowed);
    barcodeLookupAllowed = allowed;
    notifyListeners();
  }

  /// What the open databases know of [code], scanned for a form of
  /// [homeId] (docs/adr/0015-barcode-lookup.md). Alone, only when the person
  /// allowed it, from the phone; with a server, through the server's own
  /// lookup and never straight from the phone; with no lookup,
  /// [LookupState.off]. Nothing is written: the form fills itself.
  Future<BarcodeAnswer> lookUpBarcode(String homeId, String code) async {
    if (!isValidGtin(code)) return BarcodeAnswer(code, LookupState.failed);
    switch (syncMode) {
      case SyncMode.alone:
        if (barcodeLookupAllowed != true) {
          return BarcodeAnswer(code, LookupState.off);
        }
        final http = openFactsHttp();
        try {
          return await lookUpAlone(http, code);
        } finally {
          if (http is IoOpenFactsHttp) http.close();
        }
      case SyncMode.server:
        final address = await serverAddress();
        if (address == null) return BarcodeAnswer(code, LookupState.offline);
        final transport = _transport(address);
        try {
          var answer = await transport.barcodeLookup(homeId, code);
          for (
            var polls = 0;
            answer.state == LookupState.running && polls < 12;
            polls++
          ) {
            await Future<void>.delayed(lookupPoll);
            answer = await transport.barcodeLookup(homeId, code, start: false);
          }
          if (answer.state == LookupState.done && answer.hasPhoto) {
            answer = answer.withPhoto(
              await transport.barcodePhoto(homeId, code),
            );
          }
          return answer;
        } on ServerStopped {
          return BarcodeAnswer(code, LookupState.unavailable);
        } on ServerBusy {
          return BarcodeAnswer(code, LookupState.offline);
        }
      case SyncMode.relay:
        return BarcodeAnswer(code, LookupState.off);
    }
  }

  /// The redirects of the browser back to the app; the app's
  /// [SignInCallbacks] when `null`.
  final Stream<Uri>? signInCallbacks;

  /// Whether the data was read once; until then the app shows nothing.
  bool loaded = false;

  /// The way the phone is used (docs/adr/0010): alone when none is stored.
  SyncMode syncMode = SyncMode.alone;

  /// The first start: no way chosen and no home, so the app asks how it is
  /// to be used before it makes the first home. A phone with homes and no
  /// way (a build of lot 2) is alone and never asked.
  bool firstStart = false;

  List<HomeRow> homes = const [];
  HomeRow? current;

  /// The example home of the guide, if the phone has one (web ADR 0084): it
  /// is not in [homes], nor ever [current]; only the guide and its own
  /// screens show it.
  HomeRow? exampleHome;

  /// Whether [homeId] is the example home of the guide.
  bool isExample(String? homeId) => homeId != null && exampleHome?.id == homeId;
  bool todayAllHomes = false;

  /// Whether the person turned reminders on, and the phone still allows them.
  bool remindersOn = false;

  /// The words of the notifications, set by the app once the language is
  /// known and again when it changes.
  AppLocalizations? l10n;

  /// Grows on every change, so that a screen knows its data is stale.
  int revision = 0;

  List<HomeRow> get activeHomes =>
      homes.where((h) => h.archivedAt == null).toList();

  /// The selector is shown from two active homes on (`homes/current.py:31-32`).
  bool get showsSelector => activeHomes.length >= 2;

  /// Reads the homes again. With no way chosen and no home it is the first
  /// start: [firstStart] is set and nothing is made until [startAlone]; with
  /// a way chosen and no home, the first home is made, but on a server: the
  /// homes are the access's, and a home of the phone goes to the server
  /// (docs/adr/0010, "A home made on the phone in the third way"), so the
  /// person makes it. Reminders are planned again from the data as it is
  /// now.
  Future<void> refresh({String? firstHomeName}) async {
    final stored = await repository.storedSyncMode();
    final empty = (await repository.homes()).isEmpty;
    firstStart = stored == null && empty;
    if (firstHomeName != null &&
        stored != null &&
        stored != SyncMode.server &&
        empty) {
      await repository.createHome(name: firstHomeName);
    }
    syncMode = stored ?? SyncMode.alone;
    // The ways are offered once: a phone that took one has chosen.
    if (syncMode != SyncMode.alone) waysToChoose = false;
    barcodeLookupAllowed = await repository.barcodeLookupAllowed();
    serverAddressShown = syncMode == SyncMode.server
        ? (await serverAddress())?.display
        : null;
    loaded = true;
    homes = await repository.homes();
    current = await repository.currentHome();
    exampleHome = await repository.exampleHome();
    // A step whose state is true is ticked at once, whichever screen made
    // the row (web ADR 0084, "How a step ticks by itself"): every change of
    // the screens ends here.
    if (exampleHome case final example?) {
      await repository.tickGuide((await guideContent()).guide, example.id);
    }
    todayAllHomes = await repository.todayShowsAllHomes();
    serverSync.refused = await repository.refusedChanges();
    _watchLocalWrites();
    remindersOn = await _remindersStillAllowed();
    revision++;
    notifyListeners();
    await reschedule();
  }

  /// The first start, "Alone on this phone": stores the way, then makes the
  /// first home, named [firstHomeName].
  Future<void> startAlone(String firstHomeName) async {
    await repository.setSyncMode(SyncMode.alone);
    await refresh(firstHomeName: firstHomeName);
  }

  /// Whether the three ways to use the app are still to be offered: set when
  /// the first home is made at the first start, until the person has chosen
  /// (docs/adr/0022). Not stored: a phone closed before the choice is alone,
  /// with its home, and Plus offers the ways again.
  bool waysToChoose = false;

  /// The home made by the first step of the first start, until the ways are
  /// left; `null` after, and on a phone that never made one.
  String? _firstHomeId;

  /// Whether the phone is still the empty phone the first start made: the
  /// ways are being chosen, and its only home is the one just named, with
  /// nothing in it. Then the confirmation of a server that has homes treats
  /// the phone as empty (docs/adr/0022); a phone that added anything keeps
  /// the choice between its homes and the server's.
  Future<bool> phoneIsFresh() async {
    final id = _firstHomeId;
    if (!waysToChoose || id == null) return false;
    final mine = await repository.homes();
    return mine.length == 1 &&
        mine.single.id == id &&
        await repository.homeIsUntouched(id);
  }

  /// The first start, first step: the first home, named [name], made with
  /// the phone alone as every phone starts; the ways are offered next.
  Future<void> startFirstHome(String name) async {
    waysToChoose = true;
    try {
      await startAlone(name);
      final made = await repository.homes();
      _firstHomeId = made.length == 1 ? made.single.id : null;
    } on Object {
      waysToChoose = false;
      rethrow;
    }
  }

  /// The ways were chosen, or left: the app opens.
  void waysDone() {
    if (!waysToChoose) return;
    waysToChoose = false;
    _firstHomeId = null;
    notifyListeners();
  }

  // ---------- the third way: a Housecairn server (lot 4b) ----------

  Store get _store =>
      store ?? (throw StateError('No secure store on this build.'));

  ServerTransport _transport(ServerAddress address, {Store? store}) =>
      ServerTransport(
        address: address,
        http: serverHttp(address),
        store: store ?? _store,
        state: repository.serverState,
        device: repository.deviceB64,
        schemaVersion: repository.schemaVersion,
        seenStore: repository.serverSeen,
      );

  /// Signs in to [address] in the system browser (OAuth 2 with PKCE); the
  /// access is then in [store], nothing of the homes was sent or received.
  /// A phone with homes asks for the right to create homes (`homes.create`,
  /// web ADR 0078), so that it may keep them on the server (lot 4c).
  Future<void> signInToServer(ServerAddress address) => ServerConnector(
    http: serverHttp,
    store: _store,
    openBrowser: openUrl,
    deviceName: l10n?.serverDeviceName ?? 'HouseCairn',
    callbacks: signInCallbacks,
  ).signIn(address, createHomes: homes.isNotEmpty);

  /// The homes the access chosen in the browser covers, and their members.
  Future<List<ServerHome>> serverHomesOffered(ServerAddress address) async {
    final transport = _transport(address);
    await transport.capabilities();
    return transport.homes();
  }

  /// Forgets an access signed in but not confirmed: revoked on the server
  /// when it answers, deleted from [store] whatever happens.
  Future<void> forgetServer(ServerAddress address) =>
      _transport(address).disconnect();

  /// The confirmation of the third way at the first start: the phone has no
  /// home, so it keeps the server's (docs/adr/0010, "Moving from one way to
  /// another"): the way and the address are stored, then the first sync
  /// brings the homes of the access.
  Future<void> startServer(ServerAddress address) async {
    await repository.setServerAddress(address.display);
    await repository.setSyncMode(SyncMode.server);
    await syncWithServer(throwing: true);
  }

  /// "Keep this phone's homes" (docs/adr/0010, "Moving from one way to
  /// another", lot 4c): the server creates each home of the phone it does
  /// not list yet, under the phone's id; only once all are there does the
  /// phone change: every row of them waits in `op_log`, the way and the
  /// address are stored, and the sync sends them. A refusal
  /// ([HomeRefused]) or no network before that leaves the phone as it was;
  /// a cut after it is taken up by the next sync, which sends what is left
  /// with the same ids and clocks, so nothing is made twice. The state of
  /// the sending is the one of any sync ([serverSync]).
  Future<void> sendHomesToServer(ServerAddress address) async {
    final transport = _transport(address);
    final listed = {for (final h in await transport.homes(keep: false)) h.id};
    final mine = await repository.homes();
    for (final home in mine) {
      if (listed.contains(home.id)) continue;
      await transport.createHome(
        home.id,
        name: home.name,
        currency: home.currency,
        hemisphere: home.hemisphere,
      );
    }
    // A home the access lists already (the phone back on a server it left)
    // keeps its changes as they wait, each with the clock of its field.
    await repository.queueHomesForServer(
      {for (final h in mine) h.id},
      onServer: {
        for (final h in mine)
          if (listed.contains(h.id)) h.id,
      },
    );
    await repository.setServerAddress(address.display);
    await repository.setSyncMode(SyncMode.server);
    // Not throwing: the phone is on the server now, and a cut from here on
    // is the state of the sync, taken up by the next one.
    await syncWithServer();
  }

  /// "Keep the server's homes" (docs/adr/0010, lot 4c), after the export
  /// was offered and the confirmation typed: the server is asked first, so
  /// that nothing goes from a phone that cannot reach it; then every home
  /// of the phone is erased (the example home of the guide stays), and the
  /// first sync brings the server's, as at the first start.
  Future<void> keepServerHomes(ServerAddress address) async {
    await _transport(address).homes(keep: false);
    await repository.removeHomesForServer();
    await startServer(address);
  }

  /// The address of the server in use, in the third way.
  Future<ServerAddress?> serverAddress() async =>
      ServerAddress.stored(await repository.serverAddress());

  /// The address of the server in use as Settings shows it; `null` outside
  /// the third way.
  String? serverAddressShown;

  /// A new sign-in to the server in use, not confirmed yet: its credential
  /// is in memory only ([HeldCredentialStore]), the secure store still holds
  /// the access the server stopped.
  HeldCredentialStore? _signInHeld;

  /// After the server revoked or expired the access
  /// ([ServerStop.disconnected]): a new sign-in to [address] in the browser,
  /// then the homes the new access covers, read only. Nothing is written to
  /// the secure store nor to the phone's record of the server until
  /// [confirmSignInAgain]; on any failure the new access is dropped
  /// ([dropSignInAgain]) and the error goes to the caller.
  Future<List<ServerHome>> signInAgain(ServerAddress address) async {
    await dropSignInAgain();
    final held = HeldCredentialStore(_store);
    _signInHeld = held;
    try {
      await ServerConnector(
        http: serverHttp,
        store: held,
        openBrowser: openUrl,
        deviceName: l10n?.serverDeviceName ?? 'HouseCairn',
        callbacks: signInCallbacks,
      ).signIn(address);
      final transport = _transport(address, store: held);
      await transport.capabilities();
      return await transport.homes(keep: false);
    } on Object {
      await dropSignInAgain();
      rethrow;
    }
  }

  /// Connect, after [signInAgain]: the new access goes to the secure store,
  /// the old one is revoked on the server at best (it may only have
  /// expired, and would stay known to the server), and the phone syncs at
  /// once from where it was. The homes the new access no longer covers
  /// leave the phone at that sync, as any home gone; the confirmation named
  /// them.
  Future<void> confirmSignInAgain() async {
    final credential = _signInHeld?.credential;
    if (credential == null) {
      // Connect again after a sync that failed: the new access is stored
      // already, only the sync is tried again.
      await syncWithServer(throwing: true);
      if (serverSync.stopped case final reason?) throw ServerStopped(reason);
      return;
    }
    _signInHeld = null;
    final address = await serverAddress();
    final old = await ServerCredential.read(_store);
    await credential.write(_store);
    if (address != null && old != null && old.refresh != credential.refresh) {
      await _revokeAtBest(address, old);
    }
    serverSync.stopped = null;
    await syncWithServer(throwing: true);
  }

  /// Back, Cancel or a failure after [signInAgain]: the new access is
  /// forgotten at once and revoked on the server at best; the secure store
  /// and the phone's record of the server stay as they were.
  Future<void> dropSignInAgain() async {
    final held = _signInHeld;
    _signInHeld = null;
    final credential = held?.credential;
    if (held == null || credential == null) return;
    final address = await serverAddress();
    if (address != null) await _revokeAtBest(address, credential);
  }

  /// Revokes [credential] on [address] when the server answers; never
  /// throws, and leaves the secure store and the record of the server alone.
  Future<void> _revokeAtBest(
    ServerAddress address,
    ServerCredential credential,
  ) async {
    final alone = HeldCredentialStore(_store);
    try {
      await credential.write(alone);
      await _transport(address, store: alone).disconnect(keepState: true);
    } on Object {
      // At best: the access can still be revoked on the server's page.
    }
  }

  /// What the screens show of the sync with the server (lot 4b).
  final serverSync = ServerSyncStatus();

  Future<SyncReport?>? _syncing;
  bool _syncAgain = false;
  Timer? _syncSoon;
  StreamSubscription<void>? _localWrites;

  /// Syncs with the server: at the opening, when the app comes back to the
  /// front, and [syncDelay] after the last change made on the phone (lot 4b,
  /// ADR 0010, "the phone syncs at the opening and in the background").
  /// One round at a time: asked while one runs, another follows it. An
  /// error is kept in [serverSync] for the screens; with [throwing], the
  /// caller gets it too (the confirmation of the third way).
  Future<SyncReport?> syncWithServer({bool throwing = false}) async {
    if (_syncing case final running?) {
      _syncAgain = true;
      return running;
    }
    final done = Completer<SyncReport?>();
    _syncing = done.future;
    SyncReport? report;
    try {
      do {
        _syncAgain = false;
        report = await _syncRound();
      } while (_syncAgain);
      done.complete(report);
      return report;
    } on Object {
      done.complete(null);
      if (throwing) rethrow;
      return null;
    } finally {
      _syncing = null;
      await refresh();
    }
  }

  /// One round of sync with the server; nothing outside the third way, and
  /// nothing while the server stopped the access ([ServerStop.disconnected]),
  /// not even from "Sync now": only a new sign-in, confirmed, lets the
  /// phone send again ([confirmSignInAgain]).
  Future<SyncReport?> _syncRound() async {
    if (serverSync.stopped == ServerStop.disconnected) return null;
    if (syncMode != SyncMode.server &&
        await repository.storedSyncMode() != SyncMode.server) {
      return null;
    }
    final address = await serverAddress();
    if (address == null) return null;
    final status = serverSync;
    status.running = true;
    notifyListeners();
    try {
      final transport = _transport(address);
      final held = await _createPhoneHomes(transport);
      final report = await SyncEngine(
        repository,
        transport,
        thumbnailer: thumbnailer,
        hold: held,
      ).sync();
      await _restoreDropped(transport);
      // The homes sent archived are archived again, now that the phone has
      // the clock of their creation on the server; one more round sends it.
      if (await repository.rearchiveSentHomes()) _syncAgain = true;
      status
        ..lastSync = repository.clock.now()
        ..stopped = null
        ..unreachable = false
        ..failed = false
        ..notices = [
          ...status.notices,
          for (final n in report.notices)
            if (ServerSyncStatus.shown.contains(n.kind)) n,
        ];
      return report;
    } on ServerStopped catch (e) {
      status.stopped = e.reason;
      rethrow;
    } on ServerHttpException {
      status.unreachable = true;
      rethrow;
    } on ServerBusy {
      status.unreachable = true;
      rethrow;
    } on Object {
      status.failed = true;
      rethrow;
    } finally {
      status.running = false;
    }
  }

  /// A home made on this phone in the third way (docs/adr/0010, "A home
  /// made on the phone in the third way"): before its rows go, the server
  /// creates it under the phone's id (`POST /api/v1/sync/homes/`, which
  /// takes the same home again), and every row of it waits in `op_log` as
  /// for "Keep this phone's homes" ([Repository.queueHomesForServer]). A
  /// home of the access, one gone, and the example home of the guide are
  /// never sent. A refusal is kept in [ServerSyncStatus.homesRefused] for
  /// the line of the sync, and the changes of that home stay in `op_log`,
  /// held out of the round: the next one tries again. The homes held.
  Future<Set<String>> _createPhoneHomes(ServerTransport transport) async {
    final known = await transport.homesKnown();
    final mine = [
      for (final h in await repository.homes())
        if (!known.contains(h.id)) h,
    ];
    if (mine.isEmpty) {
      serverSync.homesRefused = const [];
      return const {};
    }
    // The list of the access, read again: a home made by another round, or
    // listed since, is not created twice.
    final listed = {for (final h in await transport.homes()) h.id};
    final gone = await transport.homesGoneKnown();
    final created = <String>{};
    final refused = <HomeNotCreated>[];
    for (final home in mine) {
      if (listed.contains(home.id) || gone.contains(home.id)) continue;
      try {
        await transport.createHome(
          home.id,
          name: home.name,
          currency: home.currency,
          hemisphere: home.hemisphere,
        );
        created.add(home.id);
      } on HomeRefused catch (e) {
        refused.add(HomeNotCreated(home.id, home.name, e.code));
      }
    }
    if (created.isNotEmpty) {
      await repository.queueHomesForServer(created);
      // Listed now: its feed comes with the pull of this round.
      await transport.homes();
    }
    serverSync.homesRefused = refused;
    return {for (final r in refused) r.home};
  }

  /// How long after the last change of the phone it syncs.
  final Duration syncDelay;

  /// Syncs [syncDelay] after now, unless another change comes first; not
  /// while the server stopped this phone (a sign-in, an update or another
  /// address is needed: [syncWithServer] from the screens still tries, but
  /// for a stopped access, which waits for a new sign-in).
  void syncSoon() {
    if (syncMode == SyncMode.relay) {
      // Grouped: a burst of changes (typing) asks for one round.
      _syncSoon?.cancel();
      _syncSoon = Timer(syncDelay, syncWithFamily);
      return;
    }
    if (syncMode != SyncMode.server || serverSync.stoppedForGood) return;
    _syncSoon?.cancel();
    _syncSoon = Timer(syncDelay, syncWithServer);
  }

  /// The app comes back to the front: a sync, at once.
  Future<void> resumed() async {
    // A purchase that waits for its activation is sent again at once.
    unawaited(subscription.retryWaiting(foreground: true));
    if (syncMode == SyncMode.relay) {
      _syncSoon?.cancel();
      await syncWithFamily();
      return;
    }
    if (syncMode != SyncMode.server || serverSync.stoppedForGood) return;
    _syncSoon?.cancel();
    await syncWithServer();
  }

  /// The opening of the app: the homes, the reminder tapped, then a sync in
  /// the second or the third way.
  Future<void> open({String? firstHomeName}) async {
    await _resumeLeaving();
    await refresh(firstHomeName: firstHomeName);
    if (syncMode == SyncMode.relay && store != null) {
      // A recovery code the person never confirmed is shown again.
      try {
        recoveryCodeToShow = await _keyStore.pendingRecoveryCode();
      } on Object {
        recoveryCodeToShow = null;
      }
    }
    opened = true;
    notifyListeners();
    if (!_ready.isCompleted) _ready.complete();
    // Scheduled again at each opening (a task the system dropped, an app
    // updated); cancelled outside a family.
    unawaited(_tellBackground(syncMode == SyncMode.relay));
    // The target of the wake-up push, at each opening (lot 6e4b): sent
    // again only when it changed.
    if (syncMode == SyncMode.relay) {
      unawaited(refreshPush());
      // The subscription of the space: what was last seen, the store's
      // purchases the relay has not confirmed yet (lot 7).
      unawaited(subscription.load());
    }
    await openLaunchReminder();
    if (syncMode == SyncMode.server) await syncWithServer();
    if (syncMode == SyncMode.relay) await syncWithFamily();
  }

  void _watchLocalWrites() {
    if (syncMode == SyncMode.server || syncMode == SyncMode.relay) {
      _localWrites ??= repository.localWrites.listen((_) => syncSoon());
    } else {
      _localWrites?.cancel();
      _localWrites = null;
      _syncSoon?.cancel();
    }
  }

  @override
  void dispose() {
    _syncSoon?.cancel();
    _localWrites?.cancel();
    super.dispose();
  }

  /// Sends the refused change [id] again, with a sync at once.
  Future<void> sendAgain(int id) async {
    await repository.sendAgain(id);
    await syncWithServer();
  }

  /// "Try again" for the files the server did not take: every one that is
  /// not done is tried at once, with no wait, the refused ones too.
  Future<void> retryFiles() async {
    await repository.retryFiles();
    if (syncMode == SyncMode.relay) {
      await syncWithFamily();
    } else {
      await syncWithServer();
    }
  }

  /// Drops the refused change [id]: it is no longer sent, and a sync at once
  /// puts the server's value back on the phone (maintainer's decision,
  /// 2026-11-16); out of reach, it comes with the next sync.
  Future<void> dropRefused(int id) async {
    await repository.dropRefused(id);
    await syncWithServer();
  }

  /// The rows of the changes dropped, read again from the server's snapshot
  /// of their home and put back as it holds them.
  Future<List<SyncNotice>> _restoreDropped(ServerTransport transport) async {
    final notices = <SyncNotice>[];
    for (final MapEntry(key: home, value: rows)
        in (await repository.serverRereads()).entries) {
      final found = await transport.serverRows(home, rows);
      notices.addAll(
        await repository.restoreServerRows(
          home,
          rows,
          operations: found?.operations,
          present: found?.present ?? const {},
        ),
      );
    }
    return notices;
  }

  /// The notices of the past syncs were read.
  void dismissNotices() {
    serverSync.notices = const [];
    notifyListeners();
  }

  /// The move to a server is open to a phone alone, with homes or without
  /// (docs/plan.md, lot 4c): with homes, the confirmation asks which to
  /// keep, and the phone never merges nor drops them on its own. From a
  /// family, one way at a time: the phone leaves it first (docs/adr/0010).
  bool get canMoveToServer => syncMode == SyncMode.alone;

  /// The changes of this phone not yet sent to the server, oldest first.
  Future<List<SyncOperation>> unsentChanges() async => [
    for (final o in await repository.outgoing()) o.operation,
  ];

  /// The move server → alone (docs/adr/0010, "Moving from one way to
  /// another"): the changes not sent are sent first; when the server cannot
  /// be reached, nothing changes and they are given back, unless
  /// [keepUnsent] says the person confirmed leaving with them on this phone
  /// only. Then the access is revoked and deleted from [store], the marks
  /// and the transport's state go, and the homes stay as they were at the
  /// last sync, no longer synced.
  Future<List<SyncOperation>> leaveServer({bool keepUnsent = false}) async {
    // Never two rounds at once: the one running ends first.
    _syncSoon?.cancel();
    await _syncing;
    final address = await serverAddress();
    // The access stopped by the server sends nothing more: the changes not
    // sent are named, as with no network.
    final stopped = serverSync.stopped == ServerStop.disconnected;
    if (stopped && !keepUnsent && (await unsentChanges()).isNotEmpty) {
      return unsentChanges();
    }
    if (!stopped && address != null && (await unsentChanges()).isNotEmpty) {
      try {
        await SyncEngine(repository, _transport(address)).sync();
      } on ServerHttpException {
        if (!keepUnsent) return unsentChanges();
      } on ServerBusy {
        if (!keepUnsent) return unsentChanges();
      } on ServerStopped {
        if (!keepUnsent) return unsentChanges();
      }
    }
    if (address != null) await _transport(address).disconnect();
    final left = await repository.outgoing();
    if (left.isNotEmpty) await repository.acknowledge(left.last.seq);
    await repository.forgetServerSeen();
    await repository.forgetFileSync();
    // The changes the server refused stay in the homes of this phone, as
    // they were made; they are no longer to be sent anywhere.
    await repository.forgetRefused();
    serverSync.reset();
    await repository.setServerAddress(null);
    await repository.setSyncMode(SyncMode.alone);
    await refresh();
    return const [];
  }

  Future<void> choose(String homeId) async {
    await repository.chooseHome(homeId);
    await refresh();
  }

  Future<void> showAllHomes() async {
    await repository.showAllHomesOnToday();
    await refresh();
  }

  // ---------- reminders ----------

  /// Reminders are on when the person turned them on and the system still
  /// allows notifications; when it was revoked since, they go back off.
  Future<bool> _remindersStillAllowed() async {
    if (!await repository.remindersEnabled()) return false;
    final n = notifier;
    if (n == null) return true;
    if (await n.permitted()) return true;
    await repository.setRemindersEnabled(false);
    return false;
  }

  /// Turns reminders on or off. The permission is asked here, at the moment
  /// the person asks for reminders and not before; `false` when they refuse,
  /// and reminders stay off.
  Future<bool> setReminders(bool on) async {
    final n = notifier;
    if (on) {
      if (n == null || !await n.requestPermission()) return false;
    }
    await repository.setRemindersEnabled(on);
    remindersOn = on;
    if (!on) await n?.cancelAll();
    notifyListeners();
    await reschedule();
    await subscription.rescheduleNotices();
    return true;
  }

  bool _planning = false;
  bool _again = false;

  /// Plans the reminders from the data and schedules them, replacing the
  /// pending ones: at every start and after every change, so that a task
  /// done, postponed, changed or deleted is reminded as it now is.
  Future<void> reschedule() async {
    final n = notifier;
    final words = l10n;
    if (!remindersOn || n == null || words == null) return;
    if (_planning) {
      _again = true;
      return;
    }
    _planning = true;
    try {
      do {
        _again = false;
        final active = await repository.activeHomes();
        final plan = planReminders(
          sources: await repository.reminderSources(),
          now: repository.clock.now().toLocal(),
          namesHomes: active.length >= 2,
          texts: ReminderWords(words),
        );
        await n.cancelAll();
        for (final reminder in plan.all) {
          await n.schedule(
            id: reminder.id,
            title: reminder.title,
            body: reminder.body,
            at: reminder.at,
            channel: words.remindersChannel,
            payload: reminder.payload,
          );
        }
      } while (_again);
    } finally {
      _planning = false;
    }
    // `cancelAll` above took the notices of the end of a subscription too.
    await subscription.rescheduleNotices();
  }

  /// Opens the home of a reminder the person tapped: it becomes the current
  /// one (docs/spec.md, "Reminders").
  Future<void> openReminder(String payload) async {
    final homeId = payload.split('/').first;
    if (activeHomes.any((h) => h.id == homeId)) await choose(homeId);
  }

  bool _launchChecked = false;

  /// Handles the tap that started the app when a notification was tapped
  /// while the app was not running: the same as a tap while it runs. Once per
  /// start; call it when the homes are read.
  Future<void> openLaunchReminder() async {
    if (_launchChecked) return;
    _launchChecked = true;
    final payload = await notifier?.launchPayload();
    if (payload != null) await openReminder(payload);
  }
}

/// The sync with the server as the screens show it (lot 4b): running, when
/// it last went through, why the server stopped the phone, the notices to
/// read, and the changes the server refused.
class ServerSyncStatus {
  /// The notices of a sync shown to the person: an undo taken back, a row
  /// dropped after a restart from the snapshot.
  static const shown = {
    SyncNoticeKind.undoReverted,
    SyncNoticeKind.droppedAfterRestart,
    SyncNoticeKind.viewChanged,
  };

  bool running = false;
  DateTime? lastSync;

  /// Why the server stopped this phone at the last round; `null` when it
  /// went through.
  ServerStop? stopped;

  /// The last round found no server, or a server too busy to answer: the
  /// phone tries again by itself.
  bool unreachable = false;

  /// The last round failed for another reason.
  bool failed = false;

  List<SyncNotice> notices = const [];
  List<RefusedChange> refused = const [];

  /// The homes made on this phone that the server did not create at the
  /// last round; their changes wait on the phone.
  List<HomeNotCreated> homesRefused = const [];

  /// The server stopped the phone until the person acts (sign in again,
  /// update the app or the server, use https): the phone does not try by
  /// itself until then, nor at the next opening of the app.
  bool get stoppedForGood => stopped != null;

  void reset() {
    running = false;
    lastSync = null;
    stopped = null;
    unreachable = false;
    failed = false;
    notices = const [];
    refused = const [];
    homesRefused = const [];
  }
}

/// A home made on this phone that the server did not create, and why: the
/// code of its answer (`cannot_create_homes`, `id_taken`, `malformed`, or
/// the status).
class HomeNotCreated {
  const HomeNotCreated(this.home, this.name, this.code);

  final String home;
  final String name;
  final String code;
}

/// The sync with the relay of the family as the screens show it (lot 6e3).
class FamilySyncStatus {
  bool running = false;
  DateTime? lastSync;

  /// The relay could not be reached, or was down for a moment.
  bool unreachable = false;

  /// The space is full: the relay refused data for its quota.
  bool quotaFull = false;

  /// The relay asked to wait this long before the next round.
  Duration? pausedFor;

  /// This phone is no longer in the family (another phone removed it).
  bool removed = false;

  /// The relay refused with `402` what this phone sends: the space is not
  /// paid. Nothing is lost: the changes wait in the queue (lot 7).
  bool paymentRequired = false;

  /// The last round failed for another reason.
  bool failed = false;

  void reset() {
    running = false;
    lastSync = null;
    unreachable = false;
    quotaFull = false;
    pausedFor = null;
    removed = false;
    paymentRequired = false;
    failed = false;
  }
}

/// The words of the notifications, from the ARB files.
class ReminderWords implements ReminderTexts {
  ReminderWords(this.l10n);

  final AppLocalizations l10n;

  @override
  String title(String task, String? homeName) =>
      homeName == null ? task : l10n.reminderTitleHome(homeName, task);

  @override
  String due(Day dueOn) => l10n.dueOn(
    DateFormat.yMMMd(l10n.localeName)
        .format(DateTime(dueOn.year, dueOn.month, dueOn.day)),
  );

  @override
  String summaryTitle(int count) => l10n.reminderSummaryTitle(count);

  @override
  String summaryLine(String? homeName, int count) => homeName == null
      ? l10n.reminderSummaryLine(count)
      : l10n.reminderSummaryLineHome(homeName, count);
}

/// Gives [AppState] to the screens below it.
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child})
    : super(notifier: state);

  static AppState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
