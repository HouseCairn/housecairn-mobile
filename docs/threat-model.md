# Threat model

- Status: proposed (lot 0)
- Scope: the app on a phone, the relay (hosted or self-hosted), the push services, the stores.
  Constructions: [ADR 0004](adr/0004-encryption-and-family-keys.md), [protocol.md](protocol.md).

## Assets

| Asset | Where | Why it matters |
| --- | --- | --- |
| Content of the homes: rooms, items with serial numbers and warranties, tasks, notes, budget, contractors' phones and addresses, reports | phone database; ciphertext on the relay | Says what a home holds, what it is worth, when work is done; personal data of third parties (contractors). |
| The list of a family's homes: how many, their names, which is archived | phone database; inside the ciphertext of the space | Says where a family owns or rents, and when a home is sold. |
| Photos, including "behind the walls" (`rooms/models.py:193`, `:199-202`) | phone files; ciphertext on the relay | Shows the inside of a home and where its pipes and cables run. |
| Device private keys, epoch keys | Keychain or Keystore | Read or forge everything of the space. |
| Recovery code | paper, password manager; on the phone only until it is written down (the app then deletes it) | Same, without a phone. |
| Export file and its passphrase | wherever the person put it from the share sheet (Settings, alone or in a family); on the phone only while the sheet is open | A full copy of every home of the phone. |
| Membership of the space (which phones, which members) | log on the relay (public keys only), names inside ciphertext | Who lives together. |
| Subscription | relay (hash of transaction), store | Links a store account to a space, through the relay. |

## Adversaries and what they get

### Compromised or curious relay (the operator, an intruder, a court order)

**Protected**: every content field, every name of a member, every photo, the settings of the
space, the schema in use, and **the homes**: their number, their names and which data belongs
to which home, since one space holds every home of the family under the same keys
([ADR 0008](adr/0008-several-homes-one-family-space.md)). A batch mixes homes and its header
names none. The relay cannot forge an operation (signed by a device, encrypted
under a key it does not have), cannot add a phone (membership records are signed by an admin
and verified by every phone from the genesis), cannot take over an invitation (it only knows a
hash of the secret; the six-digit code stops a relay that also saw the QR code).

**Not protected**, in the clear for the relay:

- the number of spaces, the number of phones per space and their public keys, when phones are
  added or removed, when epochs rotate;
- sizes (padded to 1 KiB for batches, 64 KiB for photos) and times of every upload and
  download, hence the rhythm of activity of a household;
- IP addresses of the phones, and their push tokens;
- the store, product and expiry of the subscription of a space;
- the total volume, hence roughly how many photos a household has, and the number and padded
  sizes of its blobs;
- that a home was deleted, and when: the `purge` record of the membership log names the home
  by its random id, followed by a burst of blob deletions; it never says how many homes remain;
- bursts: a new home filled from an import shows as many uploads at once; the relay can guess
  that something large changed, not what nor in which home.

**Can still do harm**: refuse service, delete a space, withhold batches from some phones (two
phones then see different states until they meet another way), replay old batches (rejected:
`(device, seq)` is unique and applying twice changes nothing), serve an older log or snapshot
(a phone keeps the highest `n` and `covers` it has seen and refuses to go back). Detection of a
relay that shows different logs to different phones (a fork) is not in v1.

### Lost or stolen phone

- **Locked**: the database is protected by the OS file encryption, keys by the Keychain or
  Keystore. The app adds neither its own lock nor its own database encryption in v1
  (maintainer's decision). An optional app lock (lot 8,
  [ADR 0020](adr/0020-app-lock.md)) asks the system for a biometric or the code of the phone when
  the app opens and when it comes back to the front after a delay (right away, 1 or 5 minutes), and
  hides the content from the list of recent apps (and from screenshots on Android) while it is on.
  It is off by default and has no code of its own; it protects an unlocked phone handed to someone,
  not the files of the app, which stay under the OS encryption only.
