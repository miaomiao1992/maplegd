"""Decoding of WZ canvas pixel data into RGBA images."""
from __future__ import annotations

import io
import struct
import zlib

import numpy as np
from PIL import Image

from .archive import WzImageSource
from .node import CanvasInfo

FORMAT_BGRA4444 = 1
FORMAT_BGRA8888 = 2
FORMAT_ARGB1555 = 257
FORMAT_BGR565 = 513
FORMAT_BGR565_BLOCK = 517
FORMAT_DXT3 = 1026
FORMAT_DXT5 = 2050
FORMAT_BC7 = 4098


def _decompress(raw: bytes) -> bytes:
    """Inflates a zlib stream; client data often omits the stream terminator, so no checksum is required."""
    return zlib.decompressobj().decompress(raw)


def _inflate(archive: WzImageSource, info: CanvasInfo) -> bytes:
    raw = bytes(archive.buffer[info.data_offset: info.data_offset + info.data_length])
    if raw[:2] in (b"\x78\x9c", b"\x78\xda", b"\x78\x01", b"\x78\x5e"):
        return _decompress(raw)
    # Chunked, key-stream-encrypted layout used by some later clients.
    reader = archive.reader(info.data_offset)
    end = info.data_offset + info.data_length
    stream = bytearray()
    while reader.position < end:
        size = reader.i32()
        chunk = bytes(archive.buffer[reader.position: reader.position + size])
        reader.skip(size)
        stream += bytes(byte ^ archive.key_stream[index] for index, byte in enumerate(chunk))
    return _decompress(bytes(stream))


def _expand4(values: np.ndarray) -> np.ndarray:
    return (values | (values << 4)).astype(np.uint8)


def _decode_bgra4444(data: bytes, width: int, height: int) -> np.ndarray:
    packed = np.frombuffer(data, dtype=np.uint16, count=width * height).reshape(height, width)
    blue = _expand4(packed & 0xF)
    green = _expand4((packed >> 4) & 0xF)
    red = _expand4((packed >> 8) & 0xF)
    alpha = _expand4((packed >> 12) & 0xF)
    return np.dstack((red, green, blue, alpha))


def _decode_bgr565(packed: np.ndarray) -> np.ndarray:
    red = ((packed >> 11) & 0x1F).astype(np.uint16)
    green = ((packed >> 5) & 0x3F).astype(np.uint16)
    blue = (packed & 0x1F).astype(np.uint16)
    red = ((red << 3) | (red >> 2)).astype(np.uint8)
    green = ((green << 2) | (green >> 4)).astype(np.uint8)
    blue = ((blue << 3) | (blue >> 2)).astype(np.uint8)
    alpha = np.full(red.shape, 255, dtype=np.uint8)
    return np.dstack((red, green, blue, alpha))


def _decode_argb1555(data: bytes, width: int, height: int) -> np.ndarray:
    packed = np.frombuffer(data, dtype=np.uint16, count=width * height).reshape(height, width)
    blue = (packed & 0x1F).astype(np.uint16)
    green = ((packed >> 5) & 0x1F).astype(np.uint16)
    red = ((packed >> 10) & 0x1F).astype(np.uint16)
    alpha = np.where(packed & 0x8000, 255, 0).astype(np.uint8)
    expand = lambda channel: ((channel << 3) | (channel >> 2)).astype(np.uint8)
    return np.dstack((expand(red), expand(green), expand(blue), alpha))


