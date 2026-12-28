// SPDX-License-Identifier: AGPL-3.0-only

// Two installs of the app, on two Android emulators, synced through the real
// relay image (docs/two-phones-e2e.md). The same test APK runs on both
// phones; tool/two_phones/run.py, on the host, installs it, starts it on
// each emulator and serves the rendezvous of the two phones: the role of a
// phone ("a" or "b") is the host port its `adb reverse` of
// 127.0.0.1:8765 leads to, and the phones hand each other the invitation and
// the six-digit code there, as two people would in the same room. The host
// also plays what no app can do to itself: it sends phone B to the
// background and forces its WorkManager job (`cmd jobscheduler run -f`).
//
// The relay is reached at 127.0.0.1:8000 on each phone, the `adb reverse` of
// the relay container's port on the host: plain HTTP to a loopback address,
// which the relay client takes in a debug build only.
//
// The phones drive the app as its screens do, through the same calls
// (`AppState`, `FamilyContext`, `FamilyDevice`, `JoiningPhone`): the test
// asserts what reached each phone's database, not pixels.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:housecairn_mobile/data/database.dart';
import 'package:housecairn_mobile/data/repository.dart';
import 'package:housecairn_mobile/domain/photos.dart';
import 'package:housecairn_mobile/phone.dart';
import 'package:housecairn_mobile/sync/background_task.dart';
import 'package:housecairn_mobile/sync/family/family_space.dart';
import 'package:housecairn_mobile/sync/family/invitation.dart';
import 'package:housecairn_mobile/sync/mode.dart';
import 'package:housecairn_mobile/sync/push/push_wake.dart';
import 'package:housecairn_mobile/sync/push/system_push.dart';
import 'package:housecairn_mobile/sync/server_address.dart';
import 'package:housecairn_mobile/ui/state.dart';
import 'package:image/image.dart' as img;
import 'package:integration_test/integration_test.dart';

/// The rendezvous on the host, through `adb reverse`.
final _host = Uri.parse('http://127.0.0.1:8765');

/// The relay, through `adb reverse`.
const _relay = 'http://127.0.0.1:8000';

final _http = HttpClient();

Future<(int, String)> _call(String method, String path, [String? body]) async {
  final request = await _http.openUrl(method, _host.resolve(path));
  if (body != null) {
    // A length, not chunks: the host reads Content-Length.
    final bytes = utf8.encode(body);
    request.headers.contentType = ContentType.text;
    request.contentLength = bytes.length;
    request.add(bytes);
  }
  final response = await request.close();
  return (response.statusCode, await utf8.decodeStream(response));
}

/// A line in the log of the host, prefixed with the role of this phone.
Future<void> say(String line) async {
  // ignore: avoid_print
  print('two-phones: $line');
  try {
    await _call('POST', '/log', line);
  } on Object {
    // The log of the host is a help, never a failure.
  }
}

Future<void> put(String key, String value) async {
  final (status, _) = await _call('POST', '/put/$key', value);
  if (status != 200) throw StateError('put $key: $status');
}

/// The value the other phone put under [key], waited for.
Future<String> take(
  String key, {
  Duration timeout = const Duration(minutes: 4),
}) async {
  final end = DateTime.now().add(timeout);
  while (true) {
    final (status, body) = await _call('GET', '/get/$key');
    if (status == 200) return body;
    if (DateTime.now().isAfter(end)) {
      throw TimeoutException('waited for "$key"', timeout);
    }
    await Future<void>.delayed(const Duration(milliseconds: 500));
  }
}

/// Asks the host for [action] on this phone (`background`, `run-job`).
Future<String> host(String action) async {
  final (status, body) = await _call('POST', '/host/$action');
  if (status != 200) throw StateError('host $action: $status\n$body');
  return body;
}

/// Polls [check] until it holds, syncing first with [sync] when given.
Future<void> until(
  String what,
  Future<bool> Function() check, {
  Future<void> Function()? sync,
  Duration timeout = const Duration(minutes: 2),
}) async {
  final end = DateTime.now().add(timeout);
  while (true) {
    if (sync != null) await sync();
    if (await check()) return;
    if (DateTime.now().isAfter(end)) {
      throw TimeoutException('never: $what', timeout);
    }
    await Future<void>.delayed(const Duration(seconds: 1));
  }
}

/// A JPEG as a camera makes one, with bytes of this run only.
Uint8List cameraJpeg(int seed) {
  final image = img.Image(width: 96, height: 64);
  for (var y = 0; y < 64; y++) {
    for (var x = 0; x < 96; x++) {
      image.setPixelRgb(x, y, (x * 3 + seed) % 256, (y * 4) % 256, seed % 256);
    }
  }
  return img.encodeJpg(image, quality: 90);
}

