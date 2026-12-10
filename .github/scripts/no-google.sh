#!/usr/bin/env bash
# The `foss` Android build holds no code of Google (docs/adr/0019-wake-up-push.md):
# neither Firebase nor Play services, not even through another library.
#
# Usage: .github/scripts/no-google.sh <foss APK> <play APK>
#
# Run from the root of the repository after both `flutter build apk --flavor`
# (the Gradle wrapper is there then). Three proofs, each failing the run:
#
# 1. the resolved runtime dependencies of `fossRelease` name no artifact of
#    `com.google.firebase`, `com.google.android.gms` nor Google Play Billing
#    (`com.android.billingclient`, which the subscription of
#    docs/adr/0006-subscription.md brings to `play` only);
# 2. the dex files of the foss APK name no class of those packages
#    (`Lcom/google/firebase/`, `Lcom/google/android/gms/`,
#    `Lcom/android/billingclient/`, as type descriptors are written in a dex
#    file);
# 3. no file of the foss APK is one those libraries leave (their
#    `*.properties`/`*.version` files under META-INF or the root, the
#    `google-services` values).
#
# The same searches on the play APK and its dependencies must find Firebase
# and Play Billing: a search that finds nothing anywhere proves nothing.
set -euo pipefail

if [ "$#" -ne 2 ]; then
  echo "usage: no-google.sh <foss APK> <play APK>" >&2
  exit 2
fi
foss=$1
play=$2
work=$(mktemp -d "${RUNNER_TEMP:-${TMPDIR:-/tmp}}/no-google.XXXXXX")
trap 'rm -rf "$work"' EXIT
summary=${GITHUB_STEP_SUMMARY:-/dev/null}

DEPS='com\.google\.(firebase|android\.gms)|com\.android\.billingclient'
# A class of those packages as a dex file writes it: Lcom/google/firebase/...;
DEX='Lcom/(google/(firebase|android/gms)|android/billingclient)/[A-Za-z0-9_/$]*'
FILES='(firebase|play-services|play_services|google-services|com\.google\.android\.gms)'

fail() {
  echo "::error::$*" >&2
  printf -- '- **FAIL: %s**\n' "$*" >>"$summary"
  exit 1
}

echo "### The foss APK holds no code of Google" >>"$summary"

# 1. Dependencies.
(cd android && ./gradlew --quiet :app:dependencies --configuration fossReleaseRuntimeClasspath) \
  >"$work/foss-deps.txt"
(cd android && ./gradlew --quiet :app:dependencies --configuration playReleaseRuntimeClasspath) \
  >"$work/play-deps.txt"
grep -q -- '--- ' "$work/foss-deps.txt" || fail "no dependency tree for fossReleaseRuntimeClasspath"
foss_deps=$(grep -c -E "$DEPS" "$work/foss-deps.txt" || true)
play_deps=$(grep -c -E "$DEPS" "$work/play-deps.txt" || true)
echo "dependency lines of Google: foss $foss_deps, play $play_deps"
if [ "$foss_deps" -ne 0 ]; then
  grep -E "$DEPS" "$work/foss-deps.txt" >&2
  fail "the foss dependencies name Firebase or Play services"
fi
[ "$play_deps" -gt 0 ] || fail "the search found no Firebase in the play dependencies"
grep -E 'firebase-messaging' "$work/play-deps.txt" | head -n 3
grep -q 'com\.android\.billingclient' "$work/play-deps.txt" || fail "the search found no Play Billing in the play dependencies"

# 2. Dex files, 3. files of the APK.
count() {
  local apk=$1 name=$2 dir="$work/$2"
  mkdir -p "$dir"
  unzip -q -o "$apk" 'classes*.dex' -d "$dir"
  ls "$dir"/classes*.dex >/dev/null || fail "no dex file in $apk"
  dex=$({ cat "$dir"/classes*.dex | grep -a -o -E "$DEX" || true; } | sort -u | wc -l)
  files=$(unzip -Z1 "$apk" | grep -c -E "$FILES" || true)
  echo "$name: $(find "$dir" -name 'classes*.dex' | wc -l) dex files, $dex classes of Google, $files files of Google"
  printf -v "${name}_dex" '%d' "$dex"
  printf -v "${name}_files" '%d' "$files"
}
foss_dex=0 foss_files=0 play_dex=0 play_files=0
count "$foss" foss
count "$play" play
if [ "$foss_dex" -ne 0 ]; then
  { cat "$work"/foss/classes*.dex | grep -a -o -E "$DEX" || true; } | sort -u | head -n 40 >&2
  fail "the foss dex files name classes of Firebase or Play services"
fi
if [ "$foss_files" -ne 0 ]; then
  unzip -Z1 "$foss" | grep -E "$FILES" >&2
  fail "the foss APK holds files of Firebase or Play services"
fi
[ "$play_dex" -gt 0 ] || fail "the search found no Firebase class in the play dex files"
grep -a -q 'Lcom/android/billingclient/' "$work"/play/classes*.dex || fail "the search found no Play Billing class in the play dex files"

{
  echo "- dependencies (fossReleaseRuntimeClasspath): 0 lines of \`com.google.firebase\`, \`com.google.android.gms\` or \`com.android.billingclient\` (play: $play_deps)"
  echo "- dex files of the foss APK: 0 classes of \`Lcom/google/firebase/\`, \`Lcom/google/android/gms/\` or \`Lcom/android/billingclient/\` (play: $play_dex)"
  echo "- files of the foss APK: 0 of Firebase or Play services (play: $play_files)"
} >>"$summary"
echo "PASS: the foss APK holds no code of Google (play: $play_deps dependency lines, $play_dex classes, $play_files files)"
