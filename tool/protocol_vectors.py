#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-only
"""Writes test/fixtures/protocol_vectors.json: test vectors of the byte formats of
docs/protocol.md (lot 5).

The vectors are made with PyNaCl, a binding of libsodium other than the app's, and
the key derivation and the padding with Python's own BLAKE2b and a few lines below,
so that the Dart code (test/protocol_vectors_test.dart) is checked against another
implementation and not against itself. The relay of lot 6 checks the same file.

Formats: the key envelope (2.6), the batch (2.3), the snapshot (2.4), the blob
(2.9) and the backup file (5); the subkeys of an epoch (2.1) and `pad`. Bytes are
lower-case hexadecimal. Each format has `valid` cases and `reject` cases: a reject
case is a valid case with one change (`flip`: the byte at that offset XOR 0x01;
`cut`: the bytes kept), and every reader MUST refuse it.

Keys and nonces are derived from fixed labels, so they are the same at every run;
the stream headers of `crypto_secretstream` and the ephemeral keys of the sealed
boxes are drawn at random by libsodium and cannot be fixed, so a new run gives
other bytes for the snapshot, the blob, the backup and the sealed key, with the same
checks. The committed file was made once:

    uv run --no-project --with pynacl==1.6.2 python tool/protocol_vectors.py \\
        test/fixtures/protocol_vectors.json

The section `backup_passphrase` (the preparation of the passphrase, section 5) was
added afterwards with `--add-only`, which reads the committed file and writes only
the sections it does not have yet, so that the others keep their bytes:

    uv run --no-project --with pynacl==1.6.2 python tool/protocol_vectors.py \\
        --add-only test/fixtures/protocol_vectors.json

The sections `record` (2.5), `invitation` (2.7) and `recovery_code` (lot 5b) were added the
same way. Their bytes are fixed: Ed25519 signatures and the aead of a given nonce are
deterministic. The section `backup_content` (section 5 with a ZIP made by Python's `zipfile`,
lot 5b2c) was added the same way; its bytes change at each run, as the backup's do. The
section `record` was made again once the `epoch` record gained its key check `kc`, with
`--add-only --replace record`, which writes that section again in its place and keeps the
bytes of every other.
"""

import argparse
import base64
import hashlib
import json
import struct
import sys
import unicodedata

import nacl
import nacl.bindings as sb
import nacl.public
import nacl.pwhash.argon2id
import nacl.signing

CHUNK = 65536


def label(name: str, size: int = 32) -> bytes:
    """Fixed test bytes: BLAKE2b of a label."""
    return hashlib.blake2b(b"housecairn test vector: " + name.encode(), digest_size=size).digest()


def b64(data: bytes) -> str:
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode()


def kdf(key: bytes, subkey_id: int, ctx: str, size: int = 32) -> bytes:
    """crypto_kdf_derive_from_key, written out: BLAKE2b keyed by the key, salt =
    u64le(id) || 8 zero bytes, personal = ctx || 8 zero bytes."""
    assert len(ctx) == 8
    salt = struct.pack("<Q", subkey_id) + bytes(8)
    person = ctx.encode() + bytes(8)
    return hashlib.blake2b(b"", digest_size=size, key=key, salt=salt, person=person).digest()


