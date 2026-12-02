#!/usr/bin/env bash
# Starts two Android emulators of one AVD configuration, phone A on port 5554
# and phone B on port 5556 (adb serials emulator-5554 and emulator-5556), and
# waits until both have booted (docs/two-phones-e2e.md).
#
# Usage: tool/two_phones/emulators.sh <sdk directory> <work directory>
#
# <sdk directory> holds emulator/ and
# system-images/android-34/google_apis/x86_64/ (as
# .github/scripts/install-android-emulator.sh makes it, or an Android SDK
# with those packages); adb is taken from the PATH. The AVDs are written by
# hand into <work directory>/avd (no avdmanager), the emulator logs go to
# <work directory>/emulator-<port>.log.
#
# One configuration, two AVDs (hc-5554 and hc-5556) with the same
# config.ini: one AVD started twice with -read-only stops the second
# instance on a lock ("Failed to get \"write\" lock"), the two sharing the
# disk images of the AVD.
set -euo pipefail

if [ "$#" -ne 2 ]; then
  echo "usage: emulators.sh <sdk directory> <work directory>" >&2
  exit 2
fi
sdk=$(cd "$1" && pwd)
work=$2
mkdir -p "$work/avd"
work=$(cd "$work" && pwd)
export ANDROID_SDK_ROOT="$sdk" ANDROID_HOME="$sdk" ANDROID_AVD_HOME="$work/avd"
# adb of the SDK first, when it has one.
export PATH="$sdk/platform-tools:$PATH"
command -v adb >/dev/null || { echo "emulators.sh: no adb on the PATH nor in $sdk/platform-tools" >&2; exit 1; }

for port in 5554 5556; do
  mkdir -p "$work/avd/hc-$port.avd"
  cat > "$work/avd/hc-$port.ini" <<EOF
avd.ini.encoding=UTF-8
path=$work/avd/hc-$port.avd
target=android-34
EOF
  {
    echo "AvdId=hc-$port"
    echo "avd.ini.displayname=hc-$port"
    cat <<'EOF'
abi.type=x86_64
hw.cpu.arch=x86_64
hw.cpu.ncore=2
hw.ramSize=2048
vm.heapSize=256
disk.dataPartition.size=4G
image.sysdir.1=system-images/android-34/google_apis/x86_64/
tag.id=google_apis
tag.display=Google APIs
PlayStore.enabled=false
hw.keyboard=yes
hw.lcd.width=1080
hw.lcd.height=2340
hw.lcd.density=440
hw.gpu.enabled=yes
hw.gpu.mode=swiftshader_indirect
hw.audioInput=no
hw.audioOutput=no
hw.camera.back=none
hw.camera.front=none
fastboot.forceColdBoot=yes
EOF
  } > "$work/avd/hc-$port.avd/config.ini"
done

echo "Memory and processors before the emulators:"
free -m
nproc

# The adb server first: it makes the key of ~/.android/adbkey, which the
# emulators read at start. Started while the emulators boot, the key is not
# there yet and adb sees both as "offline".
adb kill-server >/dev/null 2>&1 || true
adb start-server
test -f "$HOME/.android/adbkey.pub"

for port in 5554 5556; do
  "$sdk/emulator/emulator" -avd "hc-$port" -port "$port" -no-window \
    -no-audio -no-boot-anim -no-snapshot -wipe-data -gpu swiftshader_indirect \
    -accel on -memory 2048 -cores 2 \
    > "$work/emulator-$port.log" 2>&1 &
  echo "$!" > "$work/emulator-$port.pid"
done

end=$((SECONDS + 600))
for port in 5554 5556; do
  serial="emulator-$port"
  until [ "$(adb -s "$serial" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = "1" ]; do
    if [ "$SECONDS" -ge "$end" ]; then
      echo "::error::$serial did not boot in 10 minutes"
      adb devices -l
      tail -n 50 "$work/emulator-$port.log"
      free -m
      exit 1
    fi
    if ! kill -0 "$(cat "$work/emulator-$port.pid")" 2>/dev/null; then
      echo "::error::the emulator of $serial stopped"
      tail -n 80 "$work/emulator-$port.log"
      free -m
      exit 1
    fi
    sleep 5
  done
  echo "$serial booted after ${SECONDS}s: $(adb -s "$serial" shell getprop ro.build.version.release | tr -d '\r') (API $(adb -s "$serial" shell getprop ro.build.version.sdk | tr -d '\r'))"
done
echo "Memory with both emulators up:"
free -m
