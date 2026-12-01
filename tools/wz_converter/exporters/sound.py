"""Exports sounds from Sound/*.img (Sound_DX8 nodes): MPEG audio as .mp3 (the stored frames as they are), PCM as
.wav (with a RIFF header around the stored WAVEFORMATEX). A sound is named like a map's info/bgm: "Bgm00/FloralLife"
is Sound/Bgm00.img/FloralLife."""
from __future__ import annotations

import struct

from ..wz import NodeKind
from .common import ExportContext

WAVE_FORMAT_PCM = 1
WAVE_FORMAT_MP3 = 0x55
# The WAVEFORMATEX starts after the 51-byte media header and its length byte.
FORMAT_START = 52


def export_sound(context: ExportContext, name: str) -> str | None:
    """Writes sound ``name`` ("<image>/<path>") to ``assets/sound/<name>.mp3`` (or ``.wav``); None when it's missing."""
    image_name, _, inner = name.partition("/")
    image_path = f"Sound/{image_name}.img"
    if not inner or not context.wz.has_image(image_path):
        return None
    node = context.wz.image(image_path).child(inner)
    node = node.resolve() if node is not None else None
    if node is None or node.kind is not NodeKind.SOUND or node.value is None:
        return None
    info = node.value
    buffer = context.wz.archive_for(image_path).buffer
    data = bytes(buffer[info.data_offset:info.data_offset + info.data_length])
    wave_format = info.header[FORMAT_START:]
    format_tag = struct.unpack_from("<H", wave_format, 0)[0] if len(wave_format) >= 2 else WAVE_FORMAT_MP3
    if format_tag == WAVE_FORMAT_PCM:
        relative = f"sound/{name}.wav"
        fmt = wave_format[:16]
        payload = b"RIFF" + struct.pack("<I", 4 + 8 + len(fmt) + 8 + len(data)) + b"WAVE" \
            + b"fmt " + struct.pack("<I", len(fmt)) + fmt + b"data" + struct.pack("<I", len(data)) + data
    else:
        relative = f"sound/{name}.mp3"
        payload = data
    target = context.file_path(relative)
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_bytes(payload)
    context.written.append(target)
    return context.res_path(relative)


def sound_names(context: ExportContext, image_name: str) -> list[str]:
    """Every sound in Sound/<image_name>.img, nested ones included ("Mob/0000001/Damage")."""
    image_path = f"Sound/{image_name}.img"
    if not context.wz.has_image(image_path):
        return []
    names = []

    def walk(node, prefix: str) -> None:
        for child in node:
            resolved = child.resolve()
            if resolved.kind is NodeKind.SOUND:
                names.append(prefix + child.name)
            elif resolved.kind is NodeKind.PROPERTY:
                walk(resolved, prefix + child.name + "/")

    walk(context.wz.image(image_path), image_name + "/")
    return names
