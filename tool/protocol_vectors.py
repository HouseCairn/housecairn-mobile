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

    if args.add_only:
        with open(args.output, encoding="utf-8") as existing:
            kept = json.load(existing)
        vectors = {**kept, **{k: v for k, v in vectors.items() if k not in kept}}

    with open(args.output, "w", encoding="utf-8") as out:
        json.dump(vectors, out, indent=1, ensure_ascii=False)
        out.write("\n")
    print(f"wrote {args.output}", file=sys.stderr)


if __name__ == "__main__":
    main()