- **Backups by the OS** (maintainer's decision of 2026-11-16, lot 4b): an Android backup or a
  transfer to a new phone carries the database and the files of the homes, so a person alone on
  the phone gets their homes back; it never carries the secure store (the two files of
  `flutter_secure_storage`, excluded in `data_extraction_rules.xml` for Android 12 and later and
  `backup_rules.xml` for Android 11 and earlier), where the access to a server and a copy of the
  device id are kept, wrapped by a Keystore key that never leaves the phone. Such a backup is a
  copy of the homes held by Google under the person's account, not encrypted end to end by the
  app. The encrypted export, in Settings, is the backup the app controls: Argon2id with
  libsodium's `MODERATE` limits fixed in the code, then `secretstream` ([masvs.md](masvs.md),
  MASWE-0014); a person who wants no copy at Google or Apple can turn the OS backup off and keep
  exports instead. A restored
  database finds no copy of its device id in the secure store: the phone takes a new device id
  (one install, one id; two phones never share one), forgets the push whose answer never came
  (its bytes name the old id) and any access that came with it, and the waiting changes go
  under the new id. A home of a server then asks for a new sign-in before anything is sent
  (`Repository.open`, `test/server_restore_test.dart`). On iOS the Keychain items are of this
  device only.
- **Unlocked, or its code known**: the thief reads the whole home, as the owner does. Remedy:
  another phone of the family removes it; the relay refuses it at once; the epoch rotates. What
  it already holds stays readable offline, forever. With no other phone, the recovery code on a
  new phone does the removal.
- **The keys of sync at rest** (lot 5, `lib/sync/crypto/keys.dart`): the device keys and the
  epoch keys are in the secure store (`Store`), in one item each, never in the database, an
  export or a log. They survive an update of the app. On Android they go with the app's data at
  an uninstall. The iOS Keychain keeps the items of an app that was removed, so the app keeps an
  install mark, 16 random bytes, in its own files (deleted with the app) and with the keys: keys
  found without the mark of this install are an earlier install's, and are deleted before new
  ones are made. In memory, a key read for a format is a Dart list the app cannot wipe; the
  buffers given to libsodium are wiped after each call
  ([ADR 0016](adr/0016-libsodium-binding.md)).
- Without sync, a lost phone is lost data unless an OS backup or an export exists. The export
  file holds every home in clear once opened: its strength is the passphrase the person chooses,
  which the app does not judge; the Argon2id work slows a guess, it does not stop a weak
  passphrase. The app never sends the file anywhere: the share sheet does, where the person
  chooses.

### Removed member

