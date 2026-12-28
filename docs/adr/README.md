# Architecture decision records

One file per decision: context, decision, consequences. A decision is changed by a new record
that says which one it amends. References `file:line` point to `src/housecairn/` of the web
repository at commit `a6953f3` (`main` on 2026-11-14); "web ADR nnnn" is a record of the web
repository (`docs/adr/` there).

| ADR | Decision | Status |
| --- | --- | --- |
| [0001](0001-flutter-stack-and-packages.md) | Flutter stack and packages | proposed, amended by 0016 |
| [0002](0002-local-storage-and-migrations.md) | Local storage and migrations | proposed |
| [0003](0003-sync-protocol.md) | Sync protocol: operation log, clock, merge rules | proposed, amended by 0008 and 0010 |
| [0004](0004-encryption-and-family-keys.md) | Encryption: device keys, family key, invitation, removal, recovery | proposed, amended by 0008 |
| [0005](0005-relay-server.md) | The relay: language, API, storage, authentication, quotas, push | proposed, amended by 0010 |
| [0006](0006-subscription.md) | Subscription: purchases checked by the relay | accepted, amended by 0008 |
| [0007](0007-license.md) | License: AGPL-3.0-only, with the NOTICE and CLA of the project | accepted |
| [0008](0008-several-homes-one-family-space.md) | Several homes in v1: one encrypted space per family | proposed |
| [0009](0009-early-testflight-builds.md) | TestFlight builds from `main`, from lot 1b on | proposed, amended by 0021 |
| [0010](0010-three-ways-to-use-the-app.md) | Three ways to use the app: alone, family sync through the relay, a Housecairn server | accepted |
| [0011](0011-design-from-the-web-app.md) | The look of the web application, adapted to the phone | proposed |
| [0012](0012-files-with-a-server.md) | Photos and files with a Housecairn server | proposed, amends 0010 |
| [0013](0013-more-files-with-a-server.md) | Attachments of tasks, photos of reports and labels with a server | proposed, extends 0012 |
| [0014](0014-qr-labels.md) | QR labels on the phone: the web's opaque code, a sheet made on the phone, a scanner of our own | proposed, amends 0001 and 0010 |
| [0015](0015-barcode-lookup.md) | Barcode lookup: the code alone to the open databases, asked first when the phone is alone | proposed, amends 0010 |
| [0016](0016-libsodium-binding.md) | libsodium through `sodium` 4.1.2+1, built from the source archive it carries | proposed, amends 0001 |
| [0017](0017-export-compliance.md) | Export compliance of the app's own cryptography | proposed, answers 0009 |
| [0018](0018-background-sync.md) | Sync with the family in the background, through `workmanager` | proposed, amends 0001 |
| [0019](0019-wake-up-push.md) | The wake-up push: UnifiedPush first, FCM otherwise, APNs on iOS | proposed, amends 0001 and 0018 |
| [0020](0020-app-lock.md) | The optional lock of the app (the system's biometrics or code), and the recovery code step | proposed, amends 0001 |
| [0021](0021-ios-release-from-a-version-tag.md) | The iOS release is built from a version tag, with provenance | proposed, amends 0009 |
| [0022](0022-navigation-bar-add-sheet-and-first-start.md) | A bar of To do, Home, "+", Stock and More, a sheet of additions, and the ways after the first home | proposed, amends 0010 and 0011 |
| [0023](0023-screens-of-the-validated-mock-up.md) | The screens follow the validated mock-up: state of the home, round Done, tiles, To buy | proposed, amends 0022 and 0011 |
| [0024](0024-screens-the-mock-up-does-not-draw.md) | The screens the mock-up does not draw follow its language: icons, labels, one fold of other actions | proposed, amends 0023 and 0011 |
| [0025](0025-the-last-screens-follow-the-mock-up.md) | The last screens follow the mock-up too: one main action and a fold, plain add links, two figures, the forms and the settings | proposed, amends 0024 |
