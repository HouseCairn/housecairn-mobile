# 0009. TestFlight builds from `main`, from lot 1b on

- Status: proposed. Early TestFlight builds are the maintainer's decision of 2026-11-14; the
  way they are built and uploaded is the choice this record proposes.
- Date: 2026-11-14
- Amended by [ADR 0021](0021-ios-release-from-a-version-tag.md) (lot 9): the steps of the
  `TestFlight upload` job moved, with the same build and signing, to the reusable workflow
  `.github/workflows/ios-sign.yml`, which `ios-release.yml` also calls for the build of a
  version tag. The build number of TestFlight stays the run number of `ios-testflight.yml`.

## Context

The plan put TestFlight in lot 8, after sync, encryption, the relay and the subscription. The
maintainer wants the app on iPhones much earlier: **internal and external TestFlight builds
from `main` once the maintainer enables it**, so that every merged lot, from the first usable
screens of lot 2, can be tried on a phone without Xcode. Lot 8 keeps the wider beta.

Constraints of the project that apply: no third-party action in CI, every action pinned to a
full commit SHA, `GITHUB_TOKEN` read only, zizmor clean
([ADR 0001](0001-flutter-stack-and-packages.md), lot 1); no account identifier is committed to
this public repository; a pull request never reaches a secret.

## Decision

**A separate lot, 1b**, between lots 1 and 2: it touches only CI, ships no app code, and is
reviewed as supply chain work, while lot 2 is already the largest lot of the plan. Merged before
lot 2 or alongside it, it puts lot 2's screens in a TestFlight build as soon as lot 2 is merged.

**One workflow, `.github/workflows/ios-testflight.yml`, two jobs**:

- `TestFlight plan`, on every event (pull request, merge queue, push to `main`, manual run):
  checks the committed export options (`.github/scripts/check_testflight_config.py`) and writes
  in the run summary whether the run uploads and why not. It reads no secret.
- `TestFlight upload`, only on `main` (push or manual run) and only when the repository
  variable `TESTFLIGHT_UPLOAD` is `true`. Until then it is **skipped**, not failed. It is the
  only job that enters the `testflight` environment. The gate is a variable rather than the
  presence of the secrets because a job cannot test an environment's secrets without entering
  it, and GitHub creates an environment that a job references and that does not exist: gating
  on the secrets would create an unprotected environment on the first push. Once enabled, a
  missing secret fails the job, so that a run never silently ships nothing.

Neither job is a required check of `main`.

**Signing by cloud signing, authenticated by an App Store Connect API key**: the archive is
built unsigned (`CODE_SIGNING_ALLOWED=NO`), then `xcodebuild -exportArchive` signs it with a
cloud-managed distribution certificate and uploads it, with `-allowProvisioningUpdates`,
`-authenticationKeyPath`, `-authenticationKeyID` and `-authenticationKeyIssuerID`. No
certificate, profile or keychain is stored as a secret or created on the runner. Archiving
with automatic signing instead would make Xcode create a new development certificate on each
fresh runner, whose private key is lost with the runner, until the account's limit stops every
build.

**Secrets**, in the `testflight` environment only: `ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY_P8`
(the text of the `.p8` file) and `APPLE_TEAM_ID`. The key is written with `umask 077` and mode
600 under `$RUNNER_TEMP`, removed by a `trap` at the end of its step and by a final step that
runs whatever happened; it is never printed. The team identifier is added to a copy of
`ios/ExportOptions-testflight.plist` at run time; the committed file holds none.