Keeps the local copy of **every home** and anything downloaded before removal, and the keys of
past epochs: there is no removal from one home only.
Gets nothing written after the rotation: the relay refuses its token, and new batches are under
a key it does not have. If it kept a blob key and gets the blob by some other way than the
relay, it can read that photo. Batches it uploaded and that no admin had merged before the
removal are dropped by every phone (`last_seq`, [protocol](protocol.md#25-membership-log)).

### A photo

A photo can show more than its subject: the location where it was taken, the phone that took
it. The app re-encodes every photo before storing it and keeps no metadata but the colour
profile ([spec](spec.md#photos-and-files)); lot 2 tests it on a fixture with GPS data. A blob is
encrypted under its own key, bound to its id and its space: a relay that swaps two blobs is
caught. The photos of a deleted home are erased on every phone and deleted from the relay;
what a removed member downloaded before stays readable to them.

### Store (Apple, Google) and push services

They know that a store account bought "Family sync" for this app, when, and its renewals.
They never receive the space id (no `appAccountToken`, no `obfuscatedAccountId`,
[ADR 0006](adr/0006-subscription.md)), nor any content. APNs and FCM see a push token, the
sender and the timing of wake-ups, never a payload. The OS vendor controls the phone itself:
an app cannot protect itself from it.

### A person on the network

TLS to the relay, and the content is encrypted end to end anyway. A self-hosted relay without
valid TLS is refused by the app; plain HTTP is accepted only for `localhost` in debug builds.

### The open databases of products

Alone, once the person allowed it at their first scan, a scanned barcode goes to Open Products
Facts, then Open Food Facts, over HTTPS ([ADR 0015](adr/0015-barcode-lookup.md)). They learn the
code and the address of the connection at the time of the scan, as any site does; nothing else
(no name, no home, no account, no cookie, no identifier of the phone). Their answer is data:
read as JSON, cut to the lengths of the web, a photo only from their own image hosts and
re-encoded before it is kept. A wrong answer can only fill a form the person checks before using
it. In the third way the server asks them, never the phone.

### A malicious invitation or file

A QR code from an unknown source cannot send the app to an attacker's relay: the app speaks only
to the relay of its build, whatever address the invitation carries, and joining moves no local
data to the new space.
An imported backup is parsed with size limits per entry and checked against its manifest
before anything is written; it is restored only on a phone that holds none of its homes, else a
home goes in as a copy with new ids, so it never overwrites a row of the phone; it never runs
code. The app asks before either writes, naming the home of a copy. A file cannot make the phone
work more than libsodium's `SENSITIVE` limits (4 passes, 1 GiB): it is refused before any work.
In a family a file is imported as a copy only, so its rows are sent to the family as changes of
this phone; a restore there would write rows as if received from the family, never sent. With a
Housecairn server there is no import nor export in the app.

### A member of the family

Members are trusted to write: every phone can change or delete everything of every home, and
archive a home. Only an admin can remove phones and delete a home, a purge that every phone
applies only if the log says its signer is admin; a non-admin cannot. A read-only member is not
in v1 (maintainer's decision).

### A Housecairn server (the third way)

In the third way ([ADR 0010](adr/0010-three-ways-to-use-the-app.md)) the phone's homes are on
a Housecairn server **in clear**: whoever runs the server or its host, every account that is a
member of these homes on it, the integrations that hold a token of them, and anyone who gets a
backup of the server can read and change everything in them. The app says so on its confirmation
screen, before anything is sent or received. What the app still holds to:

- it talks only to the address typed: every request goes to that origin, no redirect is
  followed, no proxy of the environment is used, and an endpoint that `info` gives on another
  host is refused (`lib/sync/server_address.dart`, `server_http_io.dart`);
- HTTPS with the system's certificate checks, which cannot be skipped; `http://` only to an IP
  literal that is not public (protocol section 2.10), never a name, `.local` included, and after
  a warning that anyone on that network can read what the phone sends;
- the sign-in is OAuth 2 with PKCE `S256` in the system browser, `state` checked; no token is
  typed or pasted. The access and refresh tokens are in the Keychain or the Android Keystore
  (`Store`), never in the database, an export or a log;
- the server cannot make the phone write outside the homes the access covers, and a home it
  stops listing is removed from the phone as a purge;
- disconnecting deletes the credential at once, and the access can be revoked on the server,
  per phone; a revoked access stops the phone at its next call, and the phone says so;
- a phone restored from a backup never pushes under the device id of the phone it came from
  (above, "Backups by the OS").

A server can still feed the phone false data in its homes, as any member could; it cannot
reach the relay, the other ways, or another server.

## What the project commits to

- No telemetry, no analytics, no crash reporting, no remote configuration.
- The app talks to the chosen relay or Housecairn server, the store, and the push service of
  the platform; nothing else. No link preview, no remote image.
- Cryptography only through libsodium constructions; no home-made primitive.
- The protocol is public; a self-hosted relay gives the same guarantees.
- A security review of the crypto and sync code by someone outside the project before the
  public release (lot 9).
- The OWASP MASVS checklist, profile MAS-L1, each requirement with its proof and the gaps
  listed: [masvs.md](masvs.md) (lot 8).

## Out of scope

The OS and the hardware of the phone; malware on the phone; a family member who shares the
recovery code; forward secrecy within an epoch; hiding from the relay that a household uses
the service at all.
