#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-only
"""Runs integration_test/two_phones_test.dart on two Android phones.

docs/two-phones-e2e.md says how to run it. The test APK, built once with
``flutter build apk --debug --target integration_test/two_phones_test.dart``,
is installed on both phones and started on each; this script, on the host:

- maps, by ``adb reverse``, port 8000 of each phone to the relay on the
  host, and port 8765 of phone A to host port 8765, of phone B to host port
  8766: the rendezvous of the two phones, where each learns its role from
  the port its requests arrive on;
- turns off the network of both phones (Wi-Fi and mobile data): the relay
  and the rendezvous go through adb, and the WorkManager job of the family
  sync, which waits for a network, never runs by itself; it runs only when
  this script forces it (``cmd jobscheduler run -f``), so the test knows
  that what arrived came from that job;
- serves the rendezvous: ``GET /role``, ``POST /put/<key>``,
  ``GET /get/<key>``, ``POST /log``, ``POST /done``, and for phone B
  ``POST /host/background`` (the Home key), ``POST /host/run-job`` (the
  WorkManager job forced), ``POST /host/foreground``;
- with ``--ntfy-apk``, installs the ntfy app on phone B as its UnifiedPush
  distributor (``adb root`` to set its server), its server being the ntfy
  container of the host on port 8080, reached by ``adb reverse``: the
  wake-up of B through the relay and ntfy (docs/two-phones-e2e.md);
- waits for both phones to say ``pass`` or ``fail``, keeps their logcat,
  and exits 0 only when both passed.

Python standard library only.
"""

from __future__ import annotations

import argparse
import http.server
import re
import subprocess
import sys
import threading
import time
from pathlib import Path

PACKAGE = "app.housecairn.mobile"
ACTIVITY = f"{PACKAGE}/.MainActivity"
PORTS = {"a": 8765, "b": 8766}
PHONE_PORT = 8765
RELAY_PORT = 8000
# The ntfy server of the host, phone B's UnifiedPush distributor
# (--ntfy-apk, docs/two-phones-e2e.md).
NTFY_PORT = 8080
NTFY_PACKAGE = "io.heckel.ntfy"
NTFY_LAUNCH = ("shell", "monkey", "-p", NTFY_PACKAGE, "-c", "android.intent.category.LAUNCHER", "1")

# A WorkManager job of this package in `dumpsys jobscheduler`. WorkManager
# schedules in its own job namespace, which the line shows and which
# `cmd jobscheduler run` needs (`-n`), e.g.
# "JOB androidx.work.systemjobscheduler:u0a192/0: 15c734b
# @androidx.work.systemjobscheduler@app.housecairn.mobile/androidx.work.impl...".
# Without a namespace: "JOB #u0a190/3: 1b6a1f8 app.housecairn.mobile/...".
JOB = re.compile(
    r"JOB (?:#|(?P<ns>[\w.]+):)u\d+a\d+/(?P<id>\d+): .*?"
    + re.escape(PACKAGE)
    + r"/androidx\.work\."
)


def adb(serial: str, *args: str, check: bool = True, timeout: int = 120) -> str:
    done = subprocess.run(
        ["adb", "-s", serial, *args],
        capture_output=True,
        text=True,
        timeout=timeout,
    )
    out = (done.stdout + done.stderr).strip()
    if check and done.returncode != 0:
        raise RuntimeError(f"adb {' '.join(args)}: {done.returncode}\n{out}")
    return out


def ntfy_preferences(base_url: str) -> str:
    """The shared preferences of the ntfy app with [base_url] as its server
    (``Repository.SHARED_PREFS_DEFAULT_BASE_URL`` of ntfy-android): the
    server it registers UnifiedPush apps on."""
    return (
        "<?xml version='1.0' encoding='utf-8' standalone='yes' ?>\n"
        "<map>\n"
        f'    <string name="DefaultBaseURL">{base_url}</string>\n'
        "</map>\n"
    )