**Upload**: `destination` `upload` in the export options, so that `xcodebuild` signs and
uploads in one command, with the same key. Apple lists Xcode, `altool`, Transporter and the
App Store Connect API as the ways to upload a build
([Upload builds](https://developer.apple.com/help/app-store-connect/manage-builds/upload-builds),
read on 2026-11-14). `altool --upload-app`, the command most CI examples use, is marked
deprecated by Apple in favour of `--upload-package`
([Using altool](https://help.apple.com/asc/appsaltool/en.lproj/static.html)), which also needs
the numeric Apple ID of the app as one more value. The export with an API key is the flow shown
by Apple for automated distribution
([Distribute apps in Xcode with cloud signing, WWDC21](https://developer.apple.com/videos/play/wwdc2021/10204/)).
No gem and no other tool is installed.

**Xcode 27** (amended on 2026-12-25; first Xcode 26 on `macos-26`): from April 2027 App Store
Connect takes only iOS builds made with the iOS 27 SDK, included in Xcode 27 or later; the
build of 2026-12-25, made with the iOS 26.5 SDK, was accepted with the warning ITMS-90725
that says so. The job runs on GitHub's `xcode-27` image (macOS 27, arm64) and selects
`/Applications/Xcode_27.2.app` by its path, the newest stable Xcode of the image
([image README](https://github.com/actions/runner-images/blob/main/images/macos/xcode-27-arm64-Readme.md),
read on 2026-12-25), then checks that the major version is 27 or later and that the archive
was built with an `iphoneos27` SDK or later (`DTSDKName`). The unsigned iOS build of CI uses
the same image and the same Xcode. The deployment target stays iOS 15.0, within the range of
Xcode 27 (iOS 15 to 27).

**Build number** = `github.run_number` of this workflow, given to
`flutter build ios --config-only --no-codesign --build-number` (the runner has no signing
certificate, and without `--no-codesign` Flutter looks for one before writing the project
configuration); the job checks it in the archive, with the
bundle id `app.housecairn.mobile`. The version name is the one of `pubspec.yaml`. The run number
is counted per workflow file: renaming or recreating `ios-testflight.yml` restarts it at 1,
below the builds already sent for the same version, and App Store Connect then refuses the
upload. The file is therefore not renamed; if it ever must be, the build number gets an offset
first.

**Export compliance**: `ITSAppUsesNonExemptEncryption` is `true` in `Info.plist` since lot 5a,
which embeds libsodium; it was `false` until then, when no data left the phone and the stored
data was encrypted by the system ([ADR 0002](0002-local-storage-and-migrations.md)). The
maintainer files the French declaration for the supply of a means of cryptology (ANSSI). Once the
attestation is received it is uploaded to App Store Connect and `ITSEncryptionExportComplianceCode`
is added to `Info.plist` (done, [ADR 0017](0017-export-compliance.md)); until then App Store
Connect asked for the compliance information on each uploaded build
([ITSAppUsesNonExemptEncryption](https://developer.apple.com/documentation/bundleresources/information-property-list/itsappusesnonexemptencryption),
[Provide export compliance information for beta builds](https://developer.apple.com/help/app-store-connect/test-a-beta-version/provide-export-compliance-information-for-beta-builds)).

**What a TestFlight build contains**: the build of a commit of `main`, with the app's data on the phone
only. Before lot 6 there is no relay, and the app makes no network call. A TestFlight build
never points at a hosted relay before lot 8 puts one in production.

**The hosted relay as default** (lot 8): the upload builds with
`--dart-define=HC_HOSTED_RELAY=<address>` (`lib/version.dart`), so that "Family sync" uses the
hosted relay ([ADR 0006](0006-subscription.md)), the only one: no screen shows its address or
lets the person change it. The address comes from the **repository
variable** `HC_HOSTED_RELAY` (Settings, Secrets and variables, Actions, Variables), never from a
file of the repository: a public address such as `https://relay.example.com`, with `https://`, an
optional port, no path (not even a trailing `/`), no space. It is a variable rather than a secret
because it is in every build, where anyone can read it. `.github/scripts/check-hosted-relay.sh`
checks it, with its tests in CI. When a run uploads, the plan job fails on an empty or malformed
value, before any macOS minute: no build is distributed without a default relay. The upload job
checks it again, then checks that `ios/Flutter/Generated.xcconfig` carries it in `DART_DEFINES`
before archiving. When a run does not upload, a malformed value is only a warning. Pull request
builds, the CI builds (Android APKs, unsigned iOS build) and the tests carry no address: there
Family sync says it is not available in this build.

**Variables and secrets of an upload**, all set by the maintainer:

| Name | Kind | Where | Value |
| --- | --- | --- | --- |
| `TESTFLIGHT_UPLOAD` | variable | repository | `true` to upload from `main` |
| `HC_HOSTED_RELAY` | variable | repository | `https://relay.example.com` (the hosted relay) |
| `ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY_P8`, `APPLE_TEAM_ID` | secrets | `testflight` environment | App Store Connect API key and team |

## Consequences

- Every merge on `main` costs one macOS run once uploads are enabled; pull requests cost one
  short Linux job.
- A build is a pre-release: the database is migrated by the tested migrations of
  [ADR 0002](0002-local-storage-and-migrations.md), but the data of a pre-release build may be
  lost before 1.0.
- TestFlight builds expire after 90 days.
- Cloud signing needs an API key with a broad role. It lives only in the environment of the
  upload job, which runs only on `main`; its exposure is the main risk of this lot.
- A rerun of an upload that already reached App Store Connect is refused for its duplicate build
  number; a new run gets a new number.
- The unsigned iOS build of lot 1 ran on `macos-15` with that image's default Xcode, the upload
  on Xcode 26: a change that built there could still fail here. Lot 6e4 aligned the two
  ([ADR 0018](0018-background-sync.md)); both now run on `xcode-27` with Xcode 27.2.
- An unsigned archive carries no entitlements. When a lot adds one (push notifications, lot 6),
  the job embeds the entitlements file before the export.
- None of this is exercised before the first enabled run: the plan job runs on every pull
  request, the upload job has never run.
