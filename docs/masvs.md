# OWASP MASVS checklist

- Status: filled for lot 8 ([plan](plan.md#lot-8-beta)), on `main` as of 2026-12-13 (version
  0.7.0 of the app); MASWE-0002, 0014 and 0076 checked again once the export and the import
  were reached from Settings; MASWE-0031 met once the codes and the passphrases were typed in
  secure fields, and the camera made optional in the APK.
- Scope: the Flutter app of this repository, Android and iOS. The relay and the Housecairn
  server are other projects; they appear here only where the app depends on what they do.

## The reference used

- **OWASP MASVS v2.1.0**, the latest release of the standard (2024-01-18):
  <https://mas.owasp.org/MASVS/> and <https://github.com/OWASP/masvs/releases/tag/v2.1.0>.
- MASVS v2 has no levels L1 and L2 any more. They became the **MAS testing profiles**, kept with
  the MASTG (<https://mas.owasp.org/Profiles/>). "Level 1" of the plan is the profile
  **MAS-L1, Essential Security**: <https://mas.owasp.org/Profiles/MAS-L1/>, read on 2026-12-13
  (MASTG v2.0.0 is its latest release, 2026-06-30). The profile lists 29 requirements, each a
  weakness of the MASWE, in six of the eight MASVS groups: STORAGE, CRYPTO, AUTH, NETWORK,
  PLATFORM and CODE.
- MAS-L1 has no requirement in **RESILIENCE** (profile MAS-R) nor in **PRIVACY** (profile
  MAS-P). Privacy is checked below anyway, against the 13 requirements of
  **MAS-P, Baseline Privacy** (<https://mas.owasp.org/Profiles/MAS-P/>), because the threat
  model and the store declarations make promises it covers. Resilience is not checked: the
  threat model takes the person holding the phone as its owner, as MAS-L1 does.

MAS-L1 assumes that the OS can be trusted, that the person using the phone is not an adversary,
and that the other apps of the phone are. It is the profile of the app's own
[threat model](threat-model.md), whose "Lost or stolen phone" and "Out of scope" sections say
the same.

## How to read it

Each requirement has a status and its proof:

- **Met**: a file and its line, a test, a CI job or an ADR shows it. A test is named by its
  file and line; `test/masvs_test.dart` holds the checks of this lot that read the sources.
- **Not applicable**: the app has nothing the requirement is about; the proof shows that.
- **Gap**: not met, or met only in part. Listed again under [Gaps](#gaps), with a severity
  and a proposed fix. A gap the maintainer accepted is still a gap.

A line number is that of `main` when this file was written; the test or the CI job is the
proof that stays true.

## MASVS-STORAGE

| MASWE | Requirement | Status | Proof |
| --- | --- | --- | --- |
| [0002](https://mas.owasp.org/MASWE/MASVS-STORAGE/MASWE-0002) | Sensitive data stored outside private storage is encrypted. | Met | The database and the files of the homes are in the app's private directory (`lib/phone.dart:26-35`, `lib/data/database.dart:91`), and the app writes nothing of them outside it. The file the camera or the gallery picker gives is deleted once read (`lib/core/photo_source.dart:54-60`; `test/photo_source_test.dart:54`). A file leaves only when the person taps to open or share it: an attachment (`lib/ui/attachments.dart:356`; `test/attachments_test.dart:134`) or a sheet of labels (`lib/ui/label_screens.dart:127`; `test/labels_test.dart:547`) is handed to the share sheet of the system (`lib/ui/state.dart:94-112`), where the person picks the app that takes it, Photos included; what that app keeps is in its own storage, not encrypted by this one. The app has no other way to the gallery: `shareWithSystem` is the only call of `share_plus` in `lib/`, and no dependency of `pubspec.yaml` is a gallery saver; the `NSPhotoLibraryAddUsageDescription` of `ios/Runner/Info.plist` is the text iOS shows when the person picks "Save Image" in that sheet. The encrypted export, reached from Settings alone and in a family (`lib/ui/sections.dart:143`, `lib/ui/backup_rows.dart:27-75`), is encrypted before it leaves the app's memory (Argon2id and `secretstream`, `lib/sync/crypto/backup.dart:68-99`; `test/backup_test.dart:133`, `test/protocol_tamper_test.dart:356-428`); its file is written in the app's private directory only for the share sheet, which `shareWithSystem` opens, and is removed once the sheet closes, taken or not (`lib/ui/backup_rows.dart:120-132`, `lib/data/backup_repository.dart:401-413`; `test/backup_settings_test.dart:162`, `:177`). Where it goes then is the person's choice in that sheet, as for an attachment. The import reads the file the system picker gives, without a permission, and removes the picker's copy (`lib/core/document_source.dart:40-48`). |
| [0003](https://mas.owasp.org/MASWE/MASVS-STORAGE/MASWE-0003) | Cryptographic keys are in the platform keystore. | Met | Device keys, epoch keys, blob keys and the recovery code are in the secure store, never in the database (`lib/sync/crypto/keys.dart:107-260`, `lib/sync/family/blob_keys.dart:25-28`); so are the tokens of a server (`lib/sync/server_sign_in.dart:193-194`). The secure store is the iOS Keychain, of this device only, and the Android Keystore (`lib/core/secure_store.dart:19-25`; `test/masvs_test.dart:78`). Keys of an earlier install are deleted, not used (`test/sync_keys_test.dart:63`). The relay's token stays in memory (`lib/sync/family/relay_transport.dart:75`). |
| [0004](https://mas.owasp.org/MASWE/MASVS-STORAGE/MASWE-0004) | No sensitive data hardcoded in the package. | Met | The app has no secret of its own. The Firebase options of the `play` build are read at build time from an ignored file or the environment, never from the repository (`android/app/build.gradle.kts:89-107`). The hosted relay is an address given at build time ([ADR 0009](adr/0009-early-testflight-builds.md)), not a secret; no screen shows it or lets the person change it (`test/subscription_path_test.dart`). |
| [0005](https://mas.owasp.org/MASWE/MASVS-STORAGE/MASWE-0005) | Sensitive data is kept out of logs. | Met | The app logs the type of an error and nothing else (`lib/sync/background_task.dart:59`, `lib/sync/push/system_push.dart:77`, `:200`); `test/masvs_test.dart:60` checks every log line of `lib/`. Passphrase, recovery code and invitation never reach a log (`test/backup_screens_test.dart:227`, `test/backup_settings_test.dart:162`, `test/family_screens_test.dart:174`, `:345`); nor a token, key or body in an error of the relay (`test/relay_transport_test.dart:237`). |
| [0006](https://mas.owasp.org/MASWE/MASVS-STORAGE/MASWE-0006) | Sensitive data is excluded from backups. | **Gap** (accepted) | The secrets are excluded: Android backups and transfers skip the two files of the secure store (`android/app/src/main/res/xml/data_extraction_rules.xml`, `backup_rules.xml`; `test/masvs_test.dart:84`), and the Keychain items are of this device only (`test/masvs_test.dart:78`). `flutter_secure_storage` 11.2.0 also writes a third file, `FlutterSecureStorageConfiguration:FlutterSecureStorage.xml` (name read in the package's code: `NamespacedConfigSource.java` and the default name of `FlutterSecureStorageConfig.java`), which the rules do not exclude: it holds the names of the algorithms in use, no secret. A restore that brings it back without the two excluded files is a case to try on a phone (see [Gaps](#gaps)). The content of the homes **is** in the OS backups, by the maintainer's decision of 2026-11-16 ([threat model](threat-model.md), "Backups by the OS"), so that a person alone gets their homes back on a new phone; a restored phone takes a new device id and signs in again (`test/server_restore_test.dart:88`, `:111`). |

## MASVS-CRYPTO

| MASWE | Requirement | Status | Proof |
| --- | --- | --- | --- |
| [0007](https://mas.owasp.org/MASWE/MASVS-CRYPTO/MASWE-0007) | Sensitive data is properly encrypted. | Met | libsodium constructions only ([ADR 0004](adr/0004-encryption-and-family-keys.md), [ADR 0016](adr/0016-libsodium-binding.md)): XChaCha20-Poly1305 (`lib/core/sodium_crypto.dart:57-87`), `secretstream` (`:358-410`), sealed boxes (`:134-180`). The Dart side makes the bytes of the vectors and refuses every tampered case (`test/protocol_vectors_test.dart`, `test/protocol_tamper_test.dart`). |
| [0008](https://mas.owasp.org/MASWE/MASVS-CRYPTO/MASWE-0008) | Sensitive data is properly hashed. | Met | SHA-256 for file digests and PKCE (`lib/domain/file_reference.dart:134`; `test/server_transport_test.dart:804`), BLAKE2b (`lib/core/sodium_crypto.dart:302-320`), Argon2id for a passphrase (`lib/sync/crypto/backup.dart:78`). No MD5 nor SHA-1 (`test/masvs_test.dart:127`). |
| [0009](https://mas.owasp.org/MASWE/MASVS-CRYPTO/MASWE-0009) | MACs are properly used. | Not applicable | No MAC is used outside the AEAD constructions of libsodium, which carry their own (`test/masvs_test.dart:131`). |
| [0010](https://mas.owasp.org/MASWE/MASVS-CRYPTO/MASWE-0010) | Signatures are properly generated. | Met | Ed25519, `crypto_sign_detached` (`lib/core/sodium_crypto.dart:228-245`); the vectors sign and verify the same bytes (`test/protocol_vectors_test.dart:94`, `:127`). |
| [0011](https://mas.owasp.org/MASWE/MASVS-CRYPTO/MASWE-0011) | Signatures are properly verified. | Met | `crypto_sign_verify_detached` with the lengths checked first (`lib/core/sodium_crypto.dart:247-266`). A changed byte or a signature of another signer is refused (`test/protocol_tamper_test.dart:72`, `:344`; `test/protocol_vectors_test.dart:142`, `:153`). |
| [0012](https://mas.owasp.org/MASWE/MASVS-CRYPTO/MASWE-0012) | Random numbers are properly generated. | Met | `randombytes_buf` (`lib/core/sodium_crypto.dart:50-52`) and `Random.secure()` (`lib/data/repository.dart:597`, `lib/sync/server_sign_in.dart:40`, `:140`, `lib/ui/family_screens.dart:706`); no other generator (`test/masvs_test.dart:121`). |
| [0013](https://mas.owasp.org/MASWE/MASVS-CRYPTO/MASWE-0013) | Keys are securely generated. | Met | Key pairs from libsodium (`lib/core/sodium_crypto.dart:123-131`, `:182-191`), symmetric keys of 32 random bytes (`lib/sync/crypto/keys.dart:66-67`, `lib/sync/crypto/blob.dart:28`). Two installs never share keys (`test/sync_keys_test.dart:48`). |
| [0014](https://mas.owasp.org/MASWE/MASVS-CRYPTO/MASWE-0014) | Keys are derived with approved functions. | Met | Sync: `crypto_kdf_derive_from_key` (BLAKE2b) for the subkeys of an epoch (`lib/core/sodium_crypto.dart:269-295`; `test/protocol_vectors_test.dart:78`). The export: Argon2id (`lib/sync/crypto/backup.dart:78-84`) with libsodium's `MODERATE` limits, 3 passes and 256 MiB, fixed in the code (`Backup.exportLimits`, `lib/sync/crypto/backup.dart:42`) and given by the only path that exports (`lib/ui/backup_rows.dart:89`); the import reads at most `SENSITIVE` (`Backup.importMaxLimits`, `lib/sync/crypto/backup.dart:46`; `lib/ui/backup_rows.dart:107`), and a file asking more is refused before any work (`lib/sync/crypto/backup.dart:124-126`; `test/protocol_tamper_test.dart:420`). `test/backup_settings_test.dart:54` checks both constants against libsodium's; `:162` goes from Settings to the export and records the limits the app gives `pwhash`: `MODERATE`, once. |

## MASVS-AUTH

| MASWE | Requirement | Status | Proof |
| --- | --- | --- | --- |
| [0018](https://mas.owasp.org/MASWE/MASVS-AUTH/MASWE-0018) | Authentication and authorization on app components. | Met | The app exports one component, its launcher activity; the others it declares are not exported (`android/app/src/main/AndroidManifest.xml:49`, `:77-78`, `android/app/src/play/AndroidManifest.xml:15`; `test/masvs_test.dart:186`). The one link it takes, the end of the sign-in, is checked for its path and `state` (`lib/sync/server_sign_in.dart:166-182`; `test/server_transport_test.dart:857`). The libraries export what their protocol needs: the receiver of UnifiedPush, whose message the app never reads, a message being only a wake-up (`lib/sync/push/system_push.dart:68`), and services guarded by a system permission (WorkManager). Read once from the foss APK of the CI of `main` at `abe7aa3`; not checked by CI (see [Gaps](#gaps)). |
| [0019](https://mas.owasp.org/MASWE/MASVS-AUTH/MASWE-0019) | Auto-fill of credential providers. | Not applicable | No credential is typed in the app: the sign-in to a server is in the system browser (`lib/sync/server_sign_in.dart:13`, `lib/ui/state.dart:77`), where the password manager works; family sync has no account. |

## MASVS-NETWORK

| MASWE | Requirement | Status | Proof |
| --- | --- | --- | --- |
| [0026](https://mas.owasp.org/MASWE/MASVS-NETWORK/MASWE-0026) | All network traffic is encrypted. | **Gap** (accepted) | The relay: HTTPS only in a release build (`lib/sync/family/relay_http_rule.dart:16`; `test/relay_transport_test.dart:111`). Open Products Facts and Open Food Facts: HTTPS only (`test/open_facts_http_io_test.dart:164`). A Housecairn server: HTTPS, except plain HTTP to an IP literal that is not public, after a warning ([ADR 0010](adr/0010-three-ways-to-use-the-app.md), [protocol](protocol.md) section 2.10; `lib/sync/server_address.dart:94`; `test/server_address_test.dart:81`, `:96`, `:111`). That exception is the gap. Neither manifest nor `Info.plist` allows more (`test/masvs_test.dart:160`, `:167`). |
| [0027](https://mas.owasp.org/MASWE/MASVS-NETWORK/MASWE-0027) | Certificates are validated for all traffic. | Met | The two clients of `lib/` keep the system's checks, set no callback and use no proxy of the environment (`lib/sync/server_http_io.dart:10-21`, `lib/core/open_facts_http_io.dart:17-30`); no certificate check is skipped anywhere (`test/masvs_test.dart:153`); a TLS failure is an error of its own (`lib/sync/server_http_io.dart:69-72`). They are the only code of `lib/` that opens a connection (`test/ways_test.dart:692`). |

## MASVS-PLATFORM

| MASWE | Requirement | Status | Proof |
| --- | --- | --- | --- |
| [0029](https://mas.owasp.org/MASWE/MASVS-PLATFORM/MASWE-0029) | Deep links are handled securely. | Met | One link, `app.housecairn.mobile:/oauth/callback` (`android/app/src/main/AndroidManifest.xml:70-75`, `CFBundleURLTypes` of `ios/Runner/Info.plist`), taken only as the answer to the sign-in under way, its `state` checked (`test/server_transport_test.dart:857`). A custom scheme can be claimed by another app; PKCE `S256` makes a code it catches useless (`test/server_transport_test.dart:804`, `:826`). A QR code is read by the app's own scanner, never opened as a link (`test/labels_test.dart:144`, `:708`). |
| [0030](https://mas.owasp.org/MASWE/MASVS-PLATFORM/MASWE-0030) | The clipboard is used securely. | Met | The app copies one thing, the public address of the beta, when the person taps it (`lib/ui/about.dart:51`; `test/masvs_test.dart:202`). It never copies of itself a recovery code, an invitation or a passphrase; the person can still copy the recovery code shown, under a warning ([plan](plan.md), lot 5b2e). |
| [0031](https://mas.owasp.org/MASWE/MASVS-PLATFORM/MASWE-0031) | Only trusted app extensions interact with the app. | Met | Every field where a code of the family or a passphrase is typed is a secure field with a Show / Hide button, `HcSecretField` (`lib/design/secret_field.dart:19-100`): hidden at the start (`:77`), no suggestions, no autocorrection, no smart punctuation, and the keyboard asked not to learn what is typed (`:78-82`, the incognito mode of Android keyboards); on iOS a secure field makes the system use its own keyboard. The eight fields: the six-digit code of an invitation (`lib/ui/family_screens.dart:398`), the invitation pasted (`:530`), the recovery code typed to recover a family (`:932`), the two groups of that code typed back after it is written down (`:741`, one field each), the passphrase of the export, typed twice (`lib/ui/backup_screens.dart:134`, `:140`), and that of the import (`:365`). The button is read as "Show" or "Hide" with the name of the field, and its state, hidden or shown, as its value. Tests: each field is hidden at the start, asks for no suggestions and no learning, keeps what is typed, and the button shows and hides it, in English and French (`test/secret_fields_test.dart:35`); `test/secret_fields_test.dart:139` fails when a screen of `lib/ui/` hides text by hand or when a field of a secret is outside the list; golden files at text size 1 and 2 (`test/goldens_secret_fields_test.dart`). The app does not refuse the keyboards of other makers (decision of 2026-12-13): on Android it asks them, and a keyboard that ignores the request still sees the text. |
| [0032](https://mas.owasp.org/MASWE/MASVS-PLATFORM/MASWE-0032) | Intents are handled securely. | Met | The app's own code sends no intent (`android/app/src/main/kotlin/app/housecairn/mobile/MainActivity.kt`, `android/app/src/play/kotlin/app/housecairn/mobile/PushFlavor.kt`); the one it receives is the link above; only the launcher activity is exported (`test/masvs_test.dart:186`). |
| [0033](https://mas.owasp.org/MASWE/MASVS-PLATFORM/MASWE-0033) | No sensitive native functionality exposed to WebViews. | Not applicable | No WebView: no WebView package, and every link opens in the app of the system (`lib/ui/state.dart:77`; `test/masvs_test.dart:210`). The Android part of `url_launcher` declares a WebView activity, not exported, that this mode never opens. |
| [0034](https://mas.owasp.org/MASWE/MASVS-PLATFORM/MASWE-0034) | WebViews with untrusted content do not reach local resources. | Not applicable | As 0033. |
| [0035](https://mas.owasp.org/MASWE/MASVS-PLATFORM/MASWE-0035) | WebViews load trusted content only. | Not applicable | As 0033. |

## MASVS-CODE

| MASWE | Requirement | Status | Proof |
| --- | --- | --- | --- |
| [0042](https://mas.owasp.org/MASWE/MASVS-CODE/MASWE-0042) | The latest platform version is targeted. | **Gap** (Android) | iOS: built with Xcode 27.2 and its iOS 27 SDK (`.github/workflows/ci.yml`, job "iOS build (unsigned)", which checks `DTSDKName`). Android: the build compiles against API 37 (`android/app/build.gradle.kts:13`) but targets Flutter's default (`:37`), API 36 in the APK of CI. |
| [0044](https://mas.owasp.org/MASWE/MASVS-CODE/MASWE-0044) | Third-party components are checked for known vulnerabilities. | **Gap** (in part) | Pub packages and GitHub Actions are watched by Dependabot, security updates not delayed (`.github/dependabot.yml`); the lock file is enforced in every job (`.github/workflows/ci.yml:98`). Not watched: the Android libraries the app declares itself (`android/app/build.gradle.kts:120-150`: `desugar_jdk_libs`, `appcompat`, `firebase-messaging`, `work-runtime`, `tink-android`), and the Flutter SDK, pinned by hand (`.github/scripts/install-flutter.sh:30`). |
| [0047](https://mas.owasp.org/MASWE/MASVS-CODE/MASWE-0047) | Standard APIs for security-critical functionality. | Met | libsodium for cryptography, its source pinned and its signature checked ([ADR 0016](adr/0016-libsodium-binding.md); `test/sodium_source_test.dart:61`); Keychain and Keystore for secrets (`lib/core/secure_store.dart`); the system's biometrics or code for the lock ([ADR 0020](adr/0020-app-lock.md)); the system browser for the sign-in. No other cryptography package (`test/masvs_test.dart:135`). |
| [0048](https://mas.owasp.org/MASWE/MASVS-CODE/MASWE-0048) | The package contains no malicious code. | Met | What the CI can make sure of: Flutter's archive checked against its SHA-256 (`.github/scripts/install-flutter.sh:30-31`), the lock file enforced (`.github/workflows/ci.yml:98`), a new release proposed only after 7 days (`.github/dependabot.yml`), the licence of every dependency read (`.github/workflows/ci.yml:114`), no code of Google in the foss APK (`.github/scripts/no-google.sh`, job "Android build"). It narrows the risk; nothing proves its absence. |
| [0050](https://mas.owasp.org/MASWE/MASVS-CODE/MASWE-0050) | Untrusted data is handled safely. | Met | An imported export: sizes and manifest checked before anything is written (`test/backup_test.dart:523`, `:544`, `:571`, `:586-663`), then a confirmation before a restore or a copy (`lib/ui/backup_screens.dart:274-326`; `test/backup_screens_test.dart:80`). The relay's answers (`test/relay_transport_test.dart:409-438`) and the server's (`test/server_transport_test.dart:88`, `:745`). Open Facts: JSON cut to the web's lengths, photos only from their hosts, answers capped in size (`test/barcodes_test.dart:225-259`; `test/open_facts_http_io_test.dart:214`, `:244`). A QR code or invitation that is not one is refused (`test/labels_test.dart:690`, `:708`; `test/family_test.dart:173`). Photos are decoded and encoded again before they are kept (`test/photos_test.dart:31`, `:144`). |

## MASVS-PRIVACY (profile MAS-P, outside MAS-L1)

| MASWE | Requirement | Status | Proof |
| --- | --- | --- | --- |
| [0066](https://mas.owasp.org/MASWE/MASVS-PRIVACY/MASWE-0066) | Permissions are adequately managed. | **Gap** | The camera is asked for at the scan (`test/labels_test.dart:713`), notifications when reminders are turned on (`test/reminders_test.dart:208`, `:215`); the microphone and the write access to storage that a plugin adds are removed (`android/app/src/main/AndroidManifest.xml:30-31`). The camera is optional in the APK: the plugin `camera_android_camerax` required `android.hardware.camera.any`, so Google Play would have hidden the app from a device without a camera; the main manifest now declares it, and `android.hardware.camera` that the permission implies, not required (`android/app/src/main/AndroidManifest.xml:28-29`, with `tools:replace`), and a step of the job "Android build" reads the merged manifest of both APKs and fails on any required feature (`.github/workflows/ci.yml:545`, `.github/scripts/check-apk-features.sh`; `test/masvs_test.dart:222`). But the APK also asks for `READ_EXTERNAL_STORAGE`, with no `maxSdkVersion`, brought by a plugin; the system pickers the app uses need none. |
| [0067](https://mas.owasp.org/MASWE/MASVS-PRIVACY/MASWE-0067) | Anonymization or pseudonymisation. | Met | The relay sees random ids and ciphertext only ([threat model](threat-model.md), "Compromised or curious relay"); the screen of what the relay sees says nothing the threat model does not (`test/relay_sees_test.dart:34`). |
| [0068](https://mas.owasp.org/MASWE/MASVS-PRIVACY/MASWE-0068) | No identifier used to track the user. | Met | A random device id per install (`test/sync_keys_test.dart:48`; `test/server_restore_test.dart:88`); no advertising id, no tracking ([store-privacy.md](store-privacy.md), "Tracking and App Tracking Transparency"); FCM is not started before the family needs it, Analytics off (`android/app/src/play/AndroidManifest.xml:8-12`). |
| [0069](https://mas.owasp.org/MASWE/MASVS-PRIVACY/MASWE-0069) | Privacy-preserving functionality. | Met | A photo is kept without its metadata, GPS position included (`test/photos_test.dart:31`); photos are picked through the system's picker (`test/photo_source_test.dart:64`). |
| [0070](https://mas.owasp.org/MASWE/MASVS-PRIVACY/MASWE-0070) | The user is told before a privacy-relevant action. | Met | What a server can read, before anything is sent (`test/ways_test.dart:548`; `test/server_screens_test.dart:123`); what the relay sees (`test/relay_sees_test.dart:84`); plain HTTP warned (`test/server_address_test.dart:81`); the first barcode lookup asked (`test/barcodes_test.dart:663`). |
| [0071](https://mas.owasp.org/MASWE/MASVS-PRIVACY/MASWE-0071) | Adequate privacy defaults. | Met | "Alone" is selected at the first start (`test/ways_test.dart:93`); the open databases of products are off until allowed (`test/barcodes_test.dart:740`); no reminder or permission until reminders are turned on (`test/reminders_test.dart:208`). |
| [0072](https://mas.owasp.org/MASWE/MASVS-PRIVACY/MASWE-0072) | An adequate privacy policy. | Met | Linked from the purchase screen and from About, in the language of the app (`test/legal_links_test.dart:47`, `:67`, `:177`); its address is in [store-privacy.md](store-privacy.md), "Privacy policy URL". |
| [0073](https://mas.owasp.org/MASWE/MASVS-PRIVACY/MASWE-0073) | All collected data is declared. | Met | The answers of App Privacy and Data safety, each with its source ([store-privacy.md](store-privacy.md)). What is entered in the consoles is the maintainer's to keep equal to it. |
| [0074](https://mas.owasp.org/MASWE/MASVS-PRIVACY/MASWE-0074) | Tracking domains are declared. | Met | The app tracks nobody and reaches no tracking domain ([store-privacy.md](store-privacy.md), "Tracking and App Tracking Transparency"; [threat model](threat-model.md), "What the project commits to"; `test/ways_test.dart:678`, `:692`). |
| [0075](https://mas.owasp.org/MASWE/MASVS-PRIVACY/MASWE-0075) | Reproducible builds. | **Gap** | Planned: "reproducible Android build checked once" is an acceptance of [lot 9](plan.md#lot-9-publication); not done yet. |
| [0076](https://mas.owasp.org/MASWE/MASVS-PRIVACY/MASWE-0076) | Controls to manage user data. | Met | The export of every home, which the MASWE names among the controls, is in Settings alone and in a family, with its import (`lib/ui/backup_rows.dart:27-75`; `test/backup_settings_test.dart:162`, `:198`); with a Housecairn server the homes are on the server, whose own export applies (see 0002). Deletion of a home (`test/repository_test.dart:609`), erased on every phone of the family (`test/family_test.dart:533`); leaving a server deletes its access ([threat model](threat-model.md), "A Housecairn server"). |
| [0077](https://mas.owasp.org/MASWE/MASVS-PRIVACY/MASWE-0077) | Controls over the visibility of user data. | Met | Nothing is public. Who sees the homes is who joined the family: an invitation names the relay and the inviter before joining, an admin removes a phone ([threat model](threat-model.md), "A malicious invitation or file", "A member of the family"). |
| [0078](https://mas.owasp.org/MASWE/MASVS-PRIVACY/MASWE-0078) | Consent before any data processing. | Met | The barcode lookup asks first; refused or left without a choice, nothing leaves the phone (`test/barcodes_test.dart:663`, `:715`, `:740`); a server or the family sync starts only after the person chose it (`test/ways_test.dart:149`, `:176`). |

## Count

| Profile | Met | Not applicable | Gap |
| --- | --- | --- | --- |
| MAS-L1 (29) | 20 | 5 | 4 |
| MAS-P (13) | 11 | 0 | 2 |

## Gaps

| Requirement | Severity | Proposed fix |
| --- | --- | --- |
| MASWE-0006, backups | Low, accepted | Nothing in the code: the content of the homes is in the OS backups by the maintainer's decision, the secrets are not. The store texts and the in-app help may say it, so that a person who wants no copy at Google or Apple can turn the backup of the app off in the phone's settings. To try on an Android phone: a backup restored on a new phone brings back `FlutterSecureStorageConfiguration:FlutterSecureStorage.xml` without the two excluded files; the secure store must start empty and work (a new device id, a new sign-in), with no error. |
| MASWE-0026, plain HTTP to a local server | Low, accepted | Nothing in the code: HTTP only to an IP literal that is not public, after a warning, by decision ([ADR 0010](adr/0010-three-ways-to-use-the-app.md)). |
| MASWE-0042, Android target | Low | Set `targetSdk` to 37, the level the build already compiles against, after a test of the behaviour changes of that version on a phone. |
| MASWE-0044, Android libraries not watched | Low | Add the `gradle` ecosystem to `.github/dependabot.yml` for the libraries of `android/app/build.gradle.kts`, after checking that Dependabot reads that file (its dependencies of the `play` flavor are declared under a quoted name); or a scheduled scan of the libraries of the built APK. |
| MASWE-0018, components of the libraries | Low (no gap found) | The merged manifest was read once by hand. A step of the job "Android build" that lists the exported components of the APK and fails on a new one would keep it true. |
| MASWE-0066, `READ_EXTERNAL_STORAGE` | Low | Find the plugin that adds it, then remove it from the merged manifest (`tools:node="remove"`) or cap it at `maxSdkVersion="32"`, after a test of the file and photo pickers on Android 12 or earlier. |
| MASWE-0075, reproducible builds | Low | Lot 9, as planned. |

## Seen while checking, outside the profiles

- The release build of Android is signed with the debug key (`android/app/build.gradle.kts:50`).
  Signed release builds made by CI from a tag are an acceptance of
  [lot 9](plan.md#lot-9-publication); MAS-R would count it.
