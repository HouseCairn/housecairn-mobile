#!/usr/bin/env bash
# Tests of check-apk-features.sh on the badging of an APK (the output of
# `aapt2 dump badging`): an optional camera passes, a required one fails,
# whether a plugin declares it or the CAMERA permission implies it. No APK,
# no network.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
script="$here/check-apk-features.sh"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
fail=0

head_of_badging="package: name='app.housecairn.mobile' versionCode='1' versionName='0.7.0'
sdkVersion:'26'
uses-permission: name='android.permission.CAMERA'"

# $1 name of the case, $2 expected (pass|fail), $3 the feature lines
case_of() {
  printf '%s\n%s\n' "$head_of_badging" "$3" > "$work/badging.txt"
  if "$script" "$work/badging.txt" > "$work/out.txt" 2>&1; then got=pass; else got=fail; fi
  if [ "$got" = "$2" ]; then echo "ok   $1"; else echo "FAIL $1 (expected $2, got $got)"; cat "$work/out.txt"; fail=1; fi
}

# What the APK of 0.7.0 had: the plugin's declaration won the merge.
case_of "camera.any required by a plugin, camera implied by the permission" fail "feature-group: label=''
  uses-feature: name='android.hardware.camera.any'
  uses-feature: name='android.hardware.camera'
  uses-implied-feature: name='android.hardware.camera' reason='requested android.permission.CAMERA permission'
  uses-feature: name='android.hardware.faketouch'
  uses-implied-feature: name='android.hardware.faketouch' reason='default feature for all apps'"

# What the fixed manifest must give: both declared optional.
case_of "camera and camera.any optional" pass "uses-feature-not-required: name='android.hardware.camera.any'
uses-feature-not-required: name='android.hardware.camera'
feature-group: label=''
  uses-feature: name='android.hardware.faketouch'
  uses-implied-feature: name='android.hardware.faketouch' reason='default feature for all apps'"

case_of "camera.any optional, camera left to the permission" fail "uses-feature-not-required: name='android.hardware.camera.any'
feature-group: label=''
  uses-feature: name='android.hardware.camera'
  uses-implied-feature: name='android.hardware.camera' reason='requested android.permission.CAMERA permission'
  uses-feature: name='android.hardware.faketouch'
  uses-implied-feature: name='android.hardware.faketouch' reason='default feature for all apps'"

case_of "another required feature (a sensor)" fail "feature-group: label=''
  uses-feature: name='android.hardware.sensor.accelerometer'
  uses-feature: name='android.hardware.faketouch'
  uses-implied-feature: name='android.hardware.faketouch' reason='default feature for all apps'"

case_of "no feature at all" pass "feature-group: label=''"

# A file that is not a badging is refused, not passed.
echo "not a badging" > "$work/other.txt"
if "$script" "$work/other.txt" > /dev/null 2>&1; then echo "FAIL accepts a file that is no badging"; fail=1; else echo "ok   refuses a file that is no badging"; fi
if "$script" > /dev/null 2>&1; then echo "FAIL accepts no argument"; fail=1; else echo "ok   refuses no argument"; fi

# Several files: one failing is enough.
printf '%s\n%s\n' "$head_of_badging" "feature-group: label=''" > "$work/good.txt"
printf '%s\n%s\n' "$head_of_badging" "  uses-feature: name='android.hardware.camera.any'" > "$work/bad.txt"
if "$script" "$work/good.txt" "$work/bad.txt" > /dev/null 2>&1; then echo "FAIL passes when the second file fails"; fail=1; else echo "ok   fails when the second file fails"; fi
exit "$fail"