def adb_root(serial: str, attempts: int = 10, rooted_within: int = 30) -> None:
    """Restarts adbd as root on [serial] and waits for it to answer as root.

    ``adb root`` restarts adbd: the connection of the command can be closed by
    that very restart (``adb: unable to connect for root: closed``, seen in
    the CI on a booted emulator), and the device is offline for a moment
    after it. Neither is an error: ask again, wait for the device, and go on
    only when a shell on it is uid 0."""
    last = ""
    for attempt in range(1, attempts + 1):
        last = adb(serial, "root", check=False)
        print(f"adb root (try {attempt}): {last}", flush=True)
        try:
            adb(serial, "wait-for-device")
        except (RuntimeError, subprocess.TimeoutExpired) as e:
            last = f"{last}; wait-for-device: {type(e).__name__}"
            continue
        for _ in range(rooted_within):
            try:
                if adb(serial, "shell", "id", "-u", check=False).strip() == "0":
                    return
            except subprocess.TimeoutExpired:
                pass
            time.sleep(1)
        # Not root after the wait: ask again.
    raise RuntimeError(f"adb root: no root shell on {serial} after {attempts} tries; last answer: {last}")


def setup_ntfy(serial: str, apk: Path) -> None:
    """Installs the ntfy app on [serial] and makes the ntfy server of the host
    its server, through ``adb reverse`` (the phone has no network): the
    endpoints it gives are ``http://127.0.0.1:8080/up...?up=1``, the origin
    the relay is started with (``RELAY_TEST_PUSH_ORIGINS``)."""
    adb_root(serial)
    adb(serial, "uninstall", NTFY_PACKAGE, check=False)
    print(adb(serial, "install", "-r", str(apk)), flush=True)
    adb(serial, "shell", "pm", "grant", NTFY_PACKAGE, "android.permission.POST_NOTIFICATIONS", check=False)
    # Out of the battery optimisations, as ntfy asks its users: its foreground
    # service may then start from the background, when an app registers.
    adb(serial, "shell", "dumpsys", "deviceidle", "whitelist", f"+{NTFY_PACKAGE}", check=False)
    adb(serial, "shell", "cmd", "appops", "set", NTFY_PACKAGE, "RUN_ANY_IN_BACKGROUND", "allow", check=False)
    launch = NTFY_LAUNCH
    # A first start makes its data directory; the preferences are written
    # with the app stopped, then it starts again (an app stopped by force
    # receives no broadcast, the registration of a UnifiedPush app included).
    adb(serial, *launch)
    time.sleep(5)
    adb(serial, "shell", "am", "force-stop", NTFY_PACKAGE)
    data = f"/data/data/{NTFY_PACKAGE}"
    owner = adb(serial, "shell", "stat", "-c", "%u:%g", data).strip()
    prefs = f"{data}/shared_prefs/MainPreferences.xml"
    local = Path(subprocess.run(["mktemp"], capture_output=True, text=True, check=True).stdout.strip())
    local.write_text(ntfy_preferences(f"http://127.0.0.1:{NTFY_PORT}"))
    adb(serial, "shell", "mkdir", "-p", f"{data}/shared_prefs")
    adb(serial, "push", str(local), prefs)
    local.unlink()
    adb(serial, "shell", "chown", "-R", owner, f"{data}/shared_prefs")
    adb(serial, "shell", "chmod", "660", prefs)
    adb(serial, "shell", "restorecon", "-R", f"{data}/shared_prefs", check=False)
    print("ntfy preferences: " + adb(serial, "shell", "cat", prefs).replace("\n", " "), flush=True)
    adb(serial, *launch)
    time.sleep(3)
    adb(serial, "shell", "input", "keyevent", "KEYCODE_HOME")


