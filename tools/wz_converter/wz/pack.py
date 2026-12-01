"""Read-only access to ``.ms`` packs (``Data/Packs/*.ms``), the format Classic World ships next to its archives.

Ported from WzComparerR2 (PirateIzzy fork: ``Ms_FileV2.cs``, ``Ms_ImageV2.cs``,
``ChaCha20CryptoTransform.cs``). Only the layout Classic World uses is read: header version 4, which
WzComparerR2 calls "v2". It is ChaCha20 with keys built from the file name and a salt, XORed with a fixed table:

* the entry table is decrypted in 64-byte blocks whose counter resets to 0 whenever a field read ends exactly on
  a block boundary;
* only the first 1 KiB of each image is encrypted; the rest, and the decrypted head, is an ordinary WZ image.

A pack also lists, in ``<folder>/pack_ignore.txt``, the archive images of that folder it leaves out on purpose
(``unreleased``). For Classic World these are unreleased content: the 3rd-job skill books and 106 mobs.
"""
from __future__ import annotations

import mmap
import struct
from dataclasses import dataclass
from pathlib import Path

from .archive import WzImageSource
from .crypto import REGION_IVS, generate_key_stream
from .node import WzNode

MASK = 0xFFFFFFFF
VERSION = 4
BLOCK = 64
ENCRYPTED_HEAD = 1024
IGNORE_LIST = "pack_ignore.txt"
OBSCURE = bytes([
    0x7B, 0x2F, 0x35, 0x48, 0x43, 0x95, 0x02, 0xB9, 0xAE, 0x91, 0xA6, 0xE1, 0xD8, 0xD6, 0x24, 0xB4,
    0x33, 0x10, 0x1D, 0x3D, 0xC1, 0xBB, 0xC6, 0xF4, 0xA5, 0xFE, 0xB3, 0x69, 0x6B, 0x56, 0xE4, 0x75,
])


def _rotate(value: int, count: int) -> int:
    return ((value << count) & MASK) | (value >> (32 - count))


def _quarter_round(x: list[int], a: int, b: int, c: int, d: int) -> None:
    x[a] = (x[a] + x[b]) & MASK; x[d] = _rotate(x[d] ^ x[a], 16)
    x[c] = (x[c] + x[d]) & MASK; x[b] = _rotate(x[b] ^ x[c], 12)
    x[a] = (x[a] + x[b]) & MASK; x[d] = _rotate(x[d] ^ x[a], 8)
    x[c] = (x[c] + x[d]) & MASK; x[b] = _rotate(x[b] ^ x[c], 7)


