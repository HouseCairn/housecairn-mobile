#!/usr/bin/env bash
# Starts two Android emulators of one AVD, phone A on port 5554 and phone B
# on port 5556 (adb serials emulator-5554 and emulator-5556), and waits
# until both have booted (docs/two-phones-e2e.md).
#
# Usage: tool/two_phones/emulators.sh <sdk directory> <work directory>
#
# <sdk directory> holds emulator/ and
# system-images/android-34/google_apis/x86_64/ (as
# .github/scripts/install-android-emulator.sh makes it, or an Android SDK
# with those packages); adb is taken from the PATH. The AVD is written by
# hand into <work directory>/avd (no avdmanager), the emulator logs go to
# <work directory>/emulator-<port>.log. Both instances run with -read-only,
# which lets one AVD run twice: each writes to a temporary copy.
set -euo pipefail

if [ "$#" -ne 2 ]; then
  echo "usage: emulators.sh <sdk directory> <work directory>" >&2
  exit 2
fi
sdk=$(cd "$1" && pwd)
work=$2
mkdir -p "$work/avd/hc.avd"
work=$(cd "$work" && pwd)
export ANDROID_SDK_ROOT="$sdk" ANDROID_HOME="$sdk" ANDROID_AVD_HOME="$work/avd"

cat > "$work/avd/hc.ini" <<EOF
avd.ini.encoding=UTF-8
path=$work/avd/hc.avd
target=android-34
EOF
cat > "$work/avd/hc.avd/config.ini" <<'EOF'
AvdId=hc
avd.ini.displayname=hc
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

echo "Memory and processors before the emulators:"
free -m
nproc

for port in 5554 5556; do
  "$sdk/emulator/emulator" -avd hc -port "$port" -read-only -no-window \
    -no-audio -no-boot-anim -no-snapshot -gpu swiftshader_indirect \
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