/// The push of the system (UnifiedPush through the ntfy app run.py installs
/// on phone B), held back until the test arms it: a target registered at
/// the entry in the family would be woken by every batch of A, and the relay
/// wakes a device at most once every 20 minutes.
class ArmedPush implements PushSource {
  PushSource? system;
  bool armed = false;

  /// The wake-ups the system delivered to the app.
  int wakes = 0;

  @override
  Future<PushOffer> offer() async {
    final source = system;
    return armed && source != null
        ? source.offer()
        : const PushOffer(ios: false);
  }

  @override
  Future<PushTarget?> register(
    PushChannel channel, {
    String? distributor,
    String? vapid,
  }) async {
    final source = system;
    if (!armed || source == null) return null;
    return source.register(channel, distributor: distributor, vapid: vapid);
  }

  @override
  Future<void> unregister(PushChannel channel) async =>
      system?.unregister(channel);
}

/// The app as `main` opens it: the phone's database and secure store, the
/// WorkManager scheduler, the push of the system, the state of the screens.
Future<AppState> openApp(String firstHome, {ArmedPush? push}) async {
  final phone = await openPhone();
  final background = await WorkmanagerScheduler.initialize();
  final state = AppState(
    phone.repository,
    store: phone.secrets,
    installMark: phone.installMark,
    background: background,
    pushSource: push,
  );
  if (push != null) {
    // As `main` does: a wake-up runs `onPushWake`, never a sync of the test.
    push.system = await systemPushSource(
      onRenewed: (target) => state.pushRenewed(target),
      onWake: () async {
        push.wakes++;
        await say('wake-up received (${push.wakes})');
        return state.onPushWake();
      },
    );
  }
  await state.startAlone(firstHome);
  return state;
}

Future<void> syncOf(AppState state) async {
  await state.syncWithFamily();
}

Future<TaskRow?> taskOf(Repository repo, String id) => repo.task(id);

/// The one open occurrence of the task [id].
Future<OccurrenceRow?> openOf(Repository repo, String id) async =>
    (await repo.openOccurrencesOf(id)).firstOrNull;

Future<void> phoneA(AppState state, ServerAddress address) async {
  final repo = state.repository;
  final context = await state.familyContext(address);
  // A starts the family, keeps the recovery code, writes it down.
  final (device, code) = await context.start();
  await state.keepRecoveryCode(code.text(context.crypto));
  await state.enterFamily(address, device);
  await state.confirmRecoveryCode();
  // "Who are you?": A adds its member; the member of B is added too, for B
  // to choose.
  final robin = await repo.addMember('Robin');
  await repo.setOwnMember(robin);
  final sam = await repo.addMember('Sam');
  final home = state.current!.id;
  await syncOf(state);
  await say('family started, home $home, members Robin and Sam');

  // The invitation, shown as a QR code, read by B.
  final invitation = await device.invite(address.display);
  await put('invitation', invitation.toText());
  final shown = await take('code');
  JoinClaim? claim;
  await until('the claim of B', () async {
    claim = await device.request(invitation);
    return claim != null;
  });
  // The person types on A the code B shows.
  await device.admit(claim!, typed: shown);
  await put('admitted', '1');
  await say('B admitted');
  await syncOf(state);

  // A task made on A, seen on B.
  final task = await repo.createTask(
    home,
    const TaskInput(title: 'Clean the gutters'),
  );
  final occurrence = (await openOf(repo, task))!.id;
  await syncOf(state);
  await put('task', task);
  await take('b-sees-task');
  await say('B sees the task');

  // B marks it done; A sees it done.
  await take('b-done');
  await until(
    'the task done by B, on A',
    () async => (await repo.occurrence(occurrence))?.status == 'done',
    sync: () => syncOf(state),
  );
  final done = (await repo.occurrence(occurrence))!;
  expect(done.completedById, sam, reason: 'done by the member B chose');
  await say('A sees the task done by Sam');

  // A photo taken on A, seen on B with its bytes.
  final room = await repo.createRoom(home, name: 'Attic');
  final photo = await repo.addPhoto(
    home,
    processPhoto(cameraJpeg(DateTime.now().millisecond)),
    roomId: room,
  );
  await until(
    'the photo of A sent',
    () async => (await repo.fileQueue()).waiting == 0,
    sync: () => syncOf(state),
  );
  final bytes = repo.photoFile((await repo.photo(photo))!).readAsBytesSync();
  await put('photo', '$photo ${base64.encode(bytes)}');
  await take('b-sees-photo');
  await say('B has the photo, same bytes');

  // While B is in the background: a change on A that only B's background
  // task can bring to B.
  await take('b-in-background');
  final later = await repo.createTask(
    home,
    const TaskInput(title: 'Bleed the radiators'),
  );
  await syncOf(state);
  await put('later-task', later);
  await take('b-background-pulled');
  await say('the background task of B pulled the task');

  // The wake-up push: once B is registered with its distributor, a change
  // on A makes the relay wake B through ntfy.
  await take('b-push-ready');
  final woken = await repo.createTask(
    home,
    const TaskInput(title: 'Test the smoke alarm'),
  );
  await syncOf(state);
  await put('wake-task', woken);
  await take('b-woken', timeout: const Duration(minutes: 3));
  await say('B was woken through ntfy and pulled the task');

  // B leaves. Nothing of B reaches A any more, nothing of A reaches B.
  await take('b-left');
  final afterLeave = await repo.createTask(
    home,
    const TaskInput(title: 'Service the boiler'),
  );
  await syncOf(state);
  await put('after-leave-task', afterLeave);
  final bAfterLeave = await take('b-after-leave-task');
  // B's change waits a while on B's side: A syncs for 20 seconds and must
  // never see it.
  final end = DateTime.now().add(const Duration(seconds: 20));
  while (DateTime.now().isBefore(end)) {
    await syncOf(state);
    expect(
      await taskOf(repo, bAfterLeave),
      isNull,
      reason: 'nothing of B after it left',
    );
    await Future<void>.delayed(const Duration(seconds: 2));
  }
  await put('a-checked', '1');
  await say('A received nothing of B after B left');
}