class ChaCha20:
    """The RFC 7539 block function; a counter overflow carries into the first nonce word, like the C# port."""

    def __init__(self, key: bytes, nonce: bytes = bytes(12), counter: int = 0) -> None:
        self.state = [*struct.unpack("<4I", b"expand 32-byte k"), *struct.unpack("<8I", key), counter & MASK,
                      *struct.unpack("<3I", nonce)]

    def block(self) -> bytes:
        state = self.state
        x = state[:]
        for _ in range(10):
            _quarter_round(x, 0, 4, 8, 12); _quarter_round(x, 1, 5, 9, 13)
            _quarter_round(x, 2, 6, 10, 14); _quarter_round(x, 3, 7, 11, 15)
            _quarter_round(x, 0, 5, 10, 15); _quarter_round(x, 1, 6, 11, 12)
            _quarter_round(x, 2, 7, 8, 13); _quarter_round(x, 3, 4, 9, 14)
        output = struct.pack("<16I", *((x[i] + state[i]) & MASK for i in range(16)))
        state[12] = (state[12] + 1) & MASK
        if state[12] == 0:
            state[13] = (state[13] + 1) & MASK
        return output

    def xor(self, data: bytes) -> bytes:
        """XORs whole 64-byte blocks only, as the client's stream use does (callers pass block-padded data)."""
        output = bytearray()
        for start in range(0, len(data) // BLOCK * BLOCK, BLOCK):
            output += bytes(a ^ b for a, b in zip(data[start:start + BLOCK], self.block()))
        return bytes(output)


class _EntryTableReader:
    """Reads the encrypted entry table field by field; the block counter resets when a field read ends exactly on
    a block boundary, so how the fields are split into reads matters."""

    def __init__(self, buffer, position: int, key: bytes) -> None:
        self.buffer = buffer
        self.position = position
        self.cipher = ChaCha20(key)
        self.block = b""
        self.used = BLOCK

    def read(self, count: int) -> bytes:
        output = bytearray()
        while count > 0:
            if self.used >= BLOCK:
                self.block = self.cipher.xor(self.buffer[self.position:self.position + BLOCK])
                self.position += BLOCK
                self.used = 0
            taken = min(count, BLOCK - self.used)
            output += self.block[self.used:self.used + taken]
            self.used += taken
            count -= taken
        if self.used >= BLOCK:
            self.cipher.state[12] = 0
        return bytes(output)

    def i32(self) -> int:
        return struct.unpack("<i", self.read(4))[0]


@dataclass
class MsEntry:
    """A file inside a pack: a WZ image, or a text file such as ``pack_ignore.txt``."""

    path: str
    offset: int
    size: int
    key: bytes


class MsImage(WzImageSource):
    """One decrypted pack image; its canvases' pixel data is read from this buffer."""

    def __init__(self, buffer: bytes, key_stream: bytes, encoding: str) -> None:
        self.buffer = buffer
        self.key_stream = key_stream
        self.encoding = encoding


class MsPack:
    """A ``.ms`` pack. Paths look like the file system's, e.g. ``"Skill/110.img"``; parsed images are cached.

    ``unreleased`` holds the archive image paths the pack's ``pack_ignore.txt`` files list.
    """

    def __init__(self, path: str | Path, encoding: str = "cp1252") -> None:
        self.path = Path(path)
        self.encoding = encoding
        self._handle = open(self.path, "rb")
        self.buffer = mmap.mmap(self._handle.fileno(), 0, access=mmap.ACCESS_READ)
        self.region: str | None = None
        self._key_stream = b""
        self.entries: dict[str, MsEntry] = {}
        self._read_header(self.path.name.lower())
        self.unreleased: set[str] = set()
        for entry_path in [p for p in self.entries if p.endswith("/" + IGNORE_LIST)]:
            folder = entry_path[:-len(IGNORE_LIST)]
            text = self.read_bytes(self.entries.pop(entry_path)).decode("utf-8", errors="replace")
            self.unreleased.update(folder + line.strip() for line in text.splitlines() if line.strip())
        self._sources: dict[str, MsImage] = {}
        self._cache: dict[str, WzNode] = {}

    def _read_header(self, name: str) -> None:
        data = self.buffer
        position = sum(map(ord, name)) % 312 + 30
        noise = bytes(((byte - 256 if byte > 127 else byte) >> 1) & 0xFF for byte in data[:position])
        if data[position] ^ noise[0] != VERSION:
            raise ValueError(f"{self.path} is not a version {VERSION} .ms pack")
        position += 1
        salt_length = (struct.unpack_from("<i", data, position)[0] & 0xFF) ^ noise[0]
        position += 4
        salt_bytes = data[position:position + salt_length * 2]
        position += salt_length * 2
        salt = []
        for index in range(salt_length):
            value = noise[index] ^ salt_bytes[index * 2]
            salt.append(chr((((value | 0x4B) << 1) - value - 75) & 0xFFFF))
        self.salt = "".join(salt)
        keyed = name + self.salt
        header_key = bytes((((ord(keyed[i % len(keyed)]) + i) & 0xFF) ^ OBSCURE[i]) for i in range(32))
        header = ChaCha20(header_key).xor(data[position:position + BLOCK])
        _, count = struct.unpack_from("<ii", header)
        table_start = position + 8 + sum(ord(char) * 3 for char in name) % 212 + BLOCK
        table_key = bytes((((i + (i % 3 + 2) * ord(keyed[len(keyed) - 1 - i % len(keyed)])) & 0xFF) ^ OBSCURE[i])
                          for i in range(32))
        table = _EntryTableReader(data, table_start, table_key)
        entries = []
        for _ in range(count):
            entry_path = table.read(table.i32() * 2).decode("utf-16-le")
            _checksum, _flags, start, size, _aligned_size, _unknown1, _unknown2 = (table.i32() for _ in range(7))
            key = table.read(16)
            table.i32(), table.i32()  # unknown; read field by field, since each read may reset the counter
            entries.append(MsEntry(entry_path, start, size, key))
        # Entry data starts at the next 1 KiB boundary after the table; offsets count 1 KiB blocks.
        data_start = -(-table.position // ENCRYPTED_HEAD) * ENCRYPTED_HEAD
        for entry in entries:
            entry.offset = data_start + entry.offset * ENCRYPTED_HEAD
            self.entries[entry.path] = entry

    def _image_key(self, entry: MsEntry) -> tuple[bytes, bytes, int]:
        salt_hash = 0x811C9DC5
        for char in self.salt:
            salt_hash = ((salt_hash ^ ord(char)) * 0x1000193) & MASK
        digits = [int(char) for char in str(salt_hash)]
        name, entry_key = entry.path, entry.key
        key = bytes(((i + ord(name[i % len(name)]) * (
            digits[i % len(digits)] % 2
            + entry_key[(digits[(i + 2) % len(digits)] + i) % len(entry_key)]
            + (digits[(i + 1) % len(digits)] + i) % 5)) & 0xFF) ^ OBSCURE[i] for i in range(32))
        nonce_source = bytearray(struct.pack("<3I", salt_hash, salt_hash >> 1, (salt_hash >> 1) ^ 0x6C))
        a = b = d = 0
        c = 90
        for i in range(12):
            nonce_source[i] ^= (d + 11 * (i // 11) + (c ^ (i >> 2)) + (a ^ b)) & 0xFF
            d -= 1
            a += 8
            b += 17
            c += 43
        return key, bytes(4) + bytes(nonce_source[:8]), struct.unpack_from("<I", nonce_source, 8)[0]

    def read_bytes(self, entry: MsEntry) -> bytes:
        """Returns the entry's decrypted contents."""
        key, nonce, counter = self._image_key(entry)
        head = min(entry.size, ENCRYPTED_HEAD)
        encrypted = self.buffer[entry.offset:entry.offset + -(-head // BLOCK) * BLOCK]
        return ChaCha20(key, nonce, counter).xor(encrypted)[:head] + \
            self.buffer[entry.offset + head:entry.offset + entry.size]

    def has_image(self, path: str) -> bool:
        return path in self.entries

    def source(self, path: str) -> MsImage:
        """The decrypted image at ``path``, detecting the pack's string key on the first image."""
        if path not in self._sources:
            entry = self.entries.get(path)
            if entry is None:
                raise KeyError(f"{path} not found in {self.path.name}")
            buffer = self.read_bytes(entry)
            regions = [self.region] if self.region else list(REGION_IVS)
            for region in regions:
                key_stream = self._key_stream if self.region else generate_key_stream(REGION_IVS[region])
                image = MsImage(buffer, key_stream, self.encoding)
                try:
                    self._cache[path] = image.parse_image(0, path)
                except (struct.error, IndexError, ValueError, UnicodeDecodeError):
                    continue
                self.region, self._key_stream = region, key_stream
                self._sources[path] = image
                break
            else:
                raise ValueError(f"could not parse {path} in {self.path.name}")
        return self._sources[path]

    def image(self, path: str) -> WzNode:
        """Parses (and caches) the image at ``path``."""
        if path not in self._cache:
            self.source(path)
        return self._cache[path]

    def release(self, path: str) -> None:
        self._cache.pop(path, None)
        self._sources.pop(path, None)