def wait_for_install_broadcasts(serial: str, within: int = 300) -> str:
    """Waits until Android has delivered the broadcasts enqueued so far on
    [serial], ``PACKAGE_ADDED`` of the app just installed among them, and says
    how long it took.

    The overlay manager of Android takes ``PACKAGE_ADDED`` of a new app to set
    the overlay paths of that app (``OverlayManagerServiceImpl.onPackageAdded``:
    "Always update the overlays of newly added packages"). When the app already
    runs, its process then gets a new ``ApplicationInfo`` and its activity is
    relaunched (an asset paths change, which no app can declare it handles):
    at once, or when it comes back to the screen. Its Flutter engine goes with
    it, and the test starts again from its first step. On the emulators of the
    CI, busy after their boot, that broadcast was delivered about 20 to 40 s
    after ``adb install`` had said ``Success`` (docs/two-phones-e2e.md).

    ``pm install`` returns before the package manager has handed the broadcast
    to the activity manager, so this runs after both installs and the set-up of
    the phones, seconds later, just before the app is started."""
    started = time.monotonic()
    try:
        out = adb(serial, "shell", "am", "wait-for-broadcast-barrier", check=False, timeout=within)
    except subprocess.TimeoutExpired:
        return f"broadcasts of the install NOT all delivered after {within}s (the app may be relaunched)"
    elapsed = time.monotonic() - started
    if "Unknown command" in out or "Error" in out:
        return f"am wait-for-broadcast-barrier failed: {out.splitlines()[-1] if out else ''}"
    return f"broadcasts of the install delivered after {elapsed:.1f}s"


# What tells, in the logcat of a phone, why the app started a second time.
STARTED = re.compile(r"flutter \( *(?P<pid>\d+)\): two-phones: role [ab]")


def restart_evidence(logcat: str) -> list[str]:
    """The lines of [logcat] that say why the test started more than once: the
    process of the app getting a new ``ApplicationInfo`` (``ClassLoader
    referenced unknown path``, written when the paths of the app are loaded
    again), ``PACKAGE_ADDED`` of the app still being delivered after the app
    started, and each start of the test. Empty when the test started once."""
    starts = list(STARTED.finditer(logcat))
    if len(starts) < 2:
        return []
    pid = starts[0]["pid"]
    process = re.search(rf"Start proc {pid}:{re.escape(PACKAGE)}", logcat)
    after = logcat[process.start():] if process else logcat
    keep = re.compile(
        rf"\( *{pid}\): ClassLoader referenced unknown path"
        rf"|onPackageAdded: {re.escape(PACKAGE)}"
        rf"|{re.escape(PACKAGE)} is not installed"
        r"|two-phones: role [ab]"
        rf"|UnifiedPush\.Plugin\( *{pid}\): onDetachedFromEngine"
    )
    return [line for line in after.splitlines() if keep.search(line)]


def workmanager_jobs(text: str) -> list[tuple[str | None, str]]:
    """The (namespace, id) of the WorkManager jobs of the app in `dumpsys jobscheduler`."""
    found = {(m["ns"], m["id"]) for m in JOB.finditer(text)}
    return sorted(found, key=lambda j: (j[0] or "", int(j[1])))


