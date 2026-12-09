# 0017. Export compliance of the app's own cryptography

- Status: proposed. The value of `ITSAppUsesNonExemptEncryption` and the declarations are the
  maintainer's decision; this record gives the analysis.
- Date: 2026-11-30

## Context

[ADR 0009](0009-early-testflight-builds.md) set `ITSAppUsesNonExemptEncryption` to `false`
because the app had no cryptography of its own, and asked to revisit it before lot 5 is merged.
Lot 5a linked libsodium ([ADR 0016](0016-libsodium-binding.md)) and the byte formats; lot 5b
adds the membership log, the invitation, removal and rotation, and the recovery code, still
wired to no screen and no network (the relay is lot 6). This record says what the app's
cryptography is, what it is for, and what the stores and the French rules ask.

Sources, read on 2026-11-30: Apple, [Complying with Encryption Export
Regulations](https://developer.apple.com/documentation/security/complying-with-encryption-export-regulations)
and [Export compliance documentation for
encryption](https://developer.apple.com/help/app-store-connect/reference/app-information/export-compliance-documentation-for-encryption);
ANSSI, [Contrôle relatif à un moyen de cryptologie](https://cyber.gouv.fr/controle-relatif-un-moyen-de-cryptologie);
[décret n° 2007-663](https://www.legifrance.gouv.fr/loda/id/JORFTEXT000000646995), articles 1
and 3. This is not legal advice.

## What the app does

| Use | Primitives (libsodium) | Purpose |
| --- | --- | --- |
| Batches, snapshots, blobs of the relay way | XChaCha20-Poly1305 (`aead`, `secretstream`), Ed25519, BLAKE2b | Confidentiality and integrity of the family's data on a relay the family does not trust |
| Key envelopes | X25519 sealed boxes, Ed25519 | Giving each epoch key to each phone |
| Membership log, invitation, six-digit code | Ed25519, BLAKE2b (keyed), XChaCha20-Poly1305 | Authentication of phones and of who may change the family |
| Encrypted export (`.hcbackup`) | Argon2id, XChaCha20-Poly1305 `secretstream` | Confidentiality of a file the person keeps |

Every algorithm is published and standardised or widely reviewed (IETF RFC 8439 and its
XChaCha extension draft, RFC 7748, RFC 8032, RFC 7693, RFC 9106); none is of the project's own
design. HTTPS to a Housecairn server or a relay goes through the system's TLS. The encryption is
for data confidentiality, not limited to authentication, and it is not the operating system's.

## Analysis

- **Apple.** Apple's table puts "an industry standard algorithm, not provided within the Apple
  operating system" under "Upload your French encryption declaration in App Store Connect",
  required only for distribution in France; a CCATS is required only for proprietary
  algorithms, which the app has none of. `ITSAppUsesNonExemptEncryption` = `NO` is for an app
  that has no encryption or only exempt forms. The family sync and the encrypted export are
  neither: they are encryption of the user's data with algorithms that iOS does not provide.
  The value `false` is therefore no longer accurate once a build ships the code of lot 5, even
  before a screen calls it, since Apple counts what the app contains and links.
- **United States (EAR).** Standard algorithms in a mass-market consumer app: the usual reading
  is classification 5D992.c under the mass-market rule (§ 740.17(b)(1)), which may call for the
  annual self-classification report Apple mentions. To be confirmed by the maintainer; nothing
  here was filed.
- **France.** Using a means of cryptology is free; **supplying** it in France is subject to a
  prior declaration to ANSSI when it does not only authenticate or check integrity (décret
  2007-663, article 3, 1°), unless annex 1 exempts it (it lists categories of equipment such as
  smart cards and banking terminals, not an app of this kind). The app supplies encryption of
  data to the public in France: a declaration of supply to ANSSI applies, and its receipt is
  the "French encryption declaration" Apple asks for. The same declaration covers Google Play
  distribution in France; Google Play has no separate form.

## Recommendation

1. The gap already exists. Lot 5a ([#69](https://github.com/HouseCairn/housecairn-mobile/pull/69))
   put libsodium and the encrypted formats on `main` on 2026-11-30, and `Info.plist` still says
   `false`. Read in the Actions runs of `main` on 2026-11-30: the repository variable
   `TESTFLIGHT_UPLOAD` is `true`, and the workflow "iOS TestFlight" ran on the merge commit of
   #69 (`90768ce`); its job "TestFlight upload" was not skipped and ended in success ("Upload
   succeeded", build 274 of version 0.6.0, bundle `app.housecairn.mobile`, libsodium compiled
   in). So a build that contains the app's own encryption and declares none is in App Store
   Connect. The maintainer chooses (2), or sets `TESTFLIGHT_UPLOAD` to something other than
   `true` until then; every merge to `main` uploads another such build.
2. Set `ITSAppUsesNonExemptEncryption` to `true`, file the ANSSI declaration of supply for the
   app (one declaration per product; it describes the primitives of the table above), upload
   its receipt in App Store Connect, then set `ITSEncryptionExportComplianceCode` to the key
   Apple gives, so that each upload does not ask again.
3. Note the classification 5D992.c and the self-classification report in the release
   checklist of lot 9, to be confirmed.

## Consequences

- Without (2), each TestFlight build of `main` declares no encryption while it contains some,
  as build 274 already does.
- The declaration describes the cryptography; a change of primitive (not of parameters) means
  a new declaration.
- `Info.plist` is not changed by this record (see Outcome).

## Outcome

The French declaration of supply was filed and its receipt uploaded as the export compliance
documentation of the app in App Store Connect. Apple approved it and assigned a code.
`ITSAppUsesNonExemptEncryption` stays `true` and `ITSEncryptionExportComplianceCode` now holds
that code in `ios/Runner/Info.plist`, so a TestFlight upload no longer asks for the compliance
information and is no longer refused as "Invalid Export Compliance Code". The code is not a
secret: it is in the `Info.plist` of every published build. The
`.github/scripts/check_testflight_config.py` check, run on every pull request, fails if the key
is `false`, missing or different.
