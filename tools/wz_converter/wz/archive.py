"""Read-only access to PKG1 WZ archives: directory listing and image parsing."""
from __future__ import annotations

import mmap
import struct
from dataclasses import dataclass, field
from pathlib import Path
from typing import TYPE_CHECKING

from .crypto import OFFSET_KEY, REGION_IVS, encrypted_version, generate_key_stream, version_hash
from .node import CanvasInfo, NodeKind, WzNode, SoundInfo
from .reader import WzReader

if TYPE_CHECKING:
    from .pack import MsPack

MAX_VERSION = 1000
# Sound_DX8's fixed media header: a byte, three GUIDs and two bytes.
SOUND_HEADER_LENGTH = 51


@dataclass
class WzImageEntry:
    """An ``.img`` entry of a WZ directory; parsed lazily by ``WzArchive.read_image``."""

    path: str
    offset: int
    size: int


@dataclass
class WzDirectory:
    name: str
    directories: list["WzDirectory"] = field(default_factory=list)
    images: list[WzImageEntry] = field(default_factory=list)


class WzImageSource:
    """A buffer holding WZ images, read with ``key_stream``: an archive, or one decrypted ``.ms`` pack image.

    Canvas pixels are read from the same buffer (see ``canvas.decode_canvas``).
    """

    buffer: bytes
    key_stream: bytes
    encoding: str

    def reader(self, position: int) -> WzReader:
        return WzReader(self.buffer, self.key_stream, position, self.encoding)

    def parse_image(self, offset: int, name: str) -> WzNode:
        root = WzNode(name)
        self._read_extended(self.reader(offset), offset, root)
        return root

    def _read_string_block(self, reader: WzReader, image_offset: int) -> str:
        kind = reader.u8()
        if kind in (0x00, 0x73):
            return reader.encrypted_string()
        if kind in (0x01, 0x1B):
            return reader.fork(image_offset + reader.i32()).encrypted_string()
        raise ValueError(f"bad string block marker {kind:#x} at {reader.position - 1:#x}")

    def _read_properties(self, reader: WzReader, image_offset: int, parent: WzNode) -> None:
        for _ in range(reader.compressed_i32()):
            name = self._read_string_block(reader, image_offset)
            kind = reader.u8()
            if kind == 0:
                parent.add(WzNode(name, NodeKind.NULL))
            elif kind in (2, 11):
                parent.add(WzNode(name, NodeKind.INT, reader.i16()))
            elif kind in (3, 19):
                parent.add(WzNode(name, NodeKind.INT, reader.compressed_i32()))
            elif kind == 20:
                parent.add(WzNode(name, NodeKind.INT, reader.compressed_i64()))
            elif kind == 4:
                parent.add(WzNode(name, NodeKind.FLOAT, reader.f32() if reader.u8() == 0x80 else 0.0))
            elif kind == 5:
                parent.add(WzNode(name, NodeKind.FLOAT, reader.f64()))
            elif kind == 8:
                parent.add(WzNode(name, NodeKind.STRING, self._read_string_block(reader, image_offset)))
            elif kind == 9:
                block_size = reader.u32()
                block_end = reader.position + block_size
                self._read_extended(reader, image_offset, parent.add(WzNode(name)))
                reader.position = block_end
            else:
                raise ValueError(f"bad property type {kind} at {reader.position - 1:#x}")

    def _read_extended(self, reader: WzReader, image_offset: int, node: WzNode) -> None:
        type_name = self._read_string_block(reader, image_offset)
        if type_name == "Property":
            reader.skip(2)
            self._read_properties(reader, image_offset, node)
        elif type_name == "Canvas":
            reader.skip(1)
            if reader.u8() == 1:
                reader.skip(2)
                self._read_properties(reader, image_offset, node)
            width = reader.compressed_i32()
            height = reader.compressed_i32()
            pixel_format = reader.compressed_i32()
            scale = reader.u8()
            reader.skip(4)
            length = reader.i32()
            node.kind = NodeKind.CANVAS
            node.value = CanvasInfo(width, height, pixel_format, scale, reader.position + 1, length - 1)
            reader.skip(length)
        elif type_name == "Shape2D#Vector2D":
            node.kind = NodeKind.VECTOR
            node.value = (reader.compressed_i32(), reader.compressed_i32())
        elif type_name == "Shape2D#Convex2D":
            node.kind = NodeKind.CONVEX
            for index in range(reader.compressed_i32()):
                self._read_extended(reader, image_offset, node.add(WzNode(str(index))))
        elif type_name == "UOL":
            reader.skip(1)
            node.kind = NodeKind.UOL
            node.value = self._read_string_block(reader, image_offset)
        elif type_name == "Sound_DX8":
            # An unknown byte, the data length, the duration, a 51-byte media header (stream / subtype / format
            # GUIDs), the WAVEFORMATEX's length and bytes, then the data.
            node.kind = NodeKind.SOUND
            reader.skip(1)
            data_length = reader.compressed_i32()
            duration = reader.compressed_i32()
            header_start = reader.position
            reader.skip(SOUND_HEADER_LENGTH)
            format_length = reader.u8()
            reader.skip(format_length)
            header = bytes(reader.buffer[header_start:reader.position])
            node.value = SoundInfo(reader.position, data_length, duration, header)
            reader.skip(data_length)
        else:
            raise ValueError(f"unknown extended property type {type_name!r}")


