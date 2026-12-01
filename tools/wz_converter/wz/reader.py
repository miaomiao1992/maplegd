"""Little-endian cursor over an archive buffer with WZ-specific primitives."""
from __future__ import annotations

import struct


class WzReader:
    """Reads integers, compressed integers and encrypted strings from a memory buffer.

    Narrow (8-bit) strings are decoded with ``encoding``: cp1252 for GMS data, cp949 for KMS data.
    """

    def __init__(self, buffer, key_stream: bytes, position: int = 0, encoding: str = "cp1252") -> None:
        self.buffer = buffer
        self.key_stream = key_stream
        self.position = position
        self.encoding = encoding

    def fork(self, position: int) -> "WzReader":
        return WzReader(self.buffer, self.key_stream, position, self.encoding)

    def skip(self, count: int) -> None:
        self.position += count

    def u8(self) -> int:
        value = self.buffer[self.position]
        self.position += 1
        return value

    def i8(self) -> int:
        value = self.u8()
        return value - 0x100 if value > 0x7F else value

    def unpack(self, fmt: str):
        value = struct.unpack_from(fmt, self.buffer, self.position)[0]
        self.position += struct.calcsize(fmt)
        return value

    def i16(self) -> int:
        return self.unpack("<h")

    def u16(self) -> int:
        return self.unpack("<H")

    def i32(self) -> int:
        return self.unpack("<i")

    def u32(self) -> int:
        return self.unpack("<I")

    def i64(self) -> int:
        return self.unpack("<q")

    def f32(self) -> float:
        return self.unpack("<f")

    def f64(self) -> float:
        return self.unpack("<d")

    def compressed_i32(self) -> int:
        small = self.i8()
        return self.i32() if small == -128 else small

    def compressed_i64(self) -> int:
        small = self.i8()
        return self.i64() if small == -128 else small

    def encrypted_string(self) -> str:
        length = self.i8()
        if length == 0:
            return ""
        key = self.key_stream
        if length > 0:
            if length == 127:
                length = self.i32()
            mask = 0xAAAA
            chars = []
            for index in range(length):
                code = self.u16() ^ mask ^ (key[2 * index] | (key[2 * index + 1] << 8))
                chars.append(chr(code))
                mask = (mask + 1) & 0xFFFF
            return "".join(chars)
        length = self.i32() if length == -128 else -length
        mask = 0xAA
        raw = bytearray(length)
        for index in range(length):
            raw[index] = self.u8() ^ mask ^ key[index]
            mask = (mask + 1) & 0xFF
        return raw.decode(self.encoding, errors="replace")
