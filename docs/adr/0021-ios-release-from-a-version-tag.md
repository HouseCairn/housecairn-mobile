# 0021. The iOS release is built from a version tag, with provenance

- Status: proposed (lot 9), amends 0009
- Date: 2026-12-22

## Context

Lot 9 asks for signed release builds produced by CI from a tag, with provenance. Until now
only `.github/workflows/ios-testflight.yml` built and signed the app, for every merge on `main`
([ADR 0009](0009-early-testflight-builds.md)). The version submitted to Apple's review must be a
build that anyone can trace to a tag and a commit, made by the same steps as the TestFlight
builds that were tried on phones.

## Decision

**Which workflow publishes what**:

| Workflow | Trigger | Sends |
| --- | --- | --- |
| `ios-testflight.yml` | push to `main`, manual run on `main`, once `TESTFLIGHT_UPLOAD` is `true` | a TestFlight build, number = its run number |
| `ios-release.yml` | a pushed tag `vX.Y.Z`, nothing else | the build of that version to App Store Connect, its signed `.ipa` with a provenance attestation in the GitHub release of the tag |
| `ios-sign.yml` | called by the two above, never by itself | the build, the signing and the upload, shared |

**One build, two callers.** The steps that build and sign moved from `ios-testflight.yml` to the
reusable workflow `.github/workflows/ios-sign.yml` (`workflow_call`), with one more step that
checks its inputs: same
`testflight` environment and secrets, same `HC_HOSTED_RELAY` variable and `--dart-define`, same
Xcode, same unsigned archive signed at export by cloud signing. Its input `mode` only chooses
the export: `testflight` uploads with `xcodebuild` (`ios/ExportOptions-testflight.plist`, as
before); `release` writes the signed `.ipa` to disk (`ios/ExportOptions-release.plist`, which
`check_testflight_config.py` requires to differ by its `destination` only), checks its bundle
id, version, build number and signature, then uploads that same file with
`xcrun altool --upload-app` (the API key, as `xcodebuild` uses it). The file uploaded is the file
attested and attached to the release. Its job is still the only one that enters the
`testflight` environment.

**The callers pass the four secrets by name.** GitHub gives a called workflow only the secrets
its caller passes, even when the called job sets `environment`; a secret that is not passed
resolves to an empty string ("Reuse workflows", GitHub Docs: "The caller workflow must still
pass the secret"). Each caller therefore passes `ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY_P8`
and `APPLE_TEAM_ID` as `NAME: ${{ secrets.NAME }}`: they exist in the `testflight` environment
only, and the called job, which enters it, receives their values. Not `secrets: inherit`, which
would also hand any future repository or organization secret to that job. `ios-sign.yml`
declares the four under `on.workflow_call.secrets` with `required: true`, so GitHub refuses a
caller that forgets one, and `check_testflight_config.py` fails a pull request in which a caller
does not pass exactly these four or `ios-sign.yml` reads another secret. The first version of
this lot passed none, and every upload stopped at the step that checks the secrets.

**The tag is the version.** `ios-release.yml` runs on a pushed tag `v*.*.*` only. Its `plan`
job fails unless the tag is `v` followed by the version name of `pubspec.yaml` (`1.0.0` for
`version: 1.0.0+1`), the tagged commit is on `main`, the export options are as expected and
`HC_HOSTED_RELAY` is valid (`.github/scripts/release.py`, tests in
`.github/scripts/test_release.py`, run by CI).

**Build number** = `T.R.A`: `T` is the highest run number of `ios-testflight.yml`, read from the
API by the `plan` job (`actions: read`), `R` and `A` the run number and attempt of
`ios-release.yml`. The rule of ADR 0009 stays: every TestFlight build number is a run number of
`ios-testflight.yml`, so every build already sent is at most `T`, and the release, `T.R.A`, is
above it. The next TestFlight build, `T + 1` or more, is above the release, so TestFlight is
never refused for a lower number. `R` and `A` keep two releases, or two attempts of one, from
reusing a number. `CFBundleVersion` takes up to three period-separated integers; Flutter passes
such a value unchanged to `--build-number` for iOS.

**Provenance**: the `release` job downloads the `.ipa` kept by the build job for one day,
checks it against the SHA-256 the build job gave, and attests it with
`actions/attest-build-provenance` (SLSA build provenance, signed through Sigstore, stored by
GitHub). It then creates the release of the tag with `gh release create --verify-tag`, the
`.ipa` attached; the notes are the section `## X.Y.Z` of `CHANGELOG.md` when that file exists
(the job fails if it has no section for this version), otherwise the notes GitHub generates.
That job holds `contents: write`, `id-token: write` and `attestations: write`, and no secret of
the environment; the build job holds `contents: read`.

**Android is out of this lot**: the project has no Play signing key yet, so no Android build is
signed or published from a tag. The CI keeps building unsigned APKs. A later change adds an
Android release on the same tag, with the reproducible build that lot 9 also asks for.

## How to publish a version

1. The maintainer allows tags in the `testflight` environment once: Settings, Environments,
   `testflight`, Deployment branches and tags, add the tag rule `v*`. Until then GitHub refuses
   the build job of a tag (today the environment allows the branch `main` only).
2. `pubspec.yaml` on `main` carries the version name (`version: 1.0.0+1`); `CHANGELOG.md`, if
   the project keeps one, has its section `## 1.0.0`.
3. Push the tag of a commit of `main`: `git tag v1.0.0 <commit>` then
   `git push origin v1.0.0`.
4. `iOS release` builds, uploads, attests and publishes the release. In App Store Connect the
   build appears under version 1.0.0 with the number `T.R.A` shown in the run summary; the
   maintainer submits it for review there.

## How to verify a release

Download the `.ipa` from the release, then:

```sh
gh attestation verify housecairn-1.0.0-T.R.A.ipa \
  --repo HouseCairn/housecairn-mobile \
  --signer-workflow HouseCairn/housecairn-mobile/.github/workflows/ios-release.yml
```

It checks the Sigstore signature and that the file was built by `ios-release.yml` of this
repository; the attestation names the tag and the commit.

## Consequences

- Nothing of `ios-release.yml` or of the release mode of `ios-sign.yml` has run before the
  first tag: pull requests run only the plan of TestFlight, the script tests and the static
  checks (zizmor, actionlint). The first tag is its test; a failed run before the upload sends
  nothing, and a new run gets a new build number.
- `altool --upload-app` is marked deprecated by Apple in favour of `--upload-package`, which
  needs the numeric Apple ID of the app as one more value; Apple's page "Upload builds" still
  gives `--upload-app` (read on 2026-12-22). If Apple removes it, the release mode moves to
  `--upload-package` with that ID as a repository variable.
- The `.ipa` of the release is signed for App Store distribution: it does not install on a
  phone. It is there to be inspected and verified; people install the app from the App Store.
- The check names of the TestFlight upload change (`TestFlight upload / Signed build`); none is
  a required check of `main`.
- The tag of a commit that is not on `main`, or of another version than `pubspec.yaml`, fails the
  plan job before any macOS minute.
