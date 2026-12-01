"""Writer for Godot 4 text resources (.tres) built from custom-script resources."""
from __future__ import annotations

import math
from dataclasses import dataclass, field
from pathlib import Path
from typing import Callable

from PIL import Image

from . import atlas


@dataclass(frozen=True)
class ExtResource:
    type: str
    path: str
    id: str


@dataclass(frozen=True)
class SubResource:
    id: str


@dataclass(frozen=True)
class StringName:
    value: str


@dataclass(frozen=True)
class Vector2i:
    x: int
    y: int


@dataclass(frozen=True)
class Rect2i:
    x: int
    y: int
    width: int
    height: int


@dataclass(frozen=True)
class Color:
    """A color from 8-bit channels."""

    r: int
    g: int
    b: int
    a: int = 255


@dataclass(frozen=True)
class TypedArray:
    """An ``Array[T]`` literal; ``element`` is a builtin type name or the script ``ExtResource``."""

    element: object
    items: list


@dataclass(frozen=True)
class PackedStringArray:
    items: list


@dataclass(frozen=True)
class Rect2:
    x: float
    y: float
    width: float
    height: float


@dataclass
class _SubResourceEntry:
    id: str
    properties: dict
    type: str = "Resource"


@dataclass
class _AtlasEntry:
    """A texture the document packs into its atlas pages: its AtlasTexture sub-resource and its pixels."""

    sub: _SubResourceEntry
    label: str
    image: Image.Image


@dataclass
class TresDocument:
    """A resource file whose root and sub-resources are instances of GDScript resource classes.

    Sub-resources must be created before anything that references them, which matches the order
    Godot needs when loading the file.
    """

    script_path: str
    script_class: str
    _ext: dict[str, ExtResource] = field(default_factory=dict)
    _subs: list[_SubResourceEntry] = field(default_factory=list)
    properties: dict = field(default_factory=dict)
    _textures: dict[object, SubResource] = field(default_factory=dict)
    _atlas: list[_AtlasEntry] = field(default_factory=list)
    # After write(): each packed texture's label mapped to (page res:// path, Rect2i of its pixels).
    atlas_regions: dict[str, tuple[str, Rect2i]] = field(default_factory=dict)

    def __post_init__(self) -> None:
        self.root_script = self.ext("Script", self.script_path)

    def ext(self, resource_type: str, path: str) -> ExtResource:
        if path not in self._ext:
            self._ext[path] = ExtResource(resource_type, path, f"{len(self._ext) + 1}")
        return self._ext[path]

    def script(self, path: str) -> ExtResource:
        return self.ext("Script", path)

    def sub(self, script_path: str, properties: dict) -> SubResource:
        """Adds a sub-resource using the script at ``script_path`` and returns a reference to it."""
        entry = _SubResourceEntry(f"Resource_{len(self._subs) + 1}", {"script": self.script(script_path), **properties})
        self._subs.append(entry)
        return SubResource(entry.id)

    def texture(self, key: object, label: str, decode: Callable[[], Image.Image]) -> SubResource:
        """Returns the AtlasTexture sub-resource of the image ``key`` names (``decode`` gives its pixels the first
        time). The images are packed into atlas pages next to the document when it is written."""
        if key not in self._textures:
            entry = _SubResourceEntry(f"AtlasTexture_{len(self._atlas) + 1}", {}, "AtlasTexture")
            self._subs.append(entry)
            self._atlas.append(_AtlasEntry(entry, label, decode()))
            self._textures[key] = SubResource(entry.id)
        return self._textures[key]

    def _write_atlas(self, path: Path, res_path: str) -> list[Path]:
        """Packs the document's textures into ``<name>.png`` (``<name>_1.png``... for more pages) next to it and
        returns the page files."""
        pages, placements = atlas.pack([entry.image for entry in self._atlas])
        page_files = []
        page_paths = []
        for index, page in enumerate(pages):
            file_name = f"{path.stem}_{index}.png" if index else f"{path.stem}.png"
            page_files.append(path.with_name(file_name))
            page.save(page_files[-1])
            page_paths.append(f"{res_path.rsplit('/', 1)[0]}/{file_name}")
        for entry, placement in zip(self._atlas, placements):
            page_path = page_paths[placement.page]
            region = Rect2i(placement.x, placement.y, placement.width, placement.height)
            entry.sub.properties["atlas"] = self.ext("Texture2D", page_path)
            entry.sub.properties["region"] = Rect2(*(float(value) for value in (region.x, region.y, region.width,
                                                                                 region.height)))
            self.atlas_regions.setdefault(entry.label, (page_path, region))
        return page_files

    def write(self, path: Path, res_path: str = "") -> list[Path]:
        """Writes the document (and its atlas pages, which need ``res_path``, the document's res:// path); returns
        the files written."""
        path.parent.mkdir(parents=True, exist_ok=True)
        written = [path]
        if self._atlas:
            if not res_path:
                raise ValueError("a document with textures needs its res:// path to write its atlas")
            written += self._write_atlas(path, res_path)
        lines = [
            f'[gd_resource type="Resource" script_class="{self.script_class}" '
            f"load_steps={len(self._ext) + len(self._subs) + 1} format=3]",
            "",
        ]
        for ext in self._ext.values():
            lines.append(f'[ext_resource type="{ext.type}" path="{ext.path}" id="{ext.id}"]')
        lines.append("")
        for entry in self._subs:
            lines.append(f'[sub_resource type="{entry.type}" id="{entry.id}"]')
            lines.extend(f"{key} = {encode(value)}" for key, value in entry.properties.items())
            lines.append("")
        lines.append("[resource]")
        lines.append(f"script = {encode(self.root_script)}")
        lines.extend(f"{key} = {encode(value)}" for key, value in self.properties.items())
        lines.append("")
        path.write_text("\n".join(lines), encoding="utf-8")
        return written


