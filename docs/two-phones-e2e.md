# Two Android phones against the relay

`integration_test/two_phones_test.dart` checks that two installs of the app,
on two Android emulators, make one family through the real relay. The CI job
"Two Android phones against the relay (e2e)" of `.github/workflows/ci.yml`
runs it on every change to the app; it is not a required check yet.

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
4. B leaves the family: its data stays, it is alone on the phone. A makes a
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

## Run it locally

You need an x86_64 Linux host with KVM (about 6 GB of free memory for the
two emulators), Docker, adb on the `PATH`, and Flutter 3.47.9. On Ubuntu the
emulator also needs `libpulse0`, `libgl1` and `libnss3` (and a few X
libraries: the list is in the step "System libraries the emulator loads" of
the job).

```sh
# The relay, pinned as in CI (HC_RELAY_IMAGE of the job), on port 8000.
docker run --detach --rm --name relay --publish 127.0.0.1:8000:8000 \
  --env RELAY_REQUESTS_PER_HOUR=100000 \
  --env RELAY_ANONYMOUS_REQUESTS_PER_HOUR=100000 \
  ghcr.io/housecairn/housecairn-relay:sha-8c57a95@sha256:dec69f6380d4f5a418f4c1d15c59487c0ae7af44e89d8e4bb8fcbba95a26c705

# The emulator and the Android 14 image, pinned and checked, in a small SDK.
.github/scripts/install-android-emulator.sh ~/.cache/two-phones ~/two-phones-sdk

# The test APK, then the two emulators (serials emulator-5554 and -5556).
flutter build apk --debug --target integration_test/two_phones_test.dart
tool/two_phones/emulators.sh ~/two-phones-sdk ~/two-phones-emulators

# The test; logcat of each phone in two-phones-logs/.
python3 tool/two_phones/run.py --apk build/app/outputs/flutter-apk/app-debug.apk
```

An Android SDK that already has `emulator` and
`system-images;android-34;google_apis;x86_64` can be given to
`emulators.sh` instead. Other serials: `--serial-a`, `--serial-b`. The
script uninstalls the app from both emulators first: the test starts from an
empty phone.

Stop the emulators with `adb -s emulator-5554 emu kill` (and 5556), the relay
with `docker stop relay`.