Future<void> phoneB(
  AppState state,
  ServerAddress address,
  ArmedPush push,
) async {
  final repo = state.repository;
  final context = await state.familyContext(address);
  // B reads the invitation (the QR code of A) and claims it.
  final invitation = Invitation.parse(await take('invitation'));
  final joining = JoiningPhone(
    context.crypto,
    context.relay,
    invitation,
    id: context.deviceId,
    keys: context.keys,
    name: 'Second phone',
  );
  final code = await joining.claim();
  await put('code', code);
  await take('admitted');
  final device = await joining.join(now: context.now);
  await context.keepOwnMember(device);
  await state.enterFamily(address, device);
  // "Who are you?": B chooses Sam, the member A added.
  String? sam;
  await until('the members of the family on B', () async {
    final members = await repo.members();
    sam = members.where((m) => m.name == 'Sam').firstOrNull?.id;
    return sam != null;
  }, sync: () => syncOf(state));
  expect(await context.needsOwnMember(), isTrue);
  await repo.setOwnMember(sam);
  await say('joined, member Sam chosen');

  // The task of A, then B marks it done.
  final task = await take('task');
  await until(
    'the task of A, on B',
    () async => await openOf(repo, task) != null,
    sync: () => syncOf(state),
  );
  await put('b-sees-task', '1');
  final occurrence = (await openOf(repo, task))!.id;
  await repo.complete(occurrence);
  await syncOf(state);
  await put('b-done', '1');

  // The photo of A, with its bytes.
  final photoLine = (await take('photo')).split(' ');
  final photoId = photoLine[0];
  final expected = base64.decode(photoLine[1]);
  await until('the photo of A, on B, with its bytes', () async {
    final photo = await repo.photo(photoId);
    if (photo == null) return false;
    final file = repo.photoFile(photo);
    return file.existsSync() && _same(file.readAsBytesSync(), expected);
  }, sync: () => syncOf(state));
  await put('b-sees-photo', '1');

  // The background task: B goes to the background, A changes something,
  // the host forces the WorkManager job of B. No sync of the app from here:
  // what arrives is the background task's.
  await say(await host('background'));
  await put('b-in-background', '1');
  final later = await take('later-task');
  expect(await taskOf(repo, later), isNull, reason: 'not synced by the app');
  await say(await host('run-job'));
  await until(
    'the task of A, pulled by the background task of B',
    () async => await taskOf(repo, later) != null,
    timeout: const Duration(seconds: 90),
  );
  await put('b-background-pulled', '1');
  await say(await host('foreground'));

  // The wake-up push (docs/adr/0019): B registers with its UnifiedPush
  // distributor, the ntfy app on the ntfy server of the host; A writes; the
  // relay wakes B through ntfy, and the round of the wake-up brings the
  // task. No sync is called on B from here: only a wake-up can bring it
  // (the phone has no network, so the WorkManager job cannot run).
  // The job forced above may still be ending, as when a person opens the app
  // just after a background round: the first request of the registration
  // can be lost then (never seen by ntfy, CI of 2026-12-27), and the app
  // asks a second time (`pushRegisterAttempts`, unit-tested).
  push.armed = true;
  await state.refreshPush();
  expect(
    state.pushStatus.channel,
    PushChannel.unifiedPush,
    reason: 'registered with a UnifiedPush distributor',
  );
  await say(
    'registered for wake-ups with ${state.pushStatus.distributor} '
    '(distributors: ${state.pushStatus.distributors.join(', ')})',
  );
  // The ntfy app listens to the new topic from its foreground service,
  // which it starts when on screen (as a person opens it once), and only
  // with a network: the host turns Wi-Fi on for this step. The WorkManager
  // job of B ran by force a moment ago, and its next run is 15 minutes away:
  // what arrives in the next two minutes is the wake-up's, which B counts.
  await say(await host('ntfy'));
  expect(push.wakes, 0);
  await put('b-push-ready', '1');
  final woken = await take('wake-task');
  await until(
    'the task of A, brought by a wake-up through ntfy',
    () async => await taskOf(repo, woken) != null,
    timeout: const Duration(minutes: 2),
  );
  expect(push.wakes, greaterThan(0), reason: 'brought by a wake-up');
  await put('b-woken', '1');
  await say('woken through ntfy (${push.wakes}), the task pulled');
  await say(await host('offline'));

  // B leaves: its data stays, it is alone on this phone.
  await state.leaveFamily();
  expect(await repo.syncMode(), SyncMode.alone);
  expect(await repo.task(task), isNotNull, reason: 'the data stays');
  expect(
    (await repo.occurrence(occurrence))!.status,
    'done',
    reason: 'the data stays',
  );
  expect(await repo.task(later), isNotNull, reason: 'the data stays');
  await put('b-left', '1');
  await say('left the family, data kept');

  final afterLeave = await take('after-leave-task');
  final mine = await repo.createTask(
    state.current!.id,
    const TaskInput(title: 'Only on the second phone'),
  );
  await put('b-after-leave-task', mine);
  await take('a-checked');
  // What A made after B left never reaches B, whatever B does.
  await syncOf(state);
  await state.resumed();
  expect(
    await taskOf(repo, afterLeave),
    isNull,
    reason: 'nothing of A after B left',
  );
  await say('B received nothing of A after it left');
}

