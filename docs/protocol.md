# Sync and relay protocol, version 1

- Status: **version 1, stable** (2026-12-22). It describes what the app and the relay do on
  `main`: the byte formats of sections 2.3 to 2.7, 2.9 and 5 (the batch, the snapshot, the
  membership log, the key envelope, the invitation, the files and the backup file), the
  operations and the recovery code are implemented in `lib/sync/crypto/` and
  `lib/sync/family/` and checked by the vectors of `test/fixtures/protocol_vectors.json`
  (`tool/protocol_vectors.py`); the relay API of section 3 is the one of
  [housecairn-relay](https://github.com/HouseCairn/housecairn-relay). A change to a byte format
  or a route is a version 2 (section 4). What the code does not do, or leaves open, is listed in
  [Not part of version 1](#not-part-of-version-1).
- **Not yet reviewed by an external cryptographer.** "Stable" here is a promise of
  compatibility, not a finding of security: no review is recorded in the repository. The readings
  below marked "to be confirmed by the external review" are part of version 1 as written; a
  review that asks to change one of them asks for a version 2.
- Decisions behind it: [ADR 0003](adr/0003-sync-protocol.md) (operations, clock, merge),
  [ADR 0004](adr/0004-encryption-and-family-keys.md) (keys), [ADR 0005](adr/0005-relay-server.md)
  (relay), [ADR 0006](adr/0006-subscription.md) (entitlement).
- Words: **space** = the encrypted copy of one family's data on a relay, every home of the
  family included ([ADR 0008](adr/0008-several-homes-one-family-space.md)); **home** = a row
  `homes.home` inside the space; **device** = one install of the app on one phone; **relay** =
  any server that implements section 3; **server mode** = the third way of
  [ADR 0010](adr/0010-three-ways-to-use-the-app.md), the same operations in clear to the sync
  API of a Housecairn server (section 2.10).

The key words MUST, MUST NOT, SHOULD and MAY are used as in RFC 2119.

## 1. Conventions

- JSON is UTF-8. Binary values inside JSON are base64url **without padding** (`b64`).
- `space_id`, `device_id`, `invite_id`, `blob_id`: 16 random bytes, in `b64` (22 characters).
- Row ids of the model are UUIDs in their canonical text form.
- **HLC**: a 64-bit unsigned integer, `(milliseconds since 1970-01-01 UTC << 16) | counter`,
  written as **16 lowercase hexadecimal digits**, so that string order is numeric order. Ties
  are broken by `device_id` bytes. Update rules are those of Kulkarni et al., *Logical
  Physical Clocks* (2014); a received HLC more than 24 h ahead of local time is stored but not
  adopted.
- Integers in binary headers are big-endian.
- Cryptography is libsodium: `aead` = `crypto_aead_xchacha20poly1305_ietf`, `seal` =
  `crypto_box_seal`, `sign` = `crypto_sign_detached` (Ed25519), `kdf` =
  `crypto_kdf_derive_from_key` (BLAKE2b), `hash` = `crypto_generichash` (BLAKE2b),
  `stream` = `crypto_secretstream_xchacha20poly1305`, `pwhash` = `crypto_pwhash` with
  Argon2id 1.3, `pad` = `sodium_pad`.

## 2. What the phones exchange

### 2.1 Keys

| Key | Size | Origin |
| --- | --- | --- |
| Device signing key | Ed25519 | random, per device |
| Device box key | X25519 | random, per device |
| Epoch key `E[e]` | 32 bytes | random, per epoch `e` ≥ 1 |
| Batch key | 32 bytes | `kdf(E[e], id=1, ctx="hcbatch_")` |
| Snapshot key | 32 bytes | `kdf(E[e], id=2, ctx="hcsnap__")` |
| Key check `kc` (lot 5b) | 32 bytes | `kdf(E[e], id=3, ctx="hcepoch_")`, carried by the `epoch` record of `e` |
| Blob key | 32 bytes | random, per blob, carried in the operation |
| Recovery seed | 32 bytes | random; signing and box keys = `kdf(seed, 1, "hcrecov_")`, `kdf(seed, 2, "hcrecov_")` used as seeds; its device id in the log = `kdf(seed, 3, "hcrecov_")`, 16 bytes |

**Recovery code** (lot 5b reading, to be confirmed by the external review): the seed and 3
bytes of checksum (the first 3 of `hash("hcrcode1" || seed)`), 35 bytes, in base32 of RFC 4648
without padding, 56 characters in 8 groups of 7 joined by `-`. A reader accepts lower case,
spaces and dashes, and refuses a wrong checksum. The device id is derived so that the code
alone finds its space again (section 3.2, `GET /v1/recovery/{id}`).

### 2.2 Operations

An operation is a JSON object:

```json
{"t": "tasks.task", "h": "5b7e…", "id": "8f0c…", "k": "put", "c": "0193a1b2c3d40001",
 "f": {"title": "Change the smoke alarm battery", "repeat_mode": "fixed", "room_id": "1c2d…"}}
```

- `t`: entity type, `<app>.<model>` of the web application in lower case (`homes.home`,
  `rooms.room`, `rooms.item`, `rooms.photo`, `tasks.contractor`, `tasks.task`,
  `tasks.taskmaterial`, `tasks.occurrence`, `tasks.materialdraw`, `stock.article`,
  `stock.supplier`, `stock.movement`, `projects.project`, `projects.budgetline`,
  `projects.quote`, `projects.projectfile`, `projects.projectlink`, `projects.projecttask`,
  `projects.annualenvelope`, `reports.report`, `tasks.attachment`), the link tables
  `projects.project_rooms`,
  `stock.article_rooms`, `stock.article_compatible_items`, and the types of the app
  `family.member` and `family.settings`.
- `h`: id of the home the row belongs to. REQUIRED for every type except `family.*`, where it
  is absent; for `homes.home`, `h` equals `id`. A row never changes home. Rows are keyed by
  `(t, h, id)`: the same `id` in two homes is two rows. A foreign key to a row of another home is
  invalid: receivers keep it and read it as empty. **In the server mode** the server keys rows
  by `id` alone: a phone MUST NOT give one `id` to two rows, in two homes or in two types (a
  random UUID version 4, or `uuid5` in the namespace of the home, never collides), and a `put`
  that would create such a row is rejected with `id_taken` (section 2.10).
- `id`: row id: random UUID version 4, or deterministic (ADR 0003): `uuid5(h, name)`, so that
  deterministic ids never collide across homes.
- `k`: `put` (set the fields in `f`), `delete` (sets `deleted_at`), `restore` (clears it).
- `c`: HLC of the operation; it is the clock of every field it sets.
- `f`: field names are those of the web model, foreign keys by their column name (`room_id`).
  Values: string, number, boolean, `null`; amounts and quantities as decimal strings (`"12.50"`);
  dates `"YYYY-MM-DD"`; instants as HLC strings. A photo or file field holds a **file
  reference** `{"blob": b64, "key": b64, "size": n, "type": "image/jpeg", "width": n,
  "height": n}` (section 2.9); `width` and `height` only for images. In the server mode the
  reference has another form, given in section 2.10.
- A receiver MUST keep fields it does not know and MUST NOT drop the operation. A Housecairn
  server does too: it keeps them in `extra` and gives them to the other phones (web ADR 0077).

**Apply** (every phone, same result in any order): for each field of `f`, write the value if
`(c, device)` is greater than the stored clock of that field, and store the new clock. `delete`
and `restore` are the field `deleted_at`. Then run the repair rules of ADR 0003.

**Purge of a home**: deleting a home is not an operation but a record `purge` of the
membership log (section 2.5), so that who may purge is decided by the verified order of the log
and not by when a phone happens to apply a batch. It is **final and wins over every clock**:
a phone that reads a valid `purge` of home `H` erases every row with `h = H` and the local files
they reference, keeps `H` in its list of purged homes forever, and drops every operation with
`h = H` it receives afterwards, whatever its clock. An operation applied before the purge was
read is erased with the rest, so the result does not depend on the order. There is no
`restore` of a purged home.

`homes.home` has one field of the app that the web model does not have: `archived_at` (HLC
string or `null`), last writer wins. **In the server mode only an owner of the home may set
it**, as on the web: the app offers archiving to owners only, and an operation that sets it,
pushed by the phone of a member who is not an owner, is rejected with `forbidden`, the whole
operation. The server stores the time of the HLC for its pages and gives back the HLC string
exactly as it was sent.

### 2.3 Batch

A batch is the unit a device uploads: its operations since its previous batch.

```
"HCB1"                         4 bytes, magic and wire version
header_len                     u16
header                         JSON, header_len bytes
nonce                          24 bytes
ciphertext                     aead(batch key of header.epoch, nonce, ad = magic||header_len||header, pad(plaintext, 1024))
signature                      64 bytes, sign(device signing key, everything above)
```

`header` = `{"v": 1, "space": b64, "epoch": e, "device": b64, "seq": n, "sv": n}`; `seq`
starts at 1 and grows by one per batch of that device; `sv` is the writer's schema version.
`plaintext` = `{"ops": [operation, …]}`. A batch holds at most 256 KiB after padding, and may
mix operations of several homes; its header names no home.

A receiver MUST verify the signature against the device key in the membership log, MUST
reject a batch of a removed device whose `seq` is above the `last_seq` of its `remove` record
(clocks are chosen by the writer and cannot be trusted for this), and MUST process batches of
one device in `seq` order.

### 2.4 Snapshot

The merged state of the space, so that a new phone need not replay every batch.

```
"HCS1" | header_len u16 | header JSON | stream header 24 bytes | stream chunks | signature 64
```

`header` = `{"v": 1, "space", "epoch", "device", "covers": pos, "vv": {device_b64: seq}, "sv"}`:
`covers` is the last relay position merged; `vv` the last `seq` merged per device. Stream key =
snapshot key. Plaintext is JSON lines,
one per row: `{"t", "h", "id", "f": {field: [value, hlc, device_b64]}}`, tombstones included,
then the space settings. Rows of a purged home are not written; the purged homes are those of
the membership log. Chunks of 64 KiB of plaintext, the last one holding the
rest (empty only when the plaintext is) and tagged `FINAL`, every other one tagged as a message.

Two readings of this section, written explicitly in lot 5a and accepted by the maintainer,
**to be confirmed by the external cryptographic review**:

- **Signature.** The snapshot is signed by the device named in its header's `device`:
  `signature = sign(that device's signing key, every byte before the signature)` (magic,
  header length, header, stream header and all chunks). A receiver verifies it against that
  device's key in the membership log, as for a batch.
- **Additional data and padding.** Only the first chunk carries additional data: the bytes
  before it (magic to stream header included). Every other chunk has empty additional data.
  The plaintext is not padded.

**When a snapshot is made (lot 6e2, `lib/sync/family/family_sync.dart`).** A phone sends one
after a round of sync when at least 500 batches came after the `covers` of the latest snapshot
(`GET …/head`, `snapshot_covers`), nothing of it waits to be sent, and it holds the key of the
current epoch; the snapshot covers the last batch it applied. 500 is one page of the relay
client (`RelayTransport.batchPage`): a new phone, or one back after a `410`, loads one snapshot
and less than a page of batches. The relay keeps two snapshots and drops the batches both cover
30 days later, so a space holds about two snapshots and a few pages of batches; a lower
threshold would spend the quota on snapshots, each the whole state. File references are written
in a snapshot as in a batch (section 2.2, with their key). A phone reads the latest snapshot
when it pulls from the start (a new phone, or a restart after `410`), then the batches after its
`covers`. Since lot 6e3 the app calls this service in the foreground (`AppState.syncWithFamily`:
at the opening, on resume, a moment after a change made on the phone, and from "Sync now" in
Settings), and since lot 6e4 a background task the system starts calls it too
(`AppState.syncInBackground`, [ADR 0018](adr/0018-background-sync.md)), never at the same time.

### 2.5 Membership log

Records are JSON bytes signed as they are, so that no canonical form is needed:

```json
{"payload": b64(record JSON bytes), "sig": b64(sign(signer key, payload bytes))}
```

record = `{"v": 1, "space", "n": index, "prev": b64(hash(previous payload, 32)), "type", "by": device_b64, "c": hlc, …}`:

| `type` | Extra fields | Who may sign |
| --- | --- | --- |
| `genesis` (n = 0, no `prev`) | `device`: {id, sign_pk, box_pk}, `recovery`: {id, sign_pk, box_pk} | the first device |
| `add` | `device`: {id, sign_pk, box_pk}, `member`: row id | an admin |
| `remove` | `device`: id, `last_seq`: the highest `seq` of that device the signer has merged | an admin, or the device itself |
| `epoch` | `epoch`: e, `kc`: b64 of the key check of `E[e]` (section 2.1) | an admin |
| `recovery` | `recovery`: {id, sign_pk, box_pk} (replaces the previous one) | an admin |
| `admin` | `device`: id, `admin`: bool | an admin |
| `purge` | `home`: the home's UUID | an admin |

The genesis device and the recovery key are admins. A record is valid if its signer is an
admin according to the records before it, `n` follows, and `prev` matches. Phones verify the
chain from `n = 0`; the relay does too before storing a record.

Readings of lot 5b (`lib/sync/family/membership.dart`), to be confirmed by the external review:

- The signer of a record is a device of the log not removed, or the **current** recovery key; a
  `recovery` record makes the previous recovery key sign nothing more. A device id appears once
  in the log: an `add` or a `recovery` of a known id is refused.
- `epoch` holds exactly the current epoch plus one, as a JSON integer (`2.0` is refused, as for
  `n` and `last_seq`); the genesis opens epoch 1.
- **Rotation order.** The admin makes `E[e+1]`, posts its envelopes for every device not removed
  and the recovery key, then appends the `epoch` record with its `kc`. A rotation that stops
  between the two leaves the log at epoch `e`, where every phone still has its key; its
  envelopes name a key no record names. From epoch 2 on, a phone takes from an envelope only the
  key whose `kc` is the one of the epoch's record, so that the envelopes of a stopped rotation,
  or of two admins rotating at once, are ignored. Epoch 1 has no `kc`: the genesis and its
  envelopes are posted in one request (`POST /v1/spaces`).
- **Repair.** An admin phone that reads the log (at its opening and at each round of sync) and
  holds no key of the current epoch, or sees a device removed during the current epoch, rotates.
  A `remove` whose rotation failed is thus followed by one at the admin's next round, and a
  device that removes itself signs its own `remove` with `last_seq` = its last `seq` and does
  not rotate: an admin phone does at its next round.
- A phone that holds no key of the current epoch seals nothing: its operations wait, and its
  pull stops before the first batch of the current epoch or a later one whose key it lacks,
  until an envelope gives it.
- A record is applied by the phone that signed it only once the relay took it: a record the
  relay refused leaves the phone's state as the log is.
- An envelope is trusted when its signer is the recovery key, an admin not removed, or an admin
  removed later than the start of the envelope's epoch (its envelopes of that epoch and before
  stay valid; those of a later epoch are ignored).
- **Recovery in one flow (lot 5b2).** From the code alone, the recovery key adds the new device,
  seals it every epoch key it holds and makes it an admin (`admin` record); the new device then
  removes the lost one, which rotates. Having merged nothing yet, it writes as `last_seq` the
  highest `seq` of the lost device among the batches on the relay that the lost device's key
  signed, so that the batches it sent before stay valid; the relay cannot add one, each is checked
  against that key. A recovery stopped after the `add` goes on: the device is not added twice.
- **The six-digit code (lot 5b2).** The admin phone adds a device only when the code the person
  typed is the one of the request it read; otherwise it writes nothing.
- On `add`, the admin seals for the new device the key of **every epoch it holds** (section 2.6,
  "one per device and per epoch"), so that a phone that joins after a rotation reads the batches
  of earlier epochs the relay still keeps. A new recovery key gets every epoch key the same way.

### 2.6 Key envelope

`{"epoch": e, "device": b64, "sealed": b64(seal(E[e], device box_pk)), "by": b64, "sig": b64}`,
`sig` over `"hckey1" || space || u32(epoch) || device || sealed` by an admin device. One per
device and per epoch, the recovery key included.

### 2.7 Invitation

QR code text: `hcinvite:1:` followed by `b64` of the JSON
`{"r": "https://relay.example.com", "s": space, "i": invite_id, "k": secret(32), "p": inviter sign_pk}`.

- The inviter registers `proof = hash(32, key = secret, "hcclaim" || invite_id)` with the relay.
- The joiner sends `proof` and `box = aead(kdf(secret, 1, "hcinvite"), nonce, ad = invite_id, {"sign_pk", "box_pk", "device", "name"})`.
- Short code shown on both phones: the first 4 bytes of
  `hash(32, key = secret, inviter_sign_pk || joiner_sign_pk || joiner_box_pk)`, as an unsigned
  integer modulo 1 000 000, six digits with leading zeros. The 4 bytes are read big-endian, as
  every integer of section 1 (lot 5b).
- The QR text is refused unless the relay address is `https://` (lot 5b). In a debug build only, `http://` is also taken towards a loopback address (`127.0.0.0/8`, `::1`, `localhost`, the emulator's alias of the host): the same rule as the relay client (`relay_http_rule.dart`), used by the tests against a relay on the machine. A release build takes `https://` only.
- After confirmation the inviter posts an `add` record and an envelope for the new device. When
  those envelopes do not reach the relay, admitting the same request again (same device id and
  keys) seals them again without a second `add` (lot 5b).
- **Anchor (lot 5b).** The QR code is the only thing the joining phone trusts. It verifies the
  log from `n = 0` and accepts the space only if the `add` record of its own device is signed
  by the key `p` of the QR code, and the device of the log with that key is the signer of that
  record, an admin at it. Since a record holds the hash of the one before it, the inviter's
  signature vouches for the whole log up to its `add`; a relay cannot make one without the
  inviter's secret key. A key `p` that merely appears in the log proves nothing: any admin, or a
  relay that makes up a log under the space id of the QR code, can add a device carrying it.

### 2.8 Settings of the space

A row `family.settings` holds, among others, `min_sv` (ADR 0003) and the epoch rotation period;
it is synced as any row. Settings and members (`family.member`) are family-wide: they have no
`h`.

### 2.9 Files: photos and PDF

A file (photo or PDF) is a **blob** on the relay, encrypted under its own random key, and a
file reference in the operation of the row that holds it (`rooms.photo`, `stock.article`
label photo, `reports.report`, `projects.projectfile`, `tasks.attachment`).

- **Before upload**: a photo is re-encoded on the phone, as the
  [spec](spec.md#photos-and-files) says; a PDF is sent as it is. At most 20 MiB of plaintext.
- **Blob id**: 16 random bytes. **Blob key**: 32 random bytes, made for that blob only; a new
  version of a photo is a new blob with a new key.
- **Format**:

  ```
  "HCF1"                4 bytes, magic and wire version
  stream header         24 bytes, crypto_secretstream_xchacha20poly1305 under the blob key
  chunks                encrypted chunks of 64 KiB of plaintext (+ 17 bytes each)
  ```

  Plaintext = `pad(file bytes, 65536)`; the true size is `size` in the file reference.
  Additional data of the first chunk = `"HCF1" || space || blob_id`, of the others empty; the
  last chunk is tagged `FINAL`. A receiver MUST reject a blob whose last chunk is not `FINAL`,
  whose decrypted length is not `size` after unpadding, or whose first chunk fails with that
  additional data (a relay that swaps two blobs is caught).
- **Order**: the blob is uploaded (`PUT …/blobs/{id}`) **before** the batch whose operation
  references it. A receiver that finds a reference to a blob it cannot fetch yet shows a
  placeholder and retries; it never drops the field. A phone that sends a batch more than
  7 days after uploading the blobs it references uploads them again first (the same bytes:
  the relay answers as for a repeated upload), so the orphan rule below cannot remove them.
- **Download**: lazily. Phones fetch blobs in the background on an unmetered network, and on
  demand when a photo is opened. The thumbnail is made by each phone from the photo; it is not
  synced.
- **Quota**: blobs count in the space's quota with batches and snapshots (`usage` in
  `GET …/head`). When an upload answers 413, the file stays on the phone, marked "not
  synced", and the operation is still sent: other phones show "photo on another phone"
  until the upload succeeds.
- **Deletion**: when a row holding a file reference is deleted, or the field is changed to
  another file, the previous blob is kept 30 days (a `restore` brings it back), then any phone
  that has merged that deletion sends `DELETE …/blobs/{id}`; 404 counts as done. The device
  that purges a home deletes every blob of that home at once.
- **Orphans**: a blob uploaded but never referenced (the phone died between the upload and the
  batch) is found by `GET …/blobs`; a phone whose state covers the latest snapshot deletes
  blobs older than 7 days that no row of any home references, live or deleted less than 30
  days ago. A purged home has no row left, so its blobs are orphans too: a phone that finds
  some (the purging phone died before deleting them) deletes them at once.

Readings of lot 5b2 (`lib/sync/family/sealed_transport.dart`), to be confirmed by the external
review:

- **Blob id.** The phone names a file by the UUID of its reference (`file`, section 2.10), the
  same in every way, and the blob id is the 16 bytes of that UUID. A random UUID version 4 has
  122 random bits, not 128: the blob id stays unguessable and never collides, and the phone needs
  no table between the two names.
- **Reference in a batch.** The transport writes the reference of section 2.2 (`blob`, `key`,
  `size`, `type`, `width`, `height`) only inside the sealed batch, and adds `sha256` when the
  phone has it, a key other readers keep as it is (section 1), so that every phone keeps the same
  reference text. On the phone the reference has the form of section 2.10 (`file`, no `key`), and
  the key and size of each blob are kept apart, never synced in clear. The first key read for a
  blob id is the one kept: a later reference cannot point the phone to another blob under the
  same name.
- **Key before upload.** When a batch names a file not uploaded yet (the quota), the key is made
  then and the later upload uses it, so the reference sent never changes.
- **A blob that does not open** (swapped, cut, changed, of another size) is refused for good: the
  row is applied and the photo stays missing on that phone.

Readings of lot 6e2 (`lib/sync/family/family_sync.dart`, `sealed_transport.dart`,
`family_space.dart`), to be confirmed by the external review. Since lot 6e3 the app runs this code in the foreground
(`AppState.syncWithFamily`), and since lot 6e4 in a background task too (ADR 0018):

- **The blobs of a purged home, on the other phones.** The purging phone
  (`FamilySync.purgeHome`) deletes at once the blob of every row of that home it holds, live or
  deleted, so `usage` goes down by their size. The other phones apply the `purge` record by
  erasing the home and its files on the phone; they send no `DELETE`. A blob names no home (the
  space is family-wide), so a blob of the purged home that the purging phone held no row for (a
  photo whose batch it had not pulled yet, an upload whose batch never came) cannot be told from
  a new upload whose batch has not arrived. Every phone treats it as any orphan: its sweep
  (`FamilySync.sweepOrphans`, at most once a day per service, only when its cursor covers the
  latest snapshot) deletes it once the relay's `created` is more than 7 days old, and it counts
  in `usage` until then. The "at once" of the Orphans rule above is therefore done by the
  purging phone only, for the blobs it knows.
- **The age of an orphan is the relay's.** `created` of `GET …/blobs` is stamped by the relay's
  clock, so the sweep measures the age on that clock too: the `Date` header of the answer of
  `GET …/head` read at the start of the sweep, never the phone's own clock (a phone whose clock
  runs ahead would take a blob whose batch is still on its way for an old one). A relay that
  sends no `Date` leaves the phone with its own clock only: it then deletes nothing as soon as
  that clock is ahead of the newest `created` listed, which it is in any normal case, and so
  the sweep does nothing against such a relay. A blob is also kept when a row waiting in
  `pending` (an operation of a type this version does not know yet, applied after an update)
  refers to it, as for a row applied.
- **The blob sent more than 7 days before its row (a limit of this lot).** The Order rule above
  (upload again first when the batch leaves more than 7 days after the upload) is not done by
  this code: the sender does not upload a file twice. The sender's own sweep never takes the
  blob (its row is on its phone), but a blob whose row leaves the sender more than 7 days after
  the upload (the sender offline for a week) can be deleted by the sweep of another phone whose
  state covers the latest snapshot, before the row reaches it. The row then arrives and the file
  is missing on the other phones ("photo on another phone") until it is sent again, which
  nothing does by itself. Sending the file again when the relay no longer holds it, or a longer
  age for an orphan, would close it; neither is done yet, and the window is the 7 days between
  an upload and its batch.
- **A snapshot the relay refuses.** A `413` (or any refusal but `429`) on `PUT …/snapshot` does
  not stop the round: the sweep of the orphans runs before the snapshot, the round returns the
  refusal (`FamilySyncResult.snapshotRefused`), and the same service does not build and send a
  snapshot again for 6 hours or until as many batches as its threshold came after the refused
  one, whichever is first. The snapshot is the largest request of the sync and only shortens the
  start of a new phone.
- **A restart of the app.** The `seq` of the phone's last batch and the batches sealed for the
  operations still in `op_log` are written to `local_settings` (`Repository.familySending`,
  never synced, never in an export) before any of them leaves the phone, and kept after the
  relay took them until `op_log` no longer begins with their operations. After a restart the
  phone sends the same bytes again under the same numbers (section 3.3: `200` with the same
  `pos`), and its next batch takes the next `seq`, never one the relay already holds. The store
  is a parameter of `SealedRelayTransport`; the app passes `Repository.familySending`
  (`lib/sync/family/family_link.dart`, lot 6e3). The keys of the blobs are kept in the secure
  store with the other keys of sync (`StoredBlobKeys`), so that a restart still opens the
  photos the phone sent or read.
- **The recovery code of a new space, until it is written down.** The phone keeps it in the secure
  store (`SyncKeyStore.putRecoveryCode`, bound to the install like the keys) as soon as the space
  exists, shows it again at each opening until the person confirms, then deletes it. The code is
  shown once and nowhere else: closing the app before it was written down must not lose it.
- **Leaving the family** (`AppState.leaveFamily`, from Settings or the first-way row, on this phone
  only). The data stays. The device keys, the epoch keys, the blob keys and a code not confirmed
  are deleted from the secure store; `relay_address`, `family_space`, the cursor, the sending state
  and the file marks are cleared; the way is "alone". The relay is not asked anything, so a phone
  the family removed, one restored without its keys, or one that cannot reach the relay leaves the
  same way. The family is not told: an admin removes the phone from its phones. The switch comes
  first: from the moment the phone starts to leave, no round starts and the link is not read again
  (`AppState.syncWithFamily` answers `null`), then the round in flight ends, then the keys and
  marks are forgotten. A round that outlives the leave (the background task, cut but not
  stopped) stops before its next write: each entry in a family writes a new entry token
  (`family_entry`, cleared by the leave), the round takes it at its start, and one check
  (`FamilySync._stillMine`: the token unchanged, `family_leaving` not set) runs before each of its
  writes, in the database, the secure store and on the relay; the page it pulled is checked in
  the transaction that would apply it, and the cursor and the pause are written by one
  conditional statement on the token ([ADR 0018](adr/0018-background-sync.md), "One check before
  each write"). Such a round applies no page, sends no batch, snapshot or blob, deletes no blob
  and writes no cursor or pause once the phone left, or entered a family again, the same one
  included. What remains: a request to the relay whose check passed before the leave was marked
  may reach the relay after it, for the family left and made of what the phone held for that
  family, never of a family entered after; and a write of the database or the secure store
  (other than the cursor, the pause and a page) whose check passed lands after the forgetting
  only if a whole leave ran in the other isolate between that check and the statement after it.
- **A leave stopped in the middle** (lot 6e4). The phone writes a mark (`family_leaving` in
  `local_settings`) before it forgets anything, and clears it last. In between: the keys are
  deleted from the secure store, then one transaction clears `op_log`, the sending state, the
  cursor, the file marks, the relay and the space and writes the way "alone"
  (`Repository.forgetFamily`), then the phone takes its new device id. Every step is harmless to
  run again. An app stopped anywhere in between finds the mark at its next opening
  (`AppState.open`), reads no family while it is there, and runs the steps again: it never stays
  alone under the device id the family left knows, and it can join or recover that family again.
- **A new device id after leaving.** The phone takes a new device id when it leaves
  (`Repository.takeNewDevice`, the same change as after a restore, section 2.10), and keeps it in
  the secure store with the check of a restore. The old id stays in the membership log of the
  family left (an `add`, and a `remove` when an admin took the phone out), and a log holds an id
  once (section 2.5): with the old id the phone could neither join that family again by an
  invitation (`device already in the log`) nor recover it (`this phone is not in the log`). With
  a new id and new device keys it does both, as a new phone would, and an admin who wants the phone
  back after removing it invites it again.
- **What a family joined after leaving receives: nothing of the family left** (decision of the
  maintainer, lot 6e4). A space holds every home of the phone (ADR 0008), so every operation that
  waits in `op_log` when the phone leaves concerns that family: they are all deleted, unsent. The
  homes of the phone at that moment (the example home of the guide aside) are kept in
  `local_settings` as the homes of a family left (`Repository.leftHomes`). For those homes the
  phone writes no operation to `op_log` (a change made later, alone or in another family, stays on
  this phone), leaves their rows out of a snapshot of a space (`snapshot(forFamily: true)`; a
  backup keeps them) and does not send their files. The same goes for the rows with no home that
  the phone held at that moment (`family.member` and `family.settings`, the members of the family
  left; `Repository.leftFamilyRows`, also in `local_settings`): no operation, no row of a snapshot,
  and the operations of them kept in `pending` stay out too. So a family joined after, another one,
  gets neither the rows, nor the names, nor the photos of those homes, nor the members of the
  family left, by a batch or by a snapshot. In a family, `members()` leaves those members out as
  well (so they are not offered on "Who are you?", not assignable, and a task assigned to one reads
  as assigned to nobody); they come back as soon as a family gives them back. A member the family
  did not hold when the phone left (made and not synced yet) is not given back by it.
  The local data is not deleted or changed: rows and files stay as they are, and the rows keep
  the clocks and device ids of their writers. A home made after leaving is not one of them and
  goes to the next family. Joined or recovered, a family is read from its start (the cursor was
  cleared) and its rows are merged into the local ones field by field, by clock (section 1); a
  home of `leftHomes` (or a row of `leftFamilyRows`) that the family joined names in an operation
  applied here (the phone back in the family it left) is of that family again, and its changes are
  sent from then on. What waited in `op_log` when the phone left is never sent, and what was changed
  in the home while the phone was out is not sent as operations. **But the next snapshot the phone
  makes after it is back in that same family holds the whole local state of the home, including
  what changed during the leave**, since the home is no longer left out of it: it is the phone's
  own family, and the rows keep their clocks, so another phone that starts from that snapshot
  merges them field by field like any others.
- **The member of this phone and its family.** The member chosen on "Who are you?" (or given by
  the `add` record of a join) is bound to the space it was chosen in (`own_member_space` in
  `local_settings`); one chosen alone is bound to the first family entered after. Back in that
  family, it is kept; in another family, it no longer counts and "Who are you?" is asked again
  (`Repository.bindOwnMember`, called by `AppState.enterFamily`). Alone after leaving, it stays the
  member of this phone.
- **`last_seq` of a recovery after `410`.** A restored phone counts the batches of the lost
  phone on the relay to sign its `remove`. When the relay has dropped the first batches, the
  count starts from the `vv` of the latest snapshot (read only if it opens for this phone), then
  every page after its `covers`.
- **A snapshot signed by a removed device is refused** by every phone, as a batch of a device
  not in the log would be. After a recovery removes the lost phone, a snapshot that phone signed
  no longer serves: a phone that pulls from the start gets `SnapshotUnavailable` until another
  phone sends one. Whether such a snapshot stays valid, as the batches of a removed device stay
  valid up to its `last_seq`, is left to the external review.

### 2.10 With a Housecairn server

The server mode ([ADR 0010](adr/0010-three-ways-to-use-the-app.md)) sends the operations of
section 2.2, in clear, to the sync API of a Housecairn server: web ADR 0077 for the API and its
merge, web ADR 0078 for the sign-in, both in
[HouseCairn/housecairn#140](https://github.com/HouseCairn/housecairn/pull/140). Everything of
sections 1 and 2.2 holds; the differences are these.

- **The server's device id.** The server writes the edits made on the web as one device: 16
  random bytes, made once per instance, given by its `GET /api/v1/sync/info` as
  `server_device` in `b64`. Ties of HLC are broken by device id bytes (section 1), the server's
  included, the same on both sides.
- **Three numbers.** `seq` (section 2.3) numbers the batches of a device on a relay and is not
  used with a server. The server's position in the change feed of a home is `pos`, the phone's
  cursor, as `pos` is on a relay (section 3.3). The phone numbers each push to the server with
  `push`, per connection, so that a push sent twice runs once.
- **Ids** are unique on the server (section 2.2, `id_taken`). The deterministic ids are those
  of [ADR 0003](adr/0003-sync-protocol.md), with the exact names of its table, and the web
  computes the same ones.
- **File reference**: `{"file": uuid, "sha256": hex, "size": n, "type": "image/jpeg",
  "width": n, "height": n}`. `file` is a UUID made by the phone (instead of the 16 bytes of
  `blob`), there is no `key` since the server stores the file in clear, and `sha256` in
  lower-case hexadecimal names the bytes so that an upload sent twice is recognised. The file
  is uploaded before the push that references it, as with the relay. A phone keeps the form of
  the way it is in.
  **The upload** (lot 4c, [ADR 0012](adr/0012-files-with-a-server.md)): `PUT` of
  `/api/v1/sync/homes/{h}/files/{file}` with the bytes as the body (`application/octet-stream`)
  and the digest in the header `HC-Sha256`; `201` or `200` when taken, `400` `malformed` (digest
  missing or not the body's), `403` `forbidden`, `409` `file_conflict`, `413` `too_large` or
  `quota_exceeded`, `415` `unsupported_type`. `GET` of the same route gives the file the server
  keeps (its own re-encoded copy), `404` when it has none. There is no route to delete a file.
  A refusal is final for the file; `408`, `429` and `5xx` are tried again after a wait that
  doubles, six hours at most. The reference is an object on the wire and JSON text in the
  phone's column.
  **The fields that hold a file** with a server (lots 4c and 4d,
  [ADR 0013](adr/0013-more-files-with-a-server.md)): `rooms.photo` `image`,
  `projects.projectfile` `file`, `tasks.attachment` `file` (an image or a document), and,
  images only, `reports.report` `photo` and `stock.article` `label`. A reference the server
  gives for a file it made is named by the id of its row, has no `sha256`, and may have no
  `size` (the label of an article): the phone fetches it all the same. `content_type` and
  `size_bytes` of a file of a project or of an attachment are not sent (the server reads them
  in the reference).
- **`archived_at`**: owners only (section 2.2).
- **Tombstones are kept 400 days**, not forever as on the relay ([ADR 0003](adr/0003-sync-protocol.md)),
  and the changes of the feed as long. A cursor older than that gets 410 `cursor_expired`,
  and the phone starts again from the server's snapshot by the rule below.
- **An erased home** answers 410 `home_gone` on every route of that home: the phone erases it as
  a purge (section 2.2) and drops every operation of it.

**The operation on the wire** (lot 4b, `ServerTransport.wire`). The phone keeps `deleted_at` as
a field of its `put`s; the server takes a deletion only as `k: delete` or `k: restore`, so the
transport sends a `put` that sets `deleted_at` as a `delete` with the same clock (and the other
fields as a `put`), one that clears it alone as a `restore`, and drops `deleted_at: null` next
to other fields. The columns the server keeps for itself, `updated_at` and `created_at` (but on
`stock.article`, `stock.supplier`, `stock.movement` and `reports.report`, whose `created_at` it
takes), are not sent, nor the derived `visible_from` of `tasks.occurrence` (web
`SYNC_DERIVED`, recomputed on each side, ADR 0003 "Derived"): one of them makes the whole
operation `rejected` with `forbidden`. The fields of the real cost the server keeps (web ADR
0092: `unit_price` of `tasks.materialdraw`, `planned_labour` and `planned_material` of
`tasks.occurrence`) come in the changes and the snapshot like any field, with the server's clock,
and are kept in their columns (schema 13); the phone never writes them and never sends them, not
in a change, not when a row goes again after `410` (`serverOnlyFields`): one of them in a `put`
makes it `forbidden` too. The
device of the operations is the push's `device`, and their `sv` the push's. The `links` of
`rooms.item`, JSON text in the phone's column, go as a JSON list and come back as JSON text
(`ServerTransport.listFields`), as the file references and the credits of a photo go as objects:
the web keeps them in a `JSONField` checked by `validate_links`, and web v0.5.1 refuses text there
for the whole push (`400 malformed`, "links is not a valid value."), which held every item made
on the phone.

**A push refused** (lot 4b, `ServerTransport.push`). A push holds at most 200 operations of the
phone, 500 on the wire and 1 MiB of body (the server's `ops_per_push` and `push_bytes`); one
operation larger than that alone is kept aside as `too_large` without being sent. A push whose
answer never came, or that got `429` or a `5xx`, is sent again with the same number and the
same bytes, and nothing else. Any other refusal is final, and the server wrote nothing: `400`
(`malformed`, `too_large`; `sync_version` stops the phone instead), `409` (`push_conflict`,
`wrong_device`), `403` `sso_required`. The rule is the maintainer's (decision A, 2026-11-16):
"Envoi refusé définitivement par le serveur : découper l'envoi pour isoler la ou les opérations
fautives, envoyer le reste, mettre les fautives de côté avec un message ; rien n'est perdu en
silence." So the phone forgets the push it would have sent again, then:

- with `malformed` and the `index` of an operation, that operation is kept aside and the others
  are pushed again (another one may be at fault);
- otherwise the push is cut in two halves, each pushed under its own number, and so on until
  each refused push holds one operation, which is kept aside with the code;
- `push_conflict` is first sent once more under the next number, since it is about the number
  and not the operations; `wrong_device` and `sso_required` are about the push's device or the
  home's sign-in, so every half would be refused the same: all its operations are kept aside at
  once, the result the halving would reach.

An operation `rejected` in a push the server took is kept aside the same way, with its code.
What is kept aside leaves `op_log` for a list of this phone only (`local_settings`, never
synced): the app shows each change on its line, with the name of its row, the kind of row it
is, the reason in words and the server's own message when it gave one (`detail` of a `400`),
to be sent again (back to `op_log`, as it was made) or no longer sent. **After an update** that
changes how the phone writes operations for a server (`wireRevision` in
`lib/data/sync_repository.dart`, 1 for the links above), the first sync puts back in
`op_log`, once and as they were made, the changes of the list the server could not read
(`malformed`), so that what an older version could not send goes as the new one writes it,
with those refused as `invalid_reference` because a field of theirs names the row of one of
them (the photo of an item refused before it, which the server could not attach). A change
refused for any other reason (`clock_ahead`, `id_taken`, `forbidden`, `wrong_home`, another
`invalid_reference`…) stays aside as it is, until the person decides (maintainer's decision,
2026-11-20). One still refused is kept aside again by that push. The same step moves the
links a server sent before, which an older version kept in `extra`, to their column, unless
this phone wrote the links since. It is one transaction, the revision written last: an app
stopped in the middle changed nothing, and its next sync does it all. A change no longer
sent gives the row back the server's value at once (maintainer's decision, 2026-11-16): the
fields it wrote lose their clock while it is still the change's, and the phone reads the row
again in the server's snapshot of the home (the sync API has no route that reads one row, and
the phone does not keep the server's earlier values) and merges it by the field rules, which the
server's clocks then win; a row the server does not have goes from the phone as by rule 2 below.
Out of reach, the read waits for the next sync (`server_reread` in `local_settings`); a change
made since on the same field keeps its own clock and stays. The list goes when the phone leaves
the server.

`setAside` and the removal from `op_log` run in one transaction. A push stopped part way by `429`
or a `5xx` still keeps aside what was refused for good before the stop, and applies the fields
that lost; the rest waits in `op_log`.

**The homes of the phone sent to a server** (lot 4c, "keep this phone's homes" of
[ADR 0010](adr/0010-three-ways-to-use-the-app.md#moving-from-one-way-to-another)). The access asks
for the scope `homes.create` when the phone has homes (web ADR 0078; the person ticks *May create
homes* on the consent page). The phone first creates each of its homes that the access does not
list, with `POST /api/v1/sync/homes/` (`id`, `name`, `currency`, `hemisphere`; web
`docs/api/sync.md`, "Creating a home"): the same home sent again answers `200` and writes
nothing. Until all are created the phone changes nothing: a refusal (`403`
`cannot_create_homes`, `409` `id_taken`, `400` `malformed`) or no network leaves it alone, as it
was. Then, in one transaction, what waits in `op_log` for those homes is replaced by **one `put`
per row** with every field of the row and the latest clock among its fields: the server needs
the required fields of a new row in one operation, and a row whose fields were written at
several clocks would otherwise reach it in parts. The rows go **parents first** (a row after the
rows of the same homes its `*_id` fields name, then by the clock of their creation), since the
server refuses a reference to a row it does not have yet (`invalid_reference`); a row in a cycle
of references goes when no other is left, and a refusal of it is kept aside as any. The row of
the home is not sent: the server made it with its own clock; a home archived on the phone is
archived again, with a new clock, after the first sync gave the phone the clock of the creation
(`server_rearchive` in `local_settings`). Then the way and the address are stored and the sync
runs as any: a cut is taken up by the next one, which sends the same rows with the same ids and
clocks, so the server takes each once. The example home of the guide is never among them.

A home the access **lists already** (a phone back on a server it left, the home kept) is not
created again, and what waits in `op_log` for it is **not** rewritten: those are the changes made
on the phone since it left, each with the clock of its field, and they go as they are. Rewritten
into one `put` with the latest clock of the row, an older value of the phone would win a field
changed on the web in between (a room renamed on the web, its notes changed on the phone later:
the name would go back to the phone's).

**A home made on the phone in the third way** (lot 4c, second part). At each round, before the
rows go, the phone looks for a home of its own that is neither among the homes it last read of
the access nor among those gone; when there is one, it reads the list again and creates each
home still missing with `POST /api/v1/sync/homes/`, then queues its rows as above (one `put` per
row, parents first, the row of the home left out, `server_rearchive` for an archived one). The
example home of the guide is never sent, nor a home gone. A refusal (`403`
`cannot_create_homes`, any other `4xx`) is said on the line of the sync with the name of the
home; the operations of that home stay in `op_log`, held out of the push of the round, and the
next round tries again: nothing is lost. `429` and `5xx` stop the round as for a push. At the
opening, a phone on a server with no home does not make the first home of the first start: a
home of the phone goes to the server, so the person makes it.

**A phone restored from a backup** finds no copy of its device id in its secure store, which no
backup carries: it takes a new device id, the waiting changes go under it, and the push whose
answer never came is forgotten, since its bytes name the old id; the server answers a device id
of another connection still in use with `wrong_device`. The access to the server is not in the
backup either: the phone signs in again before it sends anything. **A phone that leaves the
family** (section 2.9) takes a new device id by the same change.

**Starting again after 410.** The phone keeps, per row and outside the row's fields (in its sync
tables, never synced), a mark **seen by the server**. It sets the mark when the row arrives in
the feed or in a snapshot, and when the result of a push for an operation of that row is
`applied`, `ignored` or `repaired`; a `rejected` result, or a push whose answer never came,
does not set it (sending the same push again with the same number gets the first answer, and
sets it then). After 410 the phone reads the snapshot, then for every row of the home it holds:

1. a row in the snapshot is merged field by field, as any incoming change, and gets the mark;
2. a row absent from the snapshot that has the mark was deleted, then purged, on the server: the
   phone deletes it and its local files, and drops the operations of it still waiting to be
   sent, a `restore` included; a long text so dropped goes to the "other version" list, and the
   app lists what it dropped, one line a row, except the reports: the server stops sending a
   member the reports they may not see when their view changes (it then answers 410), so the
   reports dropped in one restart make a single line, "What you can see in this home changed.
   This phone was updated.", whatever their number and their homes. Its children are not deleted with it: each follows its own rule.
   A child the server had seen is gone from the snapshot too, and goes by this rule; a child
   made on the phone and never sent goes by rule 3, and the server refuses it
   (`invalid_reference`, its parent being gone), so the phone keeps it aside with that reason,
   as any change the server refuses (below). Nothing the server never had is deleted in
   silence;
3. a row absent from the snapshot without the mark was made on the phone and never reached the
   server: the phone keeps it and sends it again as a `put` of every field with its clock;
4. operations still waiting for the rows of rules 1 and 3 are pushed as usual, and the server
   decides each field;
5. rows of the snapshot the phone did not have are added, tombstones included, and the cursor
   becomes the snapshot's `covers`.

So a phone back after more than 400 days cannot bring back what others deleted, and loses
nothing it made that the server never had. The one case the rule gets wrong: a push the server
applied whose answer was lost, never sent again within the 30 days the server keeps a push
number, and whose row someone else deleted and the purge then removed, comes back once by rule
3, and the person deletes it again.

**Plain HTTP between local addresses.** The rule is written once, in web ADR 0078 (section
"HTTPS, and plain HTTP between local addresses"), and this app applies the part it can see
before it sends anything: `http://` is allowed only when the address the person typed is an IP
literal that is not a public address by the rule of the web's `core.netguard.is_public`
(loopback, private networks, unique local IPv6, link-local, the shared space 100.64.0.0/10, the
documentation ranges; an IPv6 address that carries an IPv4 one judged by the IPv4 address).
A name, `.local` and `.home.arpa` included, needs `https://`: a name says nothing of where the
request goes, and a `.local` answer can be forged by anyone on the network. The server checks
the rest (the peer's address, through trusted proxies only). Every plain HTTP connection is
shown with the warning of ADR 0010.

## 3. Relay HTTP API

Base path `/v1`. Requests and answers are JSON unless stated `octet-stream`. Every answer
carries `HC-Protocol: 1`. All routes except `info`, space creation, auth, `GET /recovery/{id}`,
`POST /invites/{i}/claim`, the store callbacks and, on a gateway, `POST /v1/wake` need
`Authorization: Bearer <token>`; the token names one device of one space.

Codes common to the routes, left out of the tables below: a route with a token answers 401
without a valid token, and a route of one space (`/v1/spaces/{s}/…`) answers 403 to the token of
another space. A route that reads a JSON body answers 400 for a body it cannot read, or whose values are not of the form the route takes
(b64 of the right length, integers), and 413 for
one over the size the relay takes (the entitlement and store routes answer 400 for both); a
query value or a blob id that does not read is a 400 too. Every route but `GET /v1/info` and the
store callbacks answers 429 over a limit (section 3.6). Uploads of a space that is read only
answer 402 (section 3.5).

### 3.1 Discovery and authentication

| Method and path | Body | Answer |
| --- | --- | --- |
| `GET /v1/info` | | `{"protocols": [1], "features": […], "entitlement_required": bool, "push": {"apns": bool, "fcm": bool}, "limits": {…}}`; a push gateway (section 3.5) answers `{"protocols": [1], "features": ["wake"], "push", "limits"}`, without `entitlement_required` |
| `POST /v1/spaces` | `{"space", "genesis": record, "envelopes": [envelope], "push": optional}` | 201 `{"space"}`; 409 if the id exists, or if the recovery key of the genesis is already the one of another space; 400 for a body, a genesis or an envelope that is malformed, for more than 64 envelopes, or for a push target the relay refuses (section 3.5); 403 for a genesis or an envelope that does not verify (signer, signature, `prev`, type); 413 for a record over `record_bytes`, or for too many envelopes for one device and one epoch |
| `POST /v1/auth/challenge` | `{"space", "device"}` | `{"nonce": b64(32), "expires": unix}`; 404 for an unknown space |
| `POST /v1/auth/token` | `{"space", "device", "nonce", "sig": sign("hcauth1" || space || device || nonce)}` | `{"token", "expires_in": 3600}`; 400 for a field that is not b64 of its length; 401 for any refusal of a well-formed request (nonce unknown, used or expired, device unknown or removed, bad signature), with one answer for all |

### 3.2 Space

| Method and path | Body | Answer |
| --- | --- | --- |
| `GET /v1/spaces/{s}/head` | | `{"pos", "log": n, "epoch", "snapshot_covers", "oldest_pos", "usage": {…}, "entitlement": {…}}` |
| `GET /v1/spaces/{s}/log?after=n` | | `{"records": [...]}` |
| `POST /v1/spaces/{s}/log` | record | 201; 409 if `n` is not next, or if a `recovery` record sets the recovery key of another space; 403 for a record that does not verify (signer unknown, removed or not allowed to sign this type, signature, `prev`, type, space, a device or recovery key already in the log); 413 if an `add` goes over the devices of the space or the record is over `record_bytes`; 400 for a malformed record, an `epoch` record whose epoch is not the next one, or an `admin` record about a device unknown or removed |
| `POST /v1/spaces/{s}/keys` | `{"envelopes": [...]}` | 201 when at least one envelope is new to the relay; 200 when none is (all already stored, nothing created); 400, 403 (signer not an admin, or bad signature) or 413 (too many envelopes for one device and one epoch) for an envelope refused |
| `GET /v1/spaces/{s}/keys` | | envelopes for the calling device, every epoch |
| `DELETE /v1/spaces/{s}` | | 204; 403 unless the caller is an admin; erases everything at once |
| `GET /v1/recovery/{id}` (no token) | | `{"space"}` of the space whose current recovery key has the device id `id`; 404 otherwise. Added by lot 5b, so that the recovery code alone finds its space; `id` is derived from the seed (section 2.1) and the answer gives nothing the log does not already show. |

### 3.3 Data

| Method and path | Body | Answer |
| --- | --- | --- |
| `POST /v1/spaces/{s}/batches` | octet-stream batch | 201 `{"pos"}`; 200 with the same `pos` if the same `(device, seq)` and bytes exist; 409 if `(device, seq)` exists with other bytes; 403 for a batch of another device than the token's, of a removed device, of an epoch that is neither the current one nor the one before, or whose signature does not verify; 413 for a batch over the size the relay takes, or over the quota of the space; 400 for a batch that is malformed, whose header `space` is not the one of the route, or whose `epoch` is not a valid epoch |
| `GET /v1/spaces/{s}/batches?after=pos&limit=n` | | `{"batches": [{"pos", "data": b64}], "more": bool}`; 410 if `after < oldest_pos`: load the snapshot |
| `PUT /v1/spaces/{s}/snapshot` | octet-stream snapshot | 201; 200 for the same bytes of the same device already stored, nothing created; 403 for a snapshot that fails the same checks of the writer as a batch; 413 for a snapshot over the size the relay takes, or that leaves the space over its quota; 400 for a snapshot that is malformed, whose header `space` is not the one of the route, whose `epoch` is not a valid epoch, or whose `covers` is past the `pos` the relay has given |
| `GET /v1/spaces/{s}/snapshot` | | octet-stream, the one with the greatest `covers` (the most recent when two are equal); 404 when the space has no snapshot |
| `PUT /v1/spaces/{s}/blobs/{id}` | octet-stream blob | 201; 200 if the same bytes exist; 409 if it exists with other bytes; 413 over the size of a blob or over the quota; 400 for an id, a magic or a size that is not a blob's |
| `GET /v1/spaces/{s}/blobs/{id}` | | octet-stream; 404 if unknown |
| `GET /v1/spaces/{s}/blobs?after=id&limit=n` | | `{"blobs": [{"id", "size", "created": unix}], "more": bool}`, in id order |
| `DELETE /v1/spaces/{s}/blobs/{id}` | | 204; 404 if unknown |

The relay checks on a batch: magic and `v`, `space` matches the route, `device` matches the
token and is not removed, `epoch` is the current one or the one before it (rotation in
progress), signature, size and quota. It never decrypts. `pos` grows by one per accepted batch
of a space and never repeats.

Retention: the relay keeps the two snapshots with the greatest `covers` and serves the first, and
every batch with `pos` greater than the smaller of the two `covers`; it MAY drop the other batches
30 days after the newer of the two snapshots arrived. A snapshot whose `covers` is below those of
both kept is accepted (201) and deleted at once, so it is never served.

Blob format, upload order and deletion: section 2.9. The relay checks the magic and the size of
a blob, never its content. `usage` in `GET …/head` is `{"bytes": n, "limit": n}`, the sum of
the stored batches, snapshots and blobs of the space; the default limit is 2 GiB per space,
that is per family, all homes together ([ADR 0005](adr/0005-relay-server.md)).

### 3.4 Invitations

| Method and path | Body | Answer |
| --- | --- | --- |
| `POST /v1/invites` (inviter's token) | `{"invite", "proof", "expires"}` (`expires` optional, at most 15 min ahead; 15 min when absent) | 201; 400 for a malformed body, or an `expires` in the past or more than 15 min ahead; 403 if the caller is not an admin; 409 if the invitation id exists; 429 over the invitations of the day for the space (with `limit` and `retry_after`, section 3.6) |
| `POST /v1/invites/{i}/claim` (no token) | `{"proof", "nonce", "box"}` | 202; 404 if unknown, used or expired, or if the proof is not the invitation's (the same answer for all); 400 for a malformed body; 413 for a `box` over `invite_box_bytes`; one claim only |
| `GET /v1/invites/{i}` (inviter's token) | | `{"state": "waiting"}` only, or `{"state": "claimed", "nonce", "box"}`; 404 if the invitation is unknown, expired, or the one of another device |
| `DELETE /v1/invites/{i}` | | 204; 404 if unknown, expired, or the one of another device |

### 3.5 Push and entitlement

| Method and path | Body | Answer |
| --- | --- | --- |
| `PUT /v1/spaces/{s}/push` | `{"platform": "apns" or "fcm", "token", "sandbox": bool}`, or `{"platform": "unifiedpush", "endpoint", "keys": {"p256dh", "auth"}}` | 204; 400 for a target the relay refuses (a platform it does not know, a token or keys that are not of that platform, an endpoint that is not an https URL of a public push server on port 443) |
| `DELETE /v1/spaces/{s}/push` | | 204 |
| `POST /v1/spaces/{s}/entitlement` | `{"store": "apple", "jws"}` or `{"store": "google", "product", "token"}` | `{"state", "expires"}` |
| `POST /v1/stores/apple` | App Store Server Notification V2 | 200; 400 for a notification that does not verify; 404 when this relay does not take the store (it asks for no payment, or the store is not set up); 503 when the store cannot be reached |
| `POST /v1/stores/google` | Pub/Sub push of a Real-time developer notification | 200; 400 for a push that does not parse; 401 without an OIDC token; 403 when the OIDC token does not verify; 404 when this relay does not take the store (as above); 503 when the store cannot be reached |

Wake-up payloads carry nothing: APNs `{"aps": {"content-available": 1}}`, FCM a data message
with no key, UnifiedPush a Web Push message (RFC 8030, `aes128gcm` of RFC 8291) whose plaintext
is empty. A relay without push credentials MAY forward APNs and FCM to a push gateway with
`POST <gateway>/v1/wake {"platform", "token", "sandbox"}`; it wakes UnifiedPush itself.

**Push gateway** (`RELAY_MODE=gateway`). A gateway serves only `GET /v1/info` (section 3.1) and
`POST /v1/wake` with `{"platform": "apns" or "fcm", "token", "sandbox"}`, without a token of a
space, limited per address of a relay and per push token. It answers 204 with no content; 400 for
a body that does not parse, or a platform other than `apns` and `fcm`; 404 when it does not wake that
platform; 410 when the push service says the token is gone; 429 over the wake-ups of the hour for
that token, or over the requests of the hour from the address of the relay calling (with `limit`
and `retry_after`); 503 when the push service did not take the wake-up.

**UnifiedPush** (lot 6e4b, ADR 0019; the relay's side is `docs/unifiedpush.md` of the relay).
`GET /v1/info` adds `"unifiedpush": bool` to `push`, and `"vapid"`, the relay's VAPID public key
(RFC 8292; 87 characters, base64url of the uncompressed P-256 point) when it wakes UnifiedPush.
The app gives that key to the distributor when it registers (UnifiedPush for Android,
AND_3.1.0), then sends the endpoint the distributor gave and the keys of the subscription:
`p256dh`, the phone's P-256 public key (65 bytes, uncompressed point), and `auth`, its 16-byte
secret, both base64url without padding (section 1). The endpoint is a capability: it is never
logged, on either side.

**One target per device.** A `PUT` replaces the device's target wholly (an FCM token by an
endpoint, an endpoint by another when the person changes distributor, or back); the same
target sent again changes nothing. The channel is the app's choice: on Android UnifiedPush when
the phone has a distributor and the relay announces UnifiedPush with a key, FCM otherwise when
both have it; on iOS APNs. The app removes its target (`DELETE`) when it leaves the family,
before it forgets its keys. A wake-up starts one round of the sync and nothing else.

When `entitlement_required` is true and the space has no active entitlement, uploads answer
402; downloads stay open 30 days after expiry, then the space is deleted.

**Entitlement** (lot 7, [ADR 0006](adr/0006-subscription.md)). `entitlement` of
`GET /v1/spaces/{s}/head` is `{"required": bool, "state": "active" | "grace" | "expired" |
"refunded" | "none", "expires": iso | null, "delete_after": iso | null}`, dates in ISO 8601 UTC.
`delete_after` is the end of the read-only period, 30 days after the expiry or the refund (30
days after the creation for a space never paid for, on a relay that asks for payment), and `null`
while the state is `active` or `grace` or when `required` is false. A relay that asks for no
payment (`required` false, the default of a self-hosted one) makes no call to a store, says
`none`, answers no `402` and deletes nothing. `POST /v1/spaces/{s}/entitlement` takes
`{"store": "apple", "jws"}` (the `signedTransactionInfo` of StoreKit 2) or `{"store": "google",
"product": "familysync", "token"}`, and answers `200 {"state", "expires"}` with `state` one of
`active`, `grace`, `expired`, `refunded`; `400 bad_request` for a purchase that is not valid
(signature, bundle `app.housecairn.mobile`, environment, unknown product); `409 conflict` when the
same transaction (same hash) is already attached to **another** space; the same transaction again
for the same space answers `200` (a restore is idempotent); `503 unavailable` when the relay
cannot verify the purchase for now (the store cannot be reached, or is not set up on that
relay), and any other `5xx`, with or without the JSON of section 3.6 (a proxy's page in front
of a relay that restarts): the phone keeps the purchase unfinished at the store and sends it again by
itself;
`403` when the calling device is not one of the space, or the space was deleted meanwhile: the
purchase is refused, and the phone does not send it again by itself. The phone finishes the
transaction at the store only after that `200`. The phone sets neither `appAccountToken` nor
`obfuscatedAccountId`: the stores never learn the space.

What a phone does with a `402`: the batches, files and snapshots it could not send stay in its
queue, unchanged, and go once the space is paid; it goes on reading (`GET` routes stay open).
A `402` is not an error of the sync, and nothing the phone holds is deleted.

### 3.6 Errors and limits

Errors: `{"error": code, "detail": text}`, with `limit` and `retry_after` when they apply.
Codes: `bad_request` 400, `unauthorized` 401, `payment_required` 402, `forbidden` 403,
`not_found` 404, `conflict` 409, `gone` 410, `too_large` 413, `rate_limited` 429,
`unavailable` 503 (a store or a push service that did not take the call, section 3.5). A 405, 406
or 415 comes out as `bad_request`; any other status carries the code `server_error`. Limits are
announced in `GET /v1/info` and are the relay's choice; defaults in ADR 0005.

## 4. Versions

- **Wire**: the magic (`HCB1`, `HCS1`, `HCF1`) and the `v` of headers and records. A new
  construction is a new magic; phones read both during one major version of the app.
- **API**: the path `/v1`. Additions within v1 are new routes, new optional keys and new
  `features`; clients and relays MUST ignore keys they do not know. A change that breaks a
  client is `/v2`, served next to `/v1` for at least a year.
- **Schema**: `sv` in batches and snapshots and `min_sv` in the settings (ADR 0003). The relay
  never looks at `sv` beyond storing it.

**Rule of version 1.** Version 1 is frozen. Changing an existing byte format (sections 2.3 to
2.7, 2.9 and 5) or an existing route of section 3, in its form or in its meaning, is a version 2.
What the list above allows within version 1 stays allowed: new routes, new optional keys and new
`features`, which a client or a relay ignores when it does not know them. A change of schema
(`sv`) is not a change of protocol.

How a version is recognised, as the code does it today:

- **In the bytes**: the magic of a batch (`HCB1`), of a snapshot (`HCS1`) and of a file
  (`HCF1`), the `v` of their headers and of the records of the membership log, the version byte
  of a backup file (`HCBK`, then `1`) and the `1` of `hcinvite:1:`.
- **At the relay**: the path `/v1`, the list `protocols` of `GET /v1/info` (the app refuses a
  relay whose list lacks `1`: `RelayInfo.speaksV1`), and the header `HC-Protocol: 1` the relay
  puts on every answer. The app does not read that header today; it relies on `protocols`.
- A version 2 would be announced by the same means: new magics, a `2` in `protocols`, and `/v2`
  next to `/v1`.

## Not part of version 1

Taken from the code of `main`; nothing here is promised for version 1.

- **The external cryptographic review**, and so the readings marked "to be confirmed" in
  sections 2.1 to 2.9. In particular, whether a snapshot signed by a device removed later stays
  valid (end of section 2.9) is left to it.
- **Rotation of the epoch key by period.** Section 2.8 names a rotation period among the
  settings of the space; nothing in the app reads or writes it. The key changes when a device is
  removed, or when an admin phone repairs a rotation (section 2.5).
- **Uploading again a blob sent more than 7 days before its row** (section 2.9, "Order" and "a
  limit of this lot"): the rule is written, the sender does not do it.
- **A second version.** There is no second magic and no `/v2`; serving two versions side by
  side, as the list above says, has not been exercised.

## 5. Backup file

Not sent to the relay; defined here to be readable by other tools.

```
"HCBK" | u8 version = 1 | salt 16 bytes | u64 opslimit | u64 memlimit | stream header 24 bytes | chunks
```

Key = `pwhash(32, passphrase, salt, opslimit, memlimit, Argon2id13)`; defaults are libsodium's
`MODERATE` limits. Plaintext: a ZIP with `manifest.json` (format `housecairn-mobile-backup`,
version, app version, date, the list of homes with their id, name and archived state, SHA-256
and size of each entry), `data/<app>.json` (rows with `h`, every field and its clock,
tombstones included; `family.member` and `family.settings` without `h`) and
`files/<blob id>` (plaintext of each file). Chunks of 64 KiB of plaintext, as in section 2.4, the
last one tagged `FINAL`; no chunk has additional data (the salt and the limits are bound to the
key that opens them).

The ZIP as lot 5b2c writes and reads it (`lib/data/backup_repository.dart`; vector
`backup_content`, made by Python's `zipfile`):

- `manifest.json`: `{"format": "housecairn-mobile-backup", "version": 1, "app_version",
  "date"` (ISO 8601, UTC)`, "schema"` (the `sv` of the app)`, "homes": [{"id", "name",
  "archived"}], "entries": {"<name>": {"size", "sha256"}}}`; `entries` names every other entry
  of the ZIP, no more and no less.
- `data/<app>.json`: a JSON list of rows in the form of the snapshot (section 2.4):
  `{"t", "h", "id", "f": {"<field>": [value, hlc, device b64]}}`, `<app>` the part of `t`
  before the dot (`homes`, `rooms`, `tasks`, `stock`, `projects`, `reports`, `family`).
- `files/<blob id>`: `<blob id>` is the `file` of the reference (section 2.9).
- A reader refuses the whole file, before writing anything, when an entry is named otherwise,
  appears twice, is larger than its limit (20 MiB for a file, 64 MiB for the rest), or differs
  from the size or SHA-256 the manifest gives, and when a row or a field is not of the form above
  (the `id` and `h` of a row are checked even when it has no field). The sizes the entries
  declare are checked, one by one and together (2 GiB at most), before any entry is inflated,
  and no entry is inflated past the size it declares. A manifest without an integer `schema` is
  refused.
- A file whose `schema` is above the reader's own is read, but neither restored nor copied: the
  app is to be updated first (lot 5b2d).

Import: a **restore** writes every row with its clocks, as on the phone the export came from;
it is refused, with nothing written, when the phone holds or purged one of the file's homes.
An **import as a copy** adds one home of the file with new ids next to the existing ones: its
live rows only, written as changes of the importing phone, the deterministic ids (ADR 0003)
made again from the new ids, and a new `file` id for each file. A reference of a live row to a
row the file holds as deleted (or not at all) is never copied as it is: it becomes null when it
may be empty, otherwise the row is left out, and so are the rows that require it in turn; a
reference to a `family.member` keeps its id. Both run in one transaction.

The passphrase is prepared before `pwhash` as the `OpaqueString` profile of RFC 8265
(section 4.2) does for a password: every non-ASCII space (Unicode general category `Zs`) is
mapped to U+0020, then the text is normalized to Unicode NFC; `passphrase` is the UTF-8 bytes
of the result. The same passphrase typed with composed or decomposed accents (NFC or NFD, as
keyboards and systems differ) therefore opens the same file. An empty passphrase is refused.
The `FreeformClass` check of RFC 8264 (which refuses, for example, control characters) is not
applied: such characters are kept as typed.