class WzArchive(WzImageSource):
    """A WZ archive file whose region (string key) and version are detected automatically.

    Use ``image(path)`` to parse an image like ``"Map/Map/Map1/104040000.img"``; parsed images are cached.
    """

    def __init__(self, path: str | Path, region: str | None = None, version: int | None = None,
                 encoding: str = "cp1252", prefix: str = "") -> None:
        self.path = Path(path)
        self.encoding = encoding
        self.prefix = prefix
        self._handle = open(self.path, "rb")
        self.buffer = mmap.mmap(self._handle.fileno(), 0, access=mmap.ACCESS_READ)
        if self.buffer[:4] != b"PKG1":
            raise ValueError(f"{self.path} is not a PKG1 archive")
        self.data_start = struct.unpack_from("<I", self.buffer, 12)[0]
        self.version_marker = struct.unpack_from("<H", self.buffer, self.data_start)[0]
        self.region, self.version, self.root = self._detect(region, version)
        self.images: dict[str, WzImageEntry] = {}
        self._index(self.root, prefix)
        self._cache: dict[str, WzNode] = {}

    def _detect(self, region: str | None, version: int | None):
        regions = [region] if region else list(REGION_IVS)
        versions = [version] if version is not None else [
            candidate for candidate in range(MAX_VERSION)
            if encrypted_version(version_hash(candidate)) == self.version_marker
        ]
        for candidate_region in regions:
            self.key_stream = generate_key_stream(REGION_IVS[candidate_region])
            for candidate_version in versions:
                self.hash = version_hash(candidate_version)
                try:
                    if self._read_directory(self.data_start + 2, "", probe=True) is None:
                        continue
                    return candidate_region, candidate_version, self._read_directory(self.data_start + 2, "")
                except (struct.error, IndexError, ValueError, UnicodeDecodeError):
                    continue
        raise ValueError(f"could not detect the region/version of {self.path}")

    def _read_offset(self, reader: WzReader) -> int:
        offset = ((reader.position - self.data_start) ^ 0xFFFFFFFF) & 0xFFFFFFFF
        offset = (offset * self.hash) & 0xFFFFFFFF
        offset = (offset - OFFSET_KEY) & 0xFFFFFFFF
        rotation = offset & 0x1F
        offset = ((offset << rotation) | (offset >> (32 - rotation))) & 0xFFFFFFFF
        offset ^= reader.u32()
        return (offset + self.data_start * 2) & 0xFFFFFFFF

    def _read_directory(self, position: int, name: str, probe: bool = False):
        reader = self.reader(position)
        count = reader.compressed_i32()
        if not 0 <= count <= 100_000:
            return None
        directory = WzDirectory(name)
        pending: list[tuple[str, int]] = []
        for _ in range(count):
            kind = reader.u8()
            if kind == 1:
                reader.skip(6)
                self._read_offset(reader)
                continue
            if kind == 2:
                name_reader = self.reader(self.data_start + reader.i32())
                kind = name_reader.u8()
                entry_name = name_reader.encrypted_string()
            elif kind in (3, 4):
                entry_name = reader.encrypted_string()
            else:
                return None
            size = reader.compressed_i32()
            reader.compressed_i32()
            offset = self._read_offset(reader)
            if probe and not (entry_name.isascii() and entry_name.isprintable() and offset < len(self.buffer)):
                return None
            if kind == 3:
                pending.append((entry_name, offset))
            else:
                directory.images.append(WzImageEntry(entry_name, offset, size))
        if probe:
            return directory
        for sub_name, offset in pending:
            directory.directories.append(self._read_directory(offset, sub_name))
        return directory

    def _index(self, directory: WzDirectory, prefix: str) -> None:
        for entry in directory.images:
            full_path = prefix + entry.path
            self.images[full_path] = WzImageEntry(full_path, entry.offset, entry.size)
        for sub in directory.directories:
            self._index(sub, f"{prefix}{sub.name}/")

    def has_image(self, path: str) -> bool:
        return path in self.images

    def image(self, path: str) -> WzNode:
        """Parses (and caches) the image at an archive-relative path such as ``"Mob/0100100.img"``."""
        if path not in self._cache:
            entry = self.images.get(path)
            if entry is None:
                raise KeyError(f"{path} not found in {self.path.name}")
            self._cache[path] = self.parse_image(entry.offset, path)
        return self._cache[path]

    def release(self, path: str) -> None:
        self._cache.pop(path, None)