def _decode_dxt(data: bytes, width: int, height: int, alpha_mode: int) -> np.ndarray:
    pixels = np.zeros((height, width, 4), dtype=np.uint8)
    offset = 0
    for block_y in range(0, height, 4):
        for block_x in range(0, width, 4):
            alpha_block = data[offset: offset + 8]
            color0, color1 = np.frombuffer(data, dtype=np.uint16, count=2, offset=offset + 8)
            indices = int.from_bytes(data[offset + 12: offset + 16], "little")
            offset += 16
            colors = _decode_bgr565(np.array([[color0, color1]], dtype=np.uint16))[0].astype(np.int32)[:, :3]
            palette = [colors[0], colors[1], (2 * colors[0] + colors[1]) // 3, (colors[0] + 2 * colors[1]) // 3]
            if alpha_mode == 3:
                alphas = [((alpha_block[i // 2] >> (4 * (i % 2))) & 0xF) * 17 for i in range(16)]
            else:
                a0, a1 = alpha_block[0], alpha_block[1]
                table = [a0, a1]
                if a0 > a1:
                    table += [((6 - i) * a0 + (i + 1) * a1) // 7 for i in range(6)]
                else:
                    table += [((4 - i) * a0 + (i + 1) * a1) // 5 for i in range(4)] + [0, 255]
                bits = int.from_bytes(alpha_block[2:8], "little")
                alphas = [table[(bits >> (3 * i)) & 7] for i in range(16)]
            for i in range(16):
                y, x = block_y + i // 4, block_x + i % 4
                if y < height and x < width:
                    pixels[y, x, :3] = palette[(indices >> (2 * i)) & 3]
                    pixels[y, x, 3] = alphas[i]
    return pixels


def _decode_bc7(data: bytes, width: int, height: int) -> np.ndarray:
    """BC7 blocks (16 bytes per 4x4), decoded by Pillow through a DDS (DX10, DXGI_FORMAT_BC7_UNORM) header."""
    block_width, block_height = -(-width // 4) * 4, -(-height // 4) * 4
    size = block_width * block_height
    header = b"DDS " + struct.pack("<7I44x", 124, 0x81007, block_height, block_width, size, 0, 1)
    header += struct.pack("<2I4s5I", 32, 4, b"DX10", 0, 0, 0, 0, 0) + struct.pack("<5I", 0x1000, 0, 0, 0, 0)
    header += struct.pack("<5I", 98, 3, 0, 1, 0)
    with Image.open(io.BytesIO(header + data[:size])) as image:
        pixels = np.asarray(image.convert("RGBA"))
    return pixels[:height, :width]


def decode_canvas(archive: WzImageSource, info: CanvasInfo) -> Image.Image:
    """Returns the canvas as an RGBA PIL image."""
    data = _inflate(archive, info)
    # A non-zero scale stores the image at 1/2^scale size; it is drawn enlarged to the full size.
    factor = 1 << info.scale
    width, height = -(-info.width // factor), -(-info.height // factor)
    if info.pixel_format == FORMAT_BGRA4444:
        pixels = _decode_bgra4444(data, width, height)
    elif info.pixel_format == FORMAT_BGRA8888:
        bgra = np.frombuffer(data, dtype=np.uint8, count=width * height * 4).reshape(height, width, 4)
        pixels = bgra[:, :, [2, 1, 0, 3]]
    elif info.pixel_format == FORMAT_ARGB1555:
        pixels = _decode_argb1555(data, width, height)
    elif info.pixel_format == FORMAT_BGR565:
        pixels = _decode_bgr565(np.frombuffer(data, dtype=np.uint16, count=width * height).reshape(height, width))
    elif info.pixel_format == FORMAT_BGR565_BLOCK:
        blocks = np.frombuffer(data, dtype=np.uint16, count=(width // 16) * (height // 16))
        small = _decode_bgr565(blocks.reshape(height // 16, width // 16))
        pixels = small.repeat(16, axis=0).repeat(16, axis=1)
    elif info.pixel_format == FORMAT_DXT3:
        pixels = _decode_dxt(data, width, height, 3)
    elif info.pixel_format == FORMAT_DXT5:
        pixels = _decode_dxt(data, width, height, 5)
    elif info.pixel_format == FORMAT_BC7:
        pixels = _decode_bc7(data, width, height)
    else:
        raise ValueError(f"unsupported canvas format {info.pixel_format}")
    if factor > 1:
        pixels = pixels.repeat(factor, axis=0).repeat(factor, axis=1)[:info.height, :info.width]
    return Image.fromarray(np.ascontiguousarray(pixels), "RGBA")
