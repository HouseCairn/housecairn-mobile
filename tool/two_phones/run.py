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


def adb(serial: str, *args: str, check: bool = True) -> str:
    done = subprocess.run(
        ["adb", "-s", serial, *args],
        capture_output=True,
        text=True,
        timeout=120,
    )
    out = (done.stdout + done.stderr).strip()
    if check and done.returncode != 0:
        raise RuntimeError(f"adb {' '.join(args)}: {done.returncode}\n{out}")
    return out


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
    args = parser.parse_args()
    serials = {"a": args.serial_a, "b": args.serial_b}
    args.logs.mkdir(parents=True, exist_ok=True)

    rendezvous = Rendezvous(serials)
    servers = []
    for role, port in PORTS.items():
        server = http.server.ThreadingHTTPServer(("127.0.0.1", port), handler_for(rendezvous, role))
        threading.Thread(target=server.serve_forever, daemon=True).start()
        servers.append(server)

    logcats = {}
    for role, serial in serials.items():
        adb(serial, "uninstall", PACKAGE, check=False)
        print(adb(serial, "install", "-r", "-t", str(args.apk)), flush=True)
        adb(serial, "reverse", "--remove-all", check=False)
        adb(serial, "reverse", f"tcp:{RELAY_PORT}", f"tcp:{RELAY_PORT}")
        adb(serial, "reverse", f"tcp:{PHONE_PORT}", f"tcp:{PORTS[role]}")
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
        if results[role] != "pass":
            lines = (args.logs / f"logcat-{role}.txt").read_text(errors="replace").splitlines()
            keep = [l for l in lines if re.search(r"flutter|WM-|WorkManager|AndroidRuntime|FATAL", l)]
            print(f"--- logcat of phone {role.upper()} (flutter, WorkManager, crashes; last 150 lines) ---")
            print("\n".join(keep[-150:]))
    print(f"Two phones: {'passed' if ok else 'FAILED'} in {elapsed:.0f}s")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