bool _same(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// A test run is one pass through the steps, with its state in memory: it
/// cannot resume. When Android relaunches the activity of the app, the engine
/// goes with it, starts again, and the test with it (CI of 2026-12-27: the
/// app had been started while Android was still handling its installation;
/// the overlay manager then gave the running app a new `ApplicationInfo`,
/// and Android relaunched its activity, at once or when the app came back to
/// the screen). tool/two_phones/run.py now starts the app only once the
/// broadcasts of the installation are delivered. A test that starts again
/// says so, rather than failing on a later step (`RelayRefused(not_found)`,
/// an invitation already claimed; a `NullPointerException` in
/// `Plugin.onMethodCall` of unifiedpush_android, a call of the first run
/// meeting a plugin already detached).
Future<void> _refuseRestart(String role) async {
  final (status, _) = await _call('GET', '/get/started-$role');
  await put('started-$role', '1');
  if (status != 200) return;
  throw StateError(
    'the app started a second time on phone $role during the test: Android '
    'relaunched its activity, which restarts the test from its first step. '
    'The host prints, after the run, the lines of the logcat of the phone '
    'that tell why (docs/two-phones-e2e.md).',
  );
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('two phones, one family, through the relay', (tester) async {
    // Real time: the relay, the other phone and the host are outside.
    await tester.runAsync(() async {
      final (_, role) = await _call('GET', '/role');
      final address = ServerAddress.parse(_relay).$1!;
      await say('role $role');
      try {
        await _refuseRestart(role);
        final push = role == 'b' ? ArmedPush() : null;
        final state = await openApp(
          role == 'a' ? 'Maple House' : 'Second home',
          push: push,
        );
        if (role == 'a') {
          await phoneA(state, address);
        } else {
          await phoneB(state, address, push!);
        }
        await _call('POST', '/done', 'pass');
      } on Object catch (e, stack) {
        await _call('POST', '/done', 'fail\n$e\n$stack');
        rethrow;
      }
    });
  }, timeout: const Timeout(Duration(minutes: 25)));
}
