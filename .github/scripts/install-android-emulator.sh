#!/usr/bin/env bash
# Installs the Android emulator and one system image from their official
# archives, pinned and checked, without a third-party action (the actions
# allowed in the organisation are GitHub's own and a few named ones) and
# without sdkmanager, which only installs the latest revision.
#
# Usage: .github/scripts/install-android-emulator.sh <archive directory> <sdk directory>
#
# The archives are downloaded into <archive directory> unless they are
# already there (restored by actions/cache), then checked against the SHA-256
# written below, on every run, cached or not. They are extracted into
# <sdk directory>, a small SDK of its own: emulator/, system-images/ and
# platform-tools/ (a link to the runner's, for adb).
#
# The archives, their SHA-1 and their sizes come from Google's repository
# manifests, read on 2026-12-02; the SHA-256 were computed on archives whose
# SHA-1 matched those manifests:
#   https://dl.google.com/android/repository/repository2-3.xml
#     (emulator 37.3.10, channel stable, linux x64)
#   https://dl.google.com/android/repository/sys-img/google_apis/sys-img2-3.xml
#     (system-images;android-34;google_apis;x86_64, revision 14)
# To update: change an archive and its checksums together, from those files,
# in one pull request.
set -euo pipefail

if [ "$#" -ne 2 ]; then
  echo "usage: install-android-emulator.sh <archive directory> <sdk directory>" >&2
  exit 2
fi
dir=$1
sdk=$2
mkdir -p "$dir" "$sdk"

BASE=https://dl.google.com/android/repository
EMULATOR_ARCHIVE=emulator-linux_x64-16970787.zip
EMULATOR_SHA256=a4405349d8a9c52136ab7861e5331dc40e85574bd91cb8889a298a2ff4c52e26
IMAGE_ARCHIVE=sys-img/google_apis/x86_64-34_r14.zip
IMAGE_SHA256=783a40134baf4f3012d4464fbe1571b1612a0dbd2e7a44d14bd8328923443833

fetch() {
  local file
  file="$dir/$(basename "$1")"
  if [ ! -f "$file" ]; then
    echo "Downloading $BASE/$1"
    curl --fail --silent --show-error --location --retry 4 --retry-all-errors \
      --proto '=https' --tlsv1.2 --output "$file.part" "$BASE/$1"
    mv "$file.part" "$file"
  else
    echo "Using the cached archive $file"
  fi
}

fetch "$EMULATOR_ARCHIVE"
fetch "$IMAGE_ARCHIVE"
{
  echo "$EMULATOR_SHA256  $(basename "$EMULATOR_ARCHIVE")"
  echo "$IMAGE_SHA256  $(basename "$IMAGE_ARCHIVE")"
} > "$dir/SHA256SUMS"
(cd "$dir" && sha256sum --check --strict SHA256SUMS)

rm -rf "$sdk/emulator" "$sdk/system-images"
unzip -q "$dir/$(basename "$EMULATOR_ARCHIVE")" -d "$sdk"
mkdir -p "$sdk/system-images/android-34/google_apis"
unzip -q "$dir/$(basename "$IMAGE_ARCHIVE")" -d "$sdk/system-images/android-34/google_apis"
# The emulator takes a directory as an SDK when it holds platforms/ or
# platform-tools/; adb is the runner's.
mkdir -p "$sdk/platforms"
if [ -n "${ANDROID_HOME:-}" ] && [ -d "$ANDROID_HOME/platform-tools" ]; then
  ln -sfn "$ANDROID_HOME/platform-tools" "$sdk/platform-tools"
fi
"$sdk/emulator/emulator" -version | head -n 1
grep -E '^(Pkg.Revision|AndroidVersion.ApiLevel|SystemImage.Abi)=' \
  "$sdk/system-images/android-34/google_apis/x86_64/source.properties"
