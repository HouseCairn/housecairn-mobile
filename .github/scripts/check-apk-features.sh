#!/usr/bin/env bash
# Fails when the APK requires a hardware or software feature of the device:
# Google Play hides an app from every device that lacks a feature the app
# requires, and the camera, for one, is an option here (the scan of a QR
# label is one way in among others).
#
# The check reads the output of `aapt2 dump badging <apk>`, which is the
# merged manifest of the APK, with the plugins' declarations in it: a
# plugin can require a feature that the main manifest declares optional
# (`camera_android_camerax` did, `android.hardware.camera.any`).
#
#   check-apk-features.sh <badging file>...
#
# A feature is required when badging lists it as `uses-feature:` (an
# optional one is `uses-feature-not-required:`). The only ones allowed are
# the features aapt2 adds to every app by default (`uses-implied-feature`
# with the reason "default feature for all apps", a touch screen or its
# emulation): a feature implied by a permission is not allowed, it has to be
# declared optional in the main manifest. Tests: test-check-apk-features.sh.
set -euo pipefail

if [ "$#" -lt 1 ]; then
  echo "usage: check-apk-features.sh <badging file>..." >&2
  exit 2
fi

status=0
for file in "$@"; do
  [ -r "$file" ] || { echo "::error::$file: cannot be read"; exit 2; }
  required=$(sed -n "s/^[[:space:]]*uses-feature: name='\([^']*\)'.*/\1/p" "$file" | sort -u)
  default=$(sed -n "s/^[[:space:]]*uses-implied-feature: name='\([^']*\)' reason='default feature for all apps'.*/\1/p" "$file" | sort -u)
  # A badging without any line of the manifest is not a badging: refuse it
  # rather than pass an empty list.
  if ! grep -q "^package: name=" "$file"; then
    echo "::error::$file: not the output of aapt2 dump badging"
    exit 2
  fi
  bad=""
  while IFS= read -r name; do
    [ -n "$name" ] || continue
    if ! grep -qxF "$name" <<<"$default"; then
      bad="$bad $name"
    fi
  done <<<"$required"
  if [ -n "$bad" ]; then
    for name in $bad; do
      echo "::error::$file: the APK requires the feature $name; declare it optional in android/app/src/main/AndroidManifest.xml (android:required=\"false\", with tools:replace when a plugin declares it)"
    done
    status=1
  else
    echo "$file: no required feature (optional: $(sed -n "s/^[[:space:]]*uses-feature-not-required: name='\([^']*\)'.*/\1/p" "$file" | sort -u | paste -sd' ' -))"
  fi
done
exit $status