class Rendezvous:
    def __init__(self, serials: dict[str, str]) -> None:
        self.serials = serials
        self.values: dict[str, str] = {}
        self.done: dict[str, str] = {}
        self.lock = threading.Lock()

    def host(self, role: str, action: str) -> str:
        serial = self.serials[role]
        if action == "background":
            adb(serial, "shell", "input", "keyevent", "KEYCODE_HOME")
            time.sleep(2)
            top = adb(serial, "shell", "dumpsys", "activity", "activities", check=False)
            resumed = [l.strip() for l in top.splitlines() if "ResumedActivity" in l]
            return "host: Home key on phone " + role + "; " + "; ".join(resumed[:2])
        if action == "run-job":
            dump = adb(serial, "shell", "dumpsys", "jobscheduler")
            jobs = workmanager_jobs(dump)
            if not jobs:
                mine = [l.strip()[:200] for l in dump.splitlines() if "housecairn" in l]
                raise RuntimeError(
                    "no WorkManager job of the app in dumpsys jobscheduler; "
                    f"{len(dump)} bytes, lines of the app: " + " | ".join(mine[:12])
                )
            lines = []
            for namespace, job in jobs:
                command = ["shell", "cmd", "jobscheduler", "run", "-f"]
                if namespace:
                    command += ["-n", namespace]
                out = adb(serial, *command, PACKAGE, job)
                lines.append(f"job {namespace or '-'}/{job}: {out}")
            return "host: forced " + "; ".join(lines)
        if action == "foreground":
            adb(serial, "shell", "am", "start", "-n", ACTIVITY)
            return "host: app of phone " + role + " back on screen"
        if action == "ntfy":
            # The ntfy app subscribes to a new UnifiedPush topic from its
            # foreground service, which Android lets it start from the
            # foreground: it is brought to the screen, then the app back.
            # ntfy connects only when Android says there is a network: Wi-Fi
            # on for this step (its server is still reached through `adb
            # reverse`); `POST /host/offline` turns it off again.
            adb(serial, "shell", "svc", "wifi", "enable")
            adb(serial, *NTFY_LAUNCH)
            service = ""
            for _ in range(20):
                time.sleep(1)
                service = adb(serial, "shell", "dumpsys", "activity", "services", NTFY_PACKAGE, check=False)
                if "SubscriberService" in service:
                    break
            time.sleep(8)
            adb(serial, "shell", "am", "start", "-n", ACTIVITY)
            running = "SubscriberService" in service
            return f"host: ntfy brought to the screen on phone {role}, its subscriber service {'running' if running else 'NOT running'}; app back on screen"
        if action == "offline":
            adb(serial, "shell", "svc", "wifi", "disable")
            return f"host: Wi-Fi off on phone {role}"
        raise RuntimeError(f"unknown action {action}")