def pad(data: bytes, block: int) -> bytes:
    """sodium_pad: 0x80 then zeros up to the next multiple of block (at least one
    byte is added)."""
    size = (len(data) // block + 1) * block
    return data + b"\x80" + bytes(size - len(data) - 1)


def stream_chunks(key: bytes, plaintext: bytes, first_ad: bytes, header_out: list) -> bytes:
    state = sb.crypto_secretstream_xchacha20poly1305_state()
    header = sb.crypto_secretstream_xchacha20poly1305_init_push(state, key)
    header_out.append(header)
    out = b""
    offset = 0
    first = True
    while True:
        end = min(offset + CHUNK, len(plaintext))
        last = end == len(plaintext)
        tag = (
            sb.crypto_secretstream_xchacha20poly1305_TAG_FINAL
            if last
            else sb.crypto_secretstream_xchacha20poly1305_TAG_MESSAGE
        )
        out += sb.crypto_secretstream_xchacha20poly1305_push(
            state, plaintext[offset:end], first_ad if first else None, tag
        )
        first = False
        offset = end
        if offset >= len(plaintext):
            return out


class Device:
    def __init__(self, name: str):
        self.id = label(name + " id", 16)
        self.sign = nacl.signing.SigningKey(label(name + " sign seed"))
        self.box = nacl.public.PrivateKey(label(name + " box secret"))

    def json(self) -> dict:
        return {
            "id": self.id.hex(),
            "sign_seed": bytes(self.sign).hex(),
            "sign_pk": bytes(self.sign.verify_key).hex(),
            "sign_sk": (bytes(self.sign) + bytes(self.sign.verify_key)).hex(),
            "box_pk": bytes(self.box.public_key).hex(),
            "box_sk": bytes(self.box).hex(),
        }


class _Seeded:
    def __init__(self, id_: bytes, sign_seed: bytes, box_seed: bytes):
        self.id = id_
        self.sign = nacl.signing.SigningKey(sign_seed)
        # crypto_box_seed_keypair: the secret key is the first 32 bytes of
        # SHA-512 of the seed.
        pk, sk = sb.crypto_box_seed_keypair(box_seed)
        self.box = nacl.public.PrivateKey(sk)
        assert bytes(self.box.public_key) == pk


def recovery_member(seed: bytes) -> _Seeded:
    """The recovery member of a seed: kdf(seed, 1|2|3, "hcrecov_")."""
    return _Seeded(kdf(seed, 3, "hcrecov_", 16), kdf(seed, 1, "hcrecov_"), kdf(seed, 2, "hcrecov_"))


def signed(device: Device, body: bytes) -> bytes:
    return body + device.sign.sign(body).signature


def envelope(space: bytes, epoch: int, key: bytes, to: Device, by: Device) -> dict:
    sealed = nacl.public.SealedBox(to.box.public_key).encrypt(key)
    message = b"hckey1" + space + struct.pack(">I", epoch) + to.id + sealed
    return {
        "epoch": epoch,
        "device": b64(to.id),
        "sealed": b64(sealed),
        "by": b64(by.id),
        "sig": b64(by.sign.sign(message).signature),
    }


def batch(space, epoch_key, epoch, device: Device, seq, sv, ops, nonce) -> tuple[bytes, bytes]:
    header = json.dumps(
        {"v": 1, "space": b64(space), "epoch": epoch, "device": b64(device.id), "seq": seq, "sv": sv},
        separators=(",", ":"),
    ).encode()
    ad = b"HCB1" + struct.pack(">H", len(header)) + header
    plaintext = pad(json.dumps({"ops": ops}, separators=(",", ":"), ensure_ascii=False).encode(), 1024)
    key = kdf(epoch_key, 1, "hcbatch_")
    ciphertext = sb.crypto_aead_xchacha20poly1305_ietf_encrypt(plaintext, ad, nonce, key)
    return signed(device, ad + nonce + ciphertext), header


def snapshot(space, epoch_key, epoch, device: Device, covers, vv, sv, plaintext) -> bytes:
    header = json.dumps(
        {"v": 1, "space": b64(space), "epoch": epoch, "device": b64(device.id), "covers": covers,
         "vv": vv, "sv": sv},
        separators=(",", ":"),
    ).encode()
    key = kdf(epoch_key, 2, "hcsnap__")
    # The first chunk's additional data is every byte before it, the stream
    # header included, so the header is made first.
    state = sb.crypto_secretstream_xchacha20poly1305_state()
    stream_header = sb.crypto_secretstream_xchacha20poly1305_init_push(state, key)
    before = b"HCS1" + struct.pack(">H", len(header)) + header + stream_header
    out = b""
    offset = 0
    first = True
    while True:
        end = min(offset + CHUNK, len(plaintext))
        last = end == len(plaintext)
        tag = (
            sb.crypto_secretstream_xchacha20poly1305_TAG_FINAL
            if last
            else sb.crypto_secretstream_xchacha20poly1305_TAG_MESSAGE
        )
        out += sb.crypto_secretstream_xchacha20poly1305_push(
            state, plaintext[offset:end], before if first else None, tag
        )
        first = False
        offset = end
        if offset >= len(plaintext):
            break
    return signed(device, before + out)


def blob(space, blob_id, key, data) -> bytes:
    headers: list = []
    chunks = stream_chunks(key, pad(data, CHUNK), b"HCF1" + space + blob_id, headers)
    return b"HCF1" + headers[0] + chunks


# Unicode general category Zs, U+0020 excepted.
NON_ASCII_SPACES = "\u00a0\u1680" + "".join(chr(c) for c in range(0x2000, 0x200B)) + "\u202f\u205f\u3000"


def prepare_passphrase(text: str) -> bytes:
    """Section 5, after RFC 8265 OpaqueString: non-ASCII spaces to U+0020, then NFC,
    then UTF-8. Empty is refused."""
    assert all(unicodedata.category(c) == "Zs" for c in NON_ASCII_SPACES)
    mapped = "".join(" " if c in NON_ASCII_SPACES else c for c in text)
    out = unicodedata.normalize("NFC", mapped)
    if not out:
        raise ValueError("empty passphrase")
    return out.encode("utf-8")


def backup(passphrase: str, salt: bytes, ops: int, mem: int, plaintext: bytes) -> tuple[bytes, bytes]:
    key = nacl.pwhash.argon2id.kdf(32, prepare_passphrase(passphrase), salt, opslimit=ops, memlimit=mem)
    headers: list = []
    chunks = stream_chunks(key, plaintext, b"", headers)
    head = b"HCBK" + bytes([1]) + salt + struct.pack(">QQ", ops, mem)
    return head + headers[0] + chunks, key


def filler(name: str, size: int) -> bytes:
    """size bytes of a deterministic, non-repeating text."""
    out = b""
    i = 0
    while len(out) < size:
        out += hashlib.sha256(f"{name} {i}".encode()).hexdigest().encode()
        i += 1
    return out[:size]


def flip_b64(text: str, offset: int) -> str:
    data = bytearray(base64.urlsafe_b64decode(text + "=" * (-len(text) % 4)))
    data[offset] ^= 1
    return b64(bytes(data))


def flip(offset: int, why: str) -> dict:
    return {"why": why, "flip": offset}


def cut(length: int, why: str) -> dict:
    return {"why": why, "cut": length}


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("output")
    parser.add_argument("--add-only", action="store_true",
                        help="keep the sections of the existing file, write only the missing ones")
    parser.add_argument("--replace", action="append", default=[], metavar="SECTION",
                        help="with --add-only, also write SECTION again, in its place")
    args = parser.parse_args()

    space = label("space id", 16)
    other_space = label("other space id", 16)
    admin = Device("admin device")
    member = Device("member device")
    epoch_key = label("epoch 1 key")
    epoch_key_2 = label("epoch 2 key")

    vectors: dict = {
        "about": (
            "Test vectors of docs/protocol.md, made by tool/protocol_vectors.py with PyNaCl "
            f"{nacl.__version__}. Bytes are hexadecimal. A reject case is a valid case with one "
            "change: 'flip' = the byte at that offset XOR 0x01, 'cut' = only that many bytes kept."
        ),
        "space": space.hex(),
        "other_space": other_space.hex(),
        "devices": {"admin": admin.json(), "member": member.json()},
    }

    # Section 2.1: the subkeys of an epoch.
    vectors["epochs"] = [
        {
            "epoch": e,
            "key": k.hex(),
            "batch_key": kdf(k, 1, "hcbatch_").hex(),
            "snapshot_key": kdf(k, 2, "hcsnap__").hex(),
        }
        for e, k in ((1, epoch_key), (2, epoch_key_2))
    ]
    vectors["pad"] = [
        {"block": block, "data": data.hex(), "padded": pad(data, block).hex()}
        for block, data in ((1024, b""), (1024, b"x" * 1023), (1024, b"x" * 1024), (16, b"abc"))
    ]

    # Section 2.6: the key envelope, for the member, by the admin.
    env = envelope(space, 1, epoch_key, member, admin)
    signed_bytes = (
        b"hckey1" + space + struct.pack(">I", 1) + member.id + base64.urlsafe_b64decode(env["sealed"] + "==")
    )
    vectors["envelope"] = {
        "valid": [{"envelope": env, "signed": signed_bytes.hex(), "epoch_key": epoch_key.hex(),
                   "for": "member", "by": "admin"}],
        # A reject case replaces the fields of "set" in the valid envelope.
        "reject": [
            {"why": "signature changed", "set": {"sig": flip_b64(env["sig"], 0)}},
            {"why": "sealed key changed", "set": {"sealed": flip_b64(env["sealed"], 40)}},
            {"why": "epoch changed", "set": {"epoch": 2}},
            {"why": "for another device", "set": {"device": b64(admin.id)}},
        ],
    }

    # Section 2.3: the batch.
    ops = [
        {"t": "homes.home", "h": "5b7e3f0a-8d2c-4e51-9f6a-0c1d2e3f4a5b", "id": "5b7e3f0a-8d2c-4e51-9f6a-0c1d2e3f4a5b",
         "k": "put", "c": "0193a1b2c3d40001", "f": {"name": "Example home"}},
        {"t": "tasks.task", "h": "5b7e3f0a-8d2c-4e51-9f6a-0c1d2e3f4a5b", "id": "8f0c1a2b-3c4d-4e5f-8a6b-7c8d9e0f1a2b",
         "k": "put", "c": "0193a1b2c3d40002",
         "f": {"title": "Change the smoke alarm battery — été", "repeat_mode": "fixed", "amount": "12.50"}},
    ]
    batch_bytes, batch_header = batch(space, epoch_key, 1, member, 1, 13, ops, label("batch nonce", 24))
    header_end = 6 + len(batch_header)
    vectors["batch"] = {
        "valid": [{
            "bytes": batch_bytes.hex(), "header": batch_header.decode(), "signer": "member", "epoch": 1,
            "nonce": label("batch nonce", 24).hex(), "ops": ops, "plaintext_padded_length": 1024,
        }],
        "reject": [
            flip(0, "magic"),
            flip(10, "header byte"),
            flip(header_end + 2, "nonce byte"),
            flip(header_end + 24 + 5, "ciphertext byte"),
            flip(len(batch_bytes) - 1, "signature byte"),
            cut(len(batch_bytes) - 1, "signature cut"),
        ],
        "reject_context": [
            {"why": "checked as another space", "space": other_space.hex()},
            {"why": "signed by another device", "signer": "admin"},
            {"why": "under another epoch key", "epoch_key": epoch_key_2.hex()},
        ],
    }

    # Section 2.4: the snapshot, one chunk and two.
    member_b64 = b64(member.id)
    lines = [
        json.dumps({"t": "homes.home", "h": "5b7e3f0a-8d2c-4e51-9f6a-0c1d2e3f4a5b",
                    "id": "5b7e3f0a-8d2c-4e51-9f6a-0c1d2e3f4a5b",
                    "f": {"name": ["Example home", "0193a1b2c3d40001", member_b64]}}, separators=(",", ":")),
        json.dumps({"t": "family.settings", "id": "00000000-0000-4000-8000-000000000001",
                    "f": {"min_sv": [13, "0193a1b2c3d40001", member_b64]}}, separators=(",", ":")),
    ]
    small = ("\n".join(lines) + "\n").encode()
    large = filler("snapshot", CHUNK + 1000)
    snapshots = []
    for name, plaintext in (("small", small), ("two chunks", large)):
        data = snapshot(space, epoch_key, 1, member, 42, {member_b64: 7}, 13, plaintext)
        snapshots.append({
            "name": name, "bytes": data.hex(), "signer": "member", "epoch": 1,
            "plaintext": plaintext.hex() if name == "small" else None,
            "plaintext_sha256": hashlib.sha256(plaintext).hexdigest(),
            "plaintext_length": len(plaintext),
        })
    snap = bytes.fromhex(snapshots[0]["bytes"])
    snap_header_len = struct.unpack(">H", snap[4:6])[0]
    snap_chunks = 6 + snap_header_len + 24
    big = bytes.fromhex(snapshots[1]["bytes"])
    big_chunks = 6 + struct.unpack(">H", big[4:6])[0] + 24
    vectors["snapshot"] = {
        "valid": snapshots,
        "reject": [
            {**flip(8, "header byte"), "case": 0},
            {**flip(6 + snap_header_len + 3, "stream header byte"), "case": 0},
            {**flip(snap_chunks + 3, "ciphertext byte"), "case": 0},
            {**flip(len(snap) - 3, "signature byte"), "case": 0},
            # The first chunk kept, then signed again by its device: the
            # signature holds, the missing FINAL chunk must be caught.
            {**cut(big_chunks + CHUNK + 17, "cut before the FINAL chunk, signed again"), "case": 1,
             "resign": "member"},
        ],
    }

    # Section 2.9: the blob, one chunk and two.
    blob_key = label("blob key")
    blob_id = label("blob id", 16)
    other_blob_id = label("other blob id", 16)
    small_file = b"%PDF-1.7 a small file\n"
    large_file = filler("blob", CHUNK + 500)
    blobs = []
    for name, data, bid in (("small", small_file, blob_id), ("two chunks", large_file, other_blob_id)):
        blobs.append({
            "name": name, "id": bid.hex(), "key": blob_key.hex(), "size": len(data),
            "bytes": blob(space, bid, blob_key, data).hex(),
            "file": data.hex() if name == "small" else None,
            "file_sha256": hashlib.sha256(data).hexdigest(),
        })
    two = bytes.fromhex(blobs[1]["bytes"])
    vectors["blob"] = {
        "valid": blobs,
        "reject": [
            {**flip(1, "magic"), "case": 0},
            {**flip(10, "stream header byte"), "case": 0},
            {**flip(28 + 100, "ciphertext byte"), "case": 0},
            {**cut(28 + CHUNK + 17, "cut before the FINAL chunk"), "case": 1, "size": 100},
            {**cut(len(two) - 1, "last chunk cut"), "case": 1},
        ],
        "reject_context": [
            {"why": "checked against another blob id (swapped blobs)", "case": 0, "id": other_blob_id.hex()},
            {"why": "checked against another space", "case": 0, "space": other_space.hex()},
            {"why": "another size than its reference", "case": 0, "size": len(small_file) + 1},
            {"why": "another size than its reference", "case": 0, "size": len(small_file) - 1},
        ],
    }

    # Section 5: the backup file, MODERATE limits, and a larger one with
    # INTERACTIVE limits so that the test stays fast.
    passphrase = "correct horse battery staple, été"
    backups = []
    for name, ops_, mem_, plaintext in (
        ("moderate", nacl.pwhash.argon2id.OPSLIMIT_MODERATE, nacl.pwhash.argon2id.MEMLIMIT_MODERATE,
         b"PK\x05\x06" + bytes(18)),
        ("interactive, two chunks", nacl.pwhash.argon2id.OPSLIMIT_INTERACTIVE,
         nacl.pwhash.argon2id.MEMLIMIT_INTERACTIVE, filler("backup", CHUNK + 10)),
    ):
        salt = label("backup salt " + name, 16)
        data, key = backup(passphrase, salt, ops_, mem_, plaintext)
        backups.append({
            "name": name, "passphrase": passphrase, "salt": salt.hex(), "opslimit": ops_, "memlimit": mem_,
            "key": key.hex(), "bytes": data.hex(),
            "plaintext": plaintext.hex() if len(plaintext) < 100 else None,
            "plaintext_sha256": hashlib.sha256(plaintext).hexdigest(),
            "plaintext_length": len(plaintext),
        })
    vectors["backup"] = {
        "valid": backups,
        "reject": [
            {**flip(0, "magic"), "case": 1},
            {**flip(4, "version"), "case": 1},
            {**flip(7, "salt byte: another key, read as a wrong passphrase"), "case": 1},
            {**flip(5 + 16 + 7, "opslimit: another key, read as a wrong passphrase"), "case": 1},
            {**flip(61 + 5, "first chunk byte, read as a wrong passphrase"), "case": 1},
            {**flip(61 + CHUNK + 17 + 5, "second chunk byte"), "case": 1},
            {**cut(61 + CHUNK + 17, "cut before the FINAL chunk"), "case": 1},
        ],
        "reject_context": [
            {"why": "wrong passphrase", "case": 1, "passphrase": "correct horse battery staple, ete"},
        ],
    }

    # Section 5: the preparation of the passphrase. The typed text is given as
    # UTF-8 hex too, since an editor may normalize the JSON string itself.
    ops_i, mem_i = nacl.pwhash.argon2id.OPSLIMIT_INTERACTIVE, nacl.pwhash.argon2id.MEMLIMIT_INTERACTIVE
    salt = label("backup passphrase salt", 16)
    composed = unicodedata.normalize("NFC", "Hélène, à l'été")
    typed = [
        ("composed accents (NFC)", composed),
        ("decomposed accents (NFD)", unicodedata.normalize("NFD", composed)),
        ("no-break space and NFD", unicodedata.normalize("NFD", "Hélène,\u00a0à l'été")),
        ("ideographic and narrow no-break spaces", "Hélène,\u3000à\u202fl'été"),
    ]
    assert typed[0][1] != typed[1][1]
    cases = []
    for name, text in typed:
        prepared = prepare_passphrase(text)
        key = nacl.pwhash.argon2id.kdf(32, prepared, salt, opslimit=ops_i, memlimit=mem_i)
        cases.append({"name": name, "text_utf8": text.encode("utf-8").hex(), "prepared": prepared.hex(),
                      "key": key.hex()})
    assert len({c["key"] for c in cases}) == 1, "every case must give the same key"
    vectors["backup_passphrase"] = {
        "about": "Section 5: non-ASCII spaces to U+0020, NFC, UTF-8 (RFC 8265 OpaqueString); "
                 "every case gives the same key",
        "salt": salt.hex(), "opslimit": ops_i, "memlimit": mem_i,
        "valid": cases,
        "reject": [{"why": "empty passphrase", "text_utf8": ""}],
    }

    # Section 2.5: a membership log (lot 5b). Records are signed as the bytes
    # they are; Ed25519 signatures are deterministic, so every byte is fixed.
    recovery = recovery_member(label("recovery seed"))

    def record(n: int, prev: bytes | None, rtype: str, by: Device, extra: dict) -> dict:
        fields = {"v": 1, "space": b64(space), "n": n}
        if prev is not None:
            fields["prev"] = b64(hashlib.blake2b(prev, digest_size=32).digest())
        fields.update({"type": rtype, "by": b64(by.id), "c": "0193a1b2c3d40000"})
        fields.update(extra)
        payload = json.dumps(fields, separators=(",", ":")).encode()
        return {"payload": b64(payload), "sig": b64(by.sign.sign(payload).signature)}

    def device_json(d) -> dict:
        return {"id": b64(d.id), "sign_pk": b64(bytes(d.sign.verify_key)), "box_pk": b64(bytes(d.box.public_key))}

    def payload_of(r: dict) -> bytes:
        return base64.urlsafe_b64decode(r["payload"] + "=" * (-len(r["payload"]) % 4))

    home = "5b7e1f00-0000-4000-8000-000000000001"
    log = [record(0, None, "genesis", admin, {"device": device_json(admin), "recovery": device_json(recovery)})]
    log.append(record(1, payload_of(log[0]), "add", admin,
                      {"device": device_json(member), "member": "0b7f2e3c-1d4a-4c8e-9f10-2a3b4c5d6e7f"}))
    log.append(record(2, payload_of(log[1]), "remove", admin, {"device": b64(member.id), "last_seq": 3}))
    # An `epoch` record names its key by `kc` = kdf(E[e], 3, "hcepoch_").
    epoch_key_3 = label("epoch 3 key")
    kc_2 = b64(kdf(epoch_key_2, 3, "hcepoch_"))
    kc_3 = b64(kdf(epoch_key_3, 3, "hcepoch_"))
    log.append(record(3, payload_of(log[2]), "epoch", admin, {"epoch": 2, "kc": kc_2}))
    log.append(record(4, payload_of(log[3]), "purge", admin, {"home": home}))
    # Signed by the member, who is not an admin, placed right after record 1.
    purge_by_member = record(2, payload_of(log[1]), "purge", member, {"home": home})
    epoch_by_recovery = record(4, payload_of(log[3]), "epoch", recovery, {"epoch": 3, "kc": kc_3})
    epoch_decimal = record(3, payload_of(log[2]), "epoch", admin, {"epoch": 2.0, "kc": kc_2})
    epoch_without_kc = record(3, payload_of(log[2]), "epoch", admin, {"epoch": 2})
    flipped = bytearray(payload_of(log[1]))
    flipped[30] ^= 1
    vectors["record"] = {
        "about": "Section 2.5: a valid log of five records (genesis, add, remove, epoch, purge); each "
                 "reject case is a log that MUST be refused at its last record",
        "recovery": {"id": recovery.id.hex(), "sign_pk": bytes(recovery.sign.verify_key).hex(),
                     "box_pk": bytes(recovery.box.public_key).hex()},
        "valid": {"log": log, "state": {"epoch": 2, "removed": {b64(member.id): 3}, "purged": [home]}},
        "reject": [
            {"why": "purge signed by a member who is not an admin", "log": log[:2] + [purge_by_member]},
            {"why": "changed byte of a payload", "log": [log[0], {"payload": b64(bytes(flipped)), "sig": log[1]["sig"]}]},
            {"why": "record placed after one it does not follow (prev)", "log": [log[0], log[2]]},
            {"why": "record of another space", "log": [log[0]], "space": other_space.hex()},
            {"why": "epoch written as a decimal (2.0)", "log": log[:3] + [epoch_decimal]},
            {"why": "epoch record without kc", "log": log[:3] + [epoch_without_kc]},
        ],
        "epoch_check": [
            {"epoch": e, "key": k.hex(), "kc": kdf(k, 3, "hcepoch_").hex()}
            for e, k in ((2, epoch_key_2), (3, epoch_key_3))
        ],
        "valid_more": [
            {"why": "the recovery key is an admin", "log": log[:4] + [epoch_by_recovery]},
        ],
    }

    # Section 2.7: an invitation. The nonce is fixed; aead is deterministic.
    secret = label("invitation secret")
    invite_id = label("invitation id", 16)
    qr = {"r": "https://relay.example.com", "s": b64(space), "i": b64(invite_id), "k": b64(secret),
          "p": b64(bytes(admin.sign.verify_key))}
    text = "hcinvite:1:" + b64(json.dumps(qr, separators=(",", ":")).encode())
    proof = hashlib.blake2b(b"hcclaim" + invite_id, digest_size=32, key=secret).digest()
    request_key = kdf(secret, 1, "hcinvite")
    request = json.dumps({"sign_pk": b64(bytes(member.sign.verify_key)), "box_pk": b64(bytes(member.box.public_key)),
                          "device": b64(member.id), "name": "Sam"}, separators=(",", ":")).encode()
    nonce = label("invitation nonce", 24)
    box = sb.crypto_aead_xchacha20poly1305_ietf_encrypt(request, invite_id, nonce, request_key)
    code_hash = hashlib.blake2b(bytes(admin.sign.verify_key) + bytes(member.sign.verify_key)
                                + bytes(member.box.public_key), digest_size=32, key=secret).digest()
    vectors["invitation"] = {
        "about": "Section 2.7: the QR text, the proof, the key and box of the request, the six-digit "
                 "code (first 4 bytes big-endian, modulo 1 000 000)",
        "text": text, "secret": secret.hex(), "invite": invite_id.hex(), "proof": proof.hex(),
        "request_key": request_key.hex(), "request": request.hex(), "nonce": nonce.hex(), "box": box.hex(),
        "code": f"{struct.unpack('>I', code_hash[:4])[0] % 1000000:06d}",
        "reject": [
            {"why": "changed byte of the box", "flip": 0},
            {"why": "changed byte of the tag", "flip": len(box) - 1},
        ],
    }

    # The recovery code (ADR 0004): seed, checksum, text and the keys of it.
    seed = label("recovery seed")
    checksum = hashlib.blake2b(b"hcrcode1" + seed, digest_size=32).digest()[:3]
    encoded = base64.b32encode(seed + checksum).decode()
    vectors["recovery_code"] = {
        "about": "The recovery code: 32-byte seed and 3 bytes of checksum in base32 (RFC 4648), 8 "
                 "groups of 7; keys and id by kdf(seed, 1|2|3, \"hcrecov_\")",
        "seed": seed.hex(), "text": "-".join(encoded[i:i + 7] for i in range(0, 56, 7)),
        "id": recovery.id.hex(), "sign_pk": bytes(recovery.sign.verify_key).hex(),
        "box_pk": bytes(recovery.box.public_key).hex(),
        "reject": [{"why": "a wrong character", "text": "-".join(
            (("B" if encoded[0] == "A" else "A") + encoded[1:])[i:i + 7] for i in range(0, 56, 7))}],
    }

    # Section 5 with content (lot 5b2c): a backup file whose plaintext is the ZIP of the
    # export, made here with Python's zipfile, so that the app's reader and its import are
    # checked against another writer: one home, one room, one photo of it with its file.
    import io
    import zipfile
    home_id, room_id, photo_id = ("5f0e6a3c-2b1d-4e8f-9a7b-6c5d4e3f2a1b",
                                  "7a6b5c4d-3e2f-4a1b-8c9d-0e1f2a3b4c5d",
                                  "9e8d7c6b-5a4f-4e3d-8c2b-1a0f9e8d7c6b")
    writer = b64(label("backup content device", 16))
    hlc_home, hlc_room, hlc_photo = "019a0b1c2d3e0000", "019a0b1c2d3e0001", "019a0b1c2d3e0002"
    image = filler("backup content photo", 300)
    blob_id = "3c2b1a09-8f7e-4d6c-9b5a-4f3e2d1c0b9a"
    reference = json.dumps({"file": blob_id, "sha256": hashlib.sha256(image).hexdigest(),
                            "size": len(image), "type": "image/jpeg"}, separators=(",", ":"))

    def snapshot_row(t: str, h: str, row_id: str, hlc: str, fields: dict) -> dict:
        return {"t": t, "h": h, "id": row_id, "f": {k: [v, hlc, writer] for k, v in fields.items()}}

    data = {
        "data/homes.json": [snapshot_row("homes.home", home_id, home_id, hlc_home, {
            "name": "Example house", "currency": "EUR", "hemisphere": "north",
            "created_at": hlc_home})],
        "data/rooms.json": [
            snapshot_row("rooms.room", home_id, room_id, hlc_room, {
                "name": "Kitchen", "kind": "kitchen", "position": 0, "created_at": hlc_room}),
            snapshot_row("rooms.photo", home_id, photo_id, hlc_photo, {
                "room_id": room_id, "category": "general", "caption": "Tap", "image": reference,
                "created_at": hlc_photo}),
        ],
    }
    entries = {name: json.dumps(rows, separators=(",", ":")).encode() for name, rows in data.items()}
    entries[f"files/{blob_id}"] = image
    manifest = {
        "format": "housecairn-mobile-backup", "version": 1, "app_version": "0.0.0",
        "date": "2026-12-01T00:00:00.000Z", "schema": 14,
        "homes": [{"id": home_id, "name": "Example house", "archived": False}],
        "entries": {name: {"size": len(b), "sha256": hashlib.sha256(b).hexdigest()}
                    for name, b in entries.items()},
    }
    buffer = io.BytesIO()
    with zipfile.ZipFile(buffer, "w", zipfile.ZIP_DEFLATED) as zf:
        for name, b in [("manifest.json", json.dumps(manifest).encode()), *entries.items()]:
            info = zipfile.ZipInfo(name, date_time=(2026, 12, 1, 0, 0, 0))
            info.compress_type = zipfile.ZIP_DEFLATED
            zf.writestr(info, b)
    plaintext = buffer.getvalue()
    salt = label("backup content salt", 16)
    data_bytes, _ = backup("cairn de trois pierres, été", salt, ops_i, mem_i, plaintext)
    vectors["backup_content"] = {
        "about": "Section 5 with content: the ZIP of an export (manifest.json, data/<app>.json, "
                 "files/<blob id>) made by Python's zipfile; a reader imports one home, one room "
                 "and one photo with its file, each field with the clock and writer given",
        "passphrase": "cairn de trois pierres, été", "opslimit": ops_i, "memlimit": mem_i,
        "bytes": data_bytes.hex(), "plaintext_sha256": hashlib.sha256(plaintext).hexdigest(),
        "expect": {
            "home": {"id": home_id, "name": "Example house"},
            "room": {"id": room_id, "name": "Kitchen", "hlc": hlc_room, "device": writer},
            "photo": {"id": photo_id, "room": room_id, "caption": "Tap", "file": blob_id,
                      "bytes": image.hex()},
        },
    }

    if args.add_only:
        with open(args.output, encoding="utf-8") as existing:
            kept = json.load(existing)
        made = vectors
        vectors = {k: made[k] if k in args.replace else v for k, v in kept.items()}
        vectors.update({k: v for k, v in made.items() if k not in kept})

    with open(args.output, "w", encoding="utf-8") as out:
        json.dump(vectors, out, indent=1, ensure_ascii=False)
        out.write("\n")
    print(f"wrote {args.output}", file=sys.stderr)


if __name__ == "__main__":
    main()
