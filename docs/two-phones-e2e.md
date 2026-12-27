# Two Android phones against the relay

`integration_test/two_phones_test.dart` checks that two installs of the app,
on two Android emulators, make one family through the real relay. The CI job
"Two Android phones against the relay (e2e)" of `.github/workflows/ci.yml`
runs it on every change to the app or to the test; it is not a required
check yet.

## What it plays

Phone A and phone B run the same test APK; each learns its role from the
host (below).

1. A starts the family (recovery code kept, then confirmed), adds the members
   Robin (its own) and Sam, makes an invitation. B reads the invitation,
   claims it and shows its six-digit code; A types it and admits B. B joins,
   then chooses Sam in "Who are you?".
2. A makes a task; B sees it. B marks it done; A sees it done by Sam. A adds
   a photo to a room; B gets it, with the same bytes.
3. B goes to the background (the Home key). A makes a task. The host forces
   the WorkManager job of the family sync on B
   (`adb shell cmd jobscheduler run -f -n <namespace> app.housecairn.mobile <job id>`; WorkManager schedules in its own job namespace, read from `dumpsys jobscheduler`); B
   gets the task without any sync of the app.
4. The wake-up push (ADR 0019): B registers with its UnifiedPush
   distributor, the ntfy app, whose server is a ntfy container of the host.
   A makes a task and syncs; the relay, in its test mode, wakes B through
   ntfy, and the round of the wake-up brings the task to B. No sync is called
   on B in this step, and its WorkManager job ran just before (next run 15
   minutes later): the task comes from the wake-up, which B counts.
5. B leaves the family: its data stays, it is alone on the phone. A makes a
   task, B makes one; for 20 seconds A syncs and never gets B's, and B never
   gets A's.

The phones drive the app through the calls its screens make (`AppState`,
`FamilyContext`, `FamilyDevice`, `JoiningPhone`), not by taps; the test checks
what reached each phone's database.

## How the host takes part

`tool/two_phones/run.py`, Python standard library only:

- `adb reverse` maps port 8000 of each phone to the relay on the host, and
  port 8765 of each phone to the rendezvous: host port 8765 for A, 8766 for
  B. The rendezvous tells a phone its role by the port, and passes the
  invitation and the code between the phones, as two people in one room
  would.
- The network of both phones (Wi-Fi and mobile data) is turned off: the relay
  and the rendezvous go through adb. The WorkManager job waits for a network,
  so it never runs by itself; it runs when the host forces it, and what B
  then gets came from that job. WorkManager runs a periodic job forced before
  its period only if it never ran: with a network, the first run would come
  at once and the forced one would do nothing.
- On a request of B, the host presses Home, forces the job, brings the app
  back.
- With `--ntfy-apk`, before the test: the ntfy app (its F-Droid release,
  pinned by SHA-256 in the job) is installed on B, and its server set to
  `http://127.0.0.1:8080` (with `adb root`, in its shared preferences), where
  `adb reverse` leads to the ntfy container of the host. The endpoints it
  gives are `http://127.0.0.1:8080/up...?up=1`. The relay shares the host's
  network, so that this address leads to the same ntfy, and runs in its test
  mode with `RELAY_TEST_MODE=true` and
  `RELAY_TEST_PUSH_ORIGINS=http://127.0.0.1:8080`, the one origin it then
  reaches over HTTP at a private address (the relay's `docs/unifiedpush.md`,
  "Test mode"), and with a VAPID key of the run. ntfy is taken out of the
  battery optimisations, and once B has registered, the host brings the ntfy
  app to the screen and back (`POST /host/ntfy`), as a person opens it once:
  it listens to a new topic from a foreground service, which Android does not
  let it start from the background. ntfy connects only when Android reports a
  network, so Wi-Fi is on for that step and off again after it
  (`POST /host/offline`); the WorkManager job of B ran by force just before
  and its next run is 15 minutes away, and B counts the wake-ups it gets.

`adb root` restarts adbd, so its own connection can be closed by the restart
(`unable to connect for root: closed`) and the device is offline for a moment
after it: `run.py` asks again, waits for the device, and goes on only when a
shell on it is uid 0 (`adb_root`; tests: `python3 tool/two_phones/test_run.py`).

The app is started only once Android has handled its installation:
`run.py` waits, on each phone, until the broadcasts enqueued so far are
delivered (`adb shell am wait-for-broadcast-barrier`), and prints how long it
took. See below for why.

## When the test fails on a restart of the app

A test run goes through its steps once, with its state in memory. When
Android relaunches the activity of the app, the Flutter engine goes with it,
starts again and runs the test again from its first step. A phone reports it
at once ("the app started a second time") instead of failing on a later step,
where it looked like a relay refusal (`RelayRefused(not_found)`, an invitation
already claimed) or a plugin error (a call of the first run met the plugin of
its destroyed engine). After the run, `run.py` prints the lines of that
phone's logcat that tell why.

The cause seen in CI (11 restarts in the logcats of the last 96 runs, 13 to
27 December 2026): the app had been started while Android was still
delivering `PACKAGE_ADDED` of its installation. On the emulators, busy after
their boot, that broadcast arrived about 20 to 40 seconds after `adb install`
said `Success`. The overlay manager of Android handles
`PACKAGE_ADDED` of a new app by setting its overlay paths
(`OverlayManagerServiceImpl.onPackageAdded`); the running app then gets a new
`ApplicationInfo` (`ClassLoader referenced unknown path` in its logcat), and
its activity is relaunched for a change of its asset paths, which no app can
declare it handles: at once, or when the app comes back to the screen (after
the Home key of step 3). In each of the 11 restarts the app had started before
that broadcast was delivered (`AppHibernationService` saying the app "is not
installed", or `onPackageAdded` after the start of its process), and its
process got a new `ApplicationInfo`; in none of the 181 single starts had
either happened. Waiting for the broadcasts before starting the app removes
that cause. A person who opens the app a few seconds after installing it, on
a busy phone, gets the same relaunch: the app starts again from its database.

## Run it locally

You need an x86_64 Linux host with KVM (about 6 GB of free memory for the
two emulators), Docker, adb on the `PATH`, and Flutter 3.47.9. On Ubuntu the
emulator also needs `libpulse0`, `libgl1` and `libnss3` (and a few X
libraries: the list is in the step "System libraries the emulator loads" of
the job).

```sh
# ntfy and the relay in its test mode, pinned as in CI (NTFY_IMAGE and
# HC_RELAY_IMAGE of the job): the commands are those of the step "Start ntfy
# and the relay in its test mode". The ntfy app: NTFY_APK_URL, checked
# against NTFY_APK_SHA256.

# The emulator and the Android 14 image, pinned and checked, in a small SDK.
.github/scripts/install-android-emulator.sh ~/.cache/two-phones ~/two-phones-sdk

# The test APK, then the two emulators (serials emulator-5554 and -5556).
flutter build apk --debug --flavor foss --target integration_test/two_phones_test.dart
tool/two_phones/emulators.sh ~/two-phones-sdk ~/two-phones-emulators

# The test; logcat of each phone in two-phones-logs/.
python3 tool/two_phones/run.py --apk build/app/outputs/flutter-apk/app-foss-debug.apk \
  --ntfy-apk ntfy.apk
```

An Android SDK that already has `emulator` and
`system-images;android-34;google_apis;x86_64` can be given to
`emulators.sh` instead. Other serials: `--serial-a`, `--serial-b`. The
script uninstalls the app from both emulators first: the test starts from an
empty phone.

Stop the emulators with `adb -s emulator-5554 emu kill` (and 5556), the relay
and ntfy with `docker rm --force relay ntfy`.