def handler_for(rendezvous: Rendezvous, role: str) -> type:
    class Handler(http.server.BaseHTTPRequestHandler):
        def _send(self, status: int, body: str = "") -> None:
            data = body.encode()
            self.send_response(status)
            self.send_header("Content-Type", "text/plain; charset=utf-8")
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            self.wfile.write(data)

        def _body(self) -> str:
            length = int(self.headers.get("Content-Length") or 0)
            return self.rfile.read(length).decode() if length else ""

        def do_GET(self) -> None:  # noqa: N802
            if self.path == "/role":
                self._send(200, role)
                return
            if self.path.startswith("/get/"):
                with rendezvous.lock:
                    value = rendezvous.values.get(self.path[5:])
                self._send(404) if value is None else self._send(200, value)
                return
            self._send(404)

        def do_POST(self) -> None:  # noqa: N802
            body = self._body()
            if self.path.startswith("/put/"):
                with rendezvous.lock:
                    rendezvous.values[self.path[5:]] = body
                self._send(200)
                return
            if self.path == "/log":
                print(f"[{time.strftime('%H:%M:%S')}] phone {role.upper()}: {body}", flush=True)
                self._send(200)
                return
            if self.path == "/done":
                with rendezvous.lock:
                    rendezvous.done[role] = body
                print(f"phone {role.upper()} done: {body}", flush=True)
                self._send(200)
                return
            if self.path.startswith("/host/"):
                try:
                    out = rendezvous.host(role, self.path[6:])
                except Exception as e:  # noqa: BLE001
                    print(f"host action {self.path[6:]} for phone {role.upper()} failed: {e}", flush=True)
                    self._send(500, str(e))
                    return
                print(out, flush=True)
                self._send(200, out)
                return
            self._send(404)

        def log_message(self, *_: object) -> None:
            pass

    return Handler


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--apk", required=True, type=Path)
    parser.add_argument("--serial-a", default="emulator-5554")
    parser.add_argument("--serial-b", default="emulator-5556")
    parser.add_argument("--logs", type=Path, default=Path("two-phones-logs"))
    parser.add_argument("--timeout", type=int, default=1500, help="seconds")
    parser.add_argument(
        "--ntfy-apk",
        type=Path,
        help="the ntfy app, installed on phone B as its UnifiedPush distributor, "
        f"on the ntfy server of the host (port {NTFY_PORT})",
    )
    args = parser.parse_args()
    serials = {"a": args.serial_a, "b": args.serial_b}
    args.logs.mkdir(parents=True, exist_ok=True)

    rendezvous = Rendezvous(serials)
    servers = []
    for role, port in PORTS.items():
        server = http.server.ThreadingHTTPServer(("127.0.0.1", port), handler_for(rendezvous, role))
        threading.Thread(target=server.serve_forever, daemon=True).start()
        servers.append(server)

    if args.ntfy_apk:
        # Before the reverses: `adb root` restarts adbd, which drops them.
        setup_ntfy(serials["b"], args.ntfy_apk)

    logcats = {}
    for role, serial in serials.items():
        adb(serial, "uninstall", PACKAGE, check=False)
        print(adb(serial, "install", "-r", "-t", str(args.apk)), flush=True)
        adb(serial, "reverse", "--remove-all", check=False)
        adb(serial, "reverse", f"tcp:{RELAY_PORT}", f"tcp:{RELAY_PORT}")
        adb(serial, "reverse", f"tcp:{PHONE_PORT}", f"tcp:{PORTS[role]}")
        if args.ntfy_apk and role == "b":
            adb(serial, "reverse", f"tcp:{NTFY_PORT}", f"tcp:{NTFY_PORT}")
        adb(serial, "shell", "svc", "wifi", "disable")
        adb(serial, "shell", "svc", "data", "disable")
        adb(serial, "logcat", "-c", check=False)
        logcats[role] = subprocess.Popen(
            ["adb", "-s", serial, "logcat", "-v", "time"],
            stdout=(args.logs / f"logcat-{role}.txt").open("w"),
            stderr=subprocess.STDOUT,
        )
    time.sleep(3)
    for role, serial in serials.items():
        network = adb(serial, "shell", "dumpsys", "connectivity", check=False)
        active = [l.strip() for l in network.splitlines() if l.strip().startswith("Active default network")]
        print(f"phone {role.upper()} ({serial}): {active[0] if active else 'no active default network line'}", flush=True)
    # The app is started only once Android has handled its installation:
    # started before, it is relaunched (wait_for_install_broadcasts).
    for role, serial in serials.items():
        print(f"phone {role.upper()}: {wait_for_install_broadcasts(serial)}", flush=True)

    started = time.monotonic()
    for role, serial in serials.items():
        print(adb(serial, "shell", "am", "start", "-W", "-n", ACTIVITY), flush=True)

    end = started + args.timeout
    while time.monotonic() < end:
        with rendezvous.lock:
            if len(rendezvous.done) == 2 or any(v.startswith("fail") for v in rendezvous.done.values()):
                break
        time.sleep(2)
    # The other phone may still be waiting for the one that failed.
    time.sleep(5)
    elapsed = time.monotonic() - started
    for process in logcats.values():
        process.terminate()
    for server in servers:
        server.shutdown()

    results = {role: rendezvous.done.get(role, "no result (timeout)") for role in serials}
    ok = all(v == "pass" for v in results.values())
    for role in serials:
        print(f"phone {role.upper()}: {(results[role].splitlines() or ['(empty)'])[0]}")
        logcat = (args.logs / f"logcat-{role}.txt").read_text(errors="replace")
        evidence = restart_evidence(logcat)
        if evidence:
            print(f"--- phone {role.upper()}: the test started more than once; why, in its logcat ---")
            print("\n".join(evidence[:40]))
        if results[role] != "pass":
            lines = logcat.splitlines()
            keep = [
                l
                for l in lines
                if re.search(r"flutter|WM-|WorkManager|AndroidRuntime|FATAL|NtfyUp|NtfySub|UnifiedPush", l)
            ]
            print(f"--- logcat of phone {role.upper()} (flutter, WorkManager, crashes; last 150 lines) ---")
            print("\n".join(keep[-150:]))
    print(f"Two phones: {'passed' if ok else 'FAILED'} in {elapsed:.0f}s")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