class WzFileSystem:
    """Presents one or more archives under a single path namespace.

    A pre-split client (``Data.wz``) already contains ``Map/``, ``Character/``... at its root. A split client
    (``Map.wz``, ``Character.wz``, ...) is mounted with each archive's stem as a path prefix, so paths look
    the same for both layouts. A 64-bit client (a ``Data`` folder of folders such as ``Data/Map/Map/Map0/``
    holding ``Map0_000.wz``) is mounted with each archive's folder as its prefix; its images keep their
    pixels in ``_Canvas`` archives, reached through ``_outlink`` / ``_inlink`` canvases (see ``decode``).

    Classic World also ships ``.ms`` packs in ``Data/Packs`` (see ``pack``), its live data: a pack image
    replaces the archive image with the same path. The archive images a pack's ``pack_ignore.txt`` lists are
    unreleased content; they are hidden unless ``include_unreleased`` is set (``unreleased`` lists them).
    """

    def __init__(self, client_directory: str | Path, encoding: str = "cp1252",
                 include_unreleased: bool = False) -> None:
        directory = Path(client_directory)
        self.archives: list[WzArchive] = []
        self.packs: list[MsPack] = []
        self.unreleased: set[str] = set()
        self.include_unreleased = include_unreleased
        data = directory / "Data.wz"
        if data.exists():
            self.archives.append(WzArchive(data, encoding=encoding))
        elif (directory / "Data").is_dir() or directory.name == "Data":
            data_folder = directory / "Data" if (directory / "Data").is_dir() else directory
            self._mount_folders(data_folder, encoding)
            self._mount_packs(data_folder / "Packs", encoding)
        else:
            for archive_path in sorted(directory.glob("*.wz")):
                try:
                    archive = WzArchive(archive_path, encoding=encoding, prefix=f"{archive_path.stem}/")
                except ValueError:
                    continue  # e.g. List.wz, which is a name list rather than a PKG1 archive.
                self.archives.append(archive)

    def _mount_folders(self, data: Path, encoding: str) -> None:
        for archive_path in sorted(data.rglob("*.wz")):
            prefix = archive_path.parent.relative_to(data).as_posix() + "/"
            try:
                archive = WzArchive(archive_path, encoding=encoding, prefix=prefix)
            except ValueError:
                continue
            if archive.images:
                self.archives.append(archive)

    def _mount_packs(self, packs: Path, encoding: str) -> None:
        from .pack import MsPack
        for pack_path in sorted(packs.glob("*.ms")):
            pack = MsPack(pack_path, encoding)
            self.packs.append(pack)
            self.unreleased |= pack.unreleased

    def _hidden(self, path: str) -> bool:
        return path in self.unreleased and not self.include_unreleased

    def archive_for(self, path: str) -> WzArchive | MsPack:
        """The pack or archive holding ``path``, unreleased images included (canvas links may point there)."""
        for pack in self.packs:
            if pack.has_image(path):
                return pack
        for archive in self.archives:
            if archive.has_image(path):
                return archive
        raise KeyError(f"{path} not found")

    def canvas_source(self, image_path: str, canvas: WzNode) -> tuple[WzImageSource, CanvasInfo]:
        """Returns the buffer and pixel data of ``canvas`` (in the image at ``image_path``), following
        ``_outlink`` (a full path into another image) and ``_inlink`` (a path within the same image) links."""
        from .pack import MsPack
        for _ in range(8):
            outlink = canvas.get_string("_outlink")
            inlink = canvas.get_string("_inlink")
            if outlink:
                linked_image, _, inner = outlink.partition(".img/")
                image_path = linked_image + ".img"
                target = self.archive_for(image_path).image(image_path).child(inner)
            elif inlink:
                target = self.archive_for(image_path).image(image_path).child(inlink)
            else:
                break
            if target is None or target.kind is not NodeKind.CANVAS:
                raise KeyError(f"broken canvas link {outlink or inlink!r} in {image_path}")
            canvas = target
        source = self.archive_for(image_path)
        return (source.source(image_path) if isinstance(source, MsPack) else source), canvas.value

    def decode(self, image_path: str, canvas: WzNode):
        """Returns ``canvas`` (in the image at ``image_path``) as an RGBA PIL image."""
        from .canvas import decode_canvas
        source, info = self.canvas_source(image_path, canvas)
        return decode_canvas(source, info)

    def has_image(self, path: str) -> bool:
        return not self._hidden(path) and any(source.has_image(path) for source in (*self.packs, *self.archives))

    def image(self, path: str) -> WzNode:
        if self._hidden(path):
            raise KeyError(f"{path} is unreleased (listed in a pack_ignore.txt)")
        return self.archive_for(path).image(path)

    def image_paths(self, prefix: str = "") -> list[str]:
        paths = {path for archive in self.archives for path in archive.images if path.startswith(prefix)}
        paths.update(path for pack in self.packs for path in pack.entries if path.startswith(prefix))
        return sorted(path for path in paths if not self._hidden(path))