def _encode_string(text: str) -> str:
    escaped = text.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n").replace("\t", "\\t")
    return f'"{escaped}"'


def _encode_float(value: float) -> str:
    if math.isinf(value):
        return "inf" if value > 0 else "-inf"
    if math.isnan(value):
        return "nan"
    text = repr(float(value))
    return text if any(char in text for char in ".en") else f"{text}.0"


def encode(value) -> str:
    """Encodes a Python value as a Godot variant literal."""
    if value is None:
        return "null"
    if isinstance(value, bool):
        return "true" if value else "false"
    if isinstance(value, int):
        return str(value)
    if isinstance(value, float):
        return _encode_float(value)
    if isinstance(value, str):
        return _encode_string(value)
    if isinstance(value, StringName):
        return f"&{_encode_string(value.value)}"
    if isinstance(value, Vector2i):
        return f"Vector2i({value.x}, {value.y})"
    if isinstance(value, Rect2):
        return f"Rect2({', '.join(_encode_float(item) for item in (value.x, value.y, value.width, value.height))})"
    if isinstance(value, Rect2i):
        return f"Rect2i({value.x}, {value.y}, {value.width}, {value.height})"
    if isinstance(value, Color):
        channels = ", ".join(_encode_float(channel / 255) for channel in (value.r, value.g, value.b, value.a))
        return f"Color({channels})"
    if isinstance(value, ExtResource):
        return f'ExtResource("{value.id}")'
    if isinstance(value, SubResource):
        return f'SubResource("{value.id}")'
    if isinstance(value, TypedArray):
        element = encode(value.element) if isinstance(value.element, ExtResource) else value.element
        return f"Array[{element}]([{', '.join(encode(item) for item in value.items)}])"
    if isinstance(value, PackedStringArray):
        return f"PackedStringArray({', '.join(_encode_string(item) for item in value.items)})"
    if isinstance(value, (list, tuple)):
        return f"[{', '.join(encode(item) for item in value)}]"
    if isinstance(value, dict):
        if not value:
            return "{}"
        return "{\n" + ",\n".join(f"{encode(key)}: {encode(item)}" for key, item in value.items()) + "\n}"
    raise TypeError(f"cannot encode {type(value).__name__} as a Godot variant")
