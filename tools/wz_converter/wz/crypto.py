"""Key-stream generation and version hashing used by WZ archives."""
from __future__ import annotations

from Crypto.Cipher import AES

USER_KEY = bytes([
    0x13, 0, 0, 0, 0x08, 0, 0, 0, 0x06, 0, 0, 0, 0xB4, 0, 0, 0,
    0x1B, 0, 0, 0, 0x0F, 0, 0, 0, 0x33, 0, 0, 0, 0x52, 0, 0, 0,
])

REGION_IVS = {
    "gms": bytes([0x4D, 0x23, 0xC7, 0x2B]),
    "kms": bytes([0xB9, 0x7D, 0x63, 0xE9]),
    "none": bytes(4),
}

OFFSET_KEY = 0x581C3F6D
DEFAULT_KEY_SIZE = 0x20000


def generate_key_stream(iv: bytes, size: int = DEFAULT_KEY_SIZE) -> bytes:
    """Returns the XOR key stream for the given 4-byte IV (all zeros means unencrypted)."""
    if iv == bytes(4):
        return bytes(size)
    cipher = AES.new(USER_KEY, AES.MODE_ECB)
    block = iv * 4
    stream = bytearray()
    while len(stream) < size:
        block = cipher.encrypt(block)
        stream += block
    return bytes(stream[:size])


def version_hash(version: int) -> int:
    """Returns the hash the archive uses to encrypt directory offsets."""
    value = 0
    for char in str(version):
        value = (32 * value + ord(char) + 1) & 0xFFFFFFFF
    return value


def encrypted_version(hash_value: int) -> int:
    """Returns the 16-bit version marker stored in the archive header for a hash."""
    folded = (hash_value >> 24) ^ (hash_value >> 16) ^ (hash_value >> 8) ^ hash_value
    return ~folded & 0xFF
