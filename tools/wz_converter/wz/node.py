"""Property-tree nodes parsed from WZ images."""
from __future__ import annotations

from dataclasses import dataclass, field
from enum import Enum


class NodeKind(Enum):
    PROPERTY = "property"
    NULL = "null"
    INT = "int"
    FLOAT = "float"
    STRING = "string"
    VECTOR = "vector"
    CANVAS = "canvas"
    CONVEX = "convex"
    UOL = "uol"
    SOUND = "sound"


@dataclass
class CanvasInfo:
    """Location and layout of a canvas' compressed pixel data inside the archive."""

    width: int
    height: int
    pixel_format: int
    scale: int
    data_offset: int
    data_length: int


@dataclass
class SoundInfo:
    """Location of a Sound_DX8 node's audio inside the archive: the raw data (MP3 frames for MPEG sounds, PCM for
    WAVE ones), its length in milliseconds and the media header (GUIDs and the WAVEFORMATEX)."""

    data_offset: int
    data_length: int
    duration_ms: int
    header: bytes


@dataclass(eq=False)
class WzNode:
    """A named node of an image's property tree.

    ``value`` holds the scalar for INT/FLOAT/STRING/UOL nodes, an ``(x, y)`` tuple for VECTOR nodes and a
    ``CanvasInfo`` for CANVAS nodes. Children keep the archive's original order.
    """

    name: str
    kind: NodeKind = NodeKind.PROPERTY
    value: object = None
    parent: "WzNode | None" = None
    children: dict[str, "WzNode"] = field(default_factory=dict)

    def add(self, child: "WzNode") -> "WzNode":
        child.parent = self
        self.children[child.name] = child
        return child

    @property
    def path(self) -> str:
        parts = []
        node = self
        while node is not None:
            parts.append(node.name)
            node = node.parent
        return "/".join(reversed(parts))

    def child(self, path: str) -> "WzNode | None":
        """Returns the descendant at a slash-separated path, following UOLs and ``..``; None if missing."""
        node: WzNode | None = self
        for part in path.split("/"):
            if node is None:
                return None
            node = node.resolve()
            if part in ("", "."):
                continue
            node = node.parent if part == ".." else node.children.get(part)
        return node.resolve() if node is not None else None

    def resolve(self, depth: int = 0) -> "WzNode":
        """Follows UOL links to the node they point at (relative to this node's parent)."""
        if self.kind is not NodeKind.UOL or depth > 16 or self.parent is None:
            return self
        target = self.parent.child(str(self.value))
        return target.resolve(depth + 1) if target is not None else self

    def get(self, path: str, default=None):
        node = self.child(path)
        if node is None or node.value is None:
            return default
        return node.value

    def get_int(self, path: str, default: int = 0) -> int:
        value = self.get(path, default)
        if isinstance(value, str):
            try:
                return int(value)
            except ValueError:
                return default
        return int(value) if isinstance(value, (int, float)) else default

    def get_float(self, path: str, default: float = 0.0) -> float:
        value = self.get(path, default)
        if isinstance(value, str):
            try:
                return float(value)
            except ValueError:
                return default
        return float(value) if isinstance(value, (int, float)) else default

    def get_string(self, path: str, default: str = "") -> str:
        value = self.get(path, default)
        return str(value) if value is not None else default

    def get_vector(self, path: str, default: tuple[int, int] = (0, 0)) -> tuple[int, int]:
        node = self.child(path)
        return node.value if node is not None and node.kind is NodeKind.VECTOR else default

    def __iter__(self):
        return iter(self.children.values())

    def __len__(self) -> int:
        return len(self.children)

    def __repr__(self) -> str:
        return f"WzNode({self.path!r}, {self.kind.value}, {self.value!r})"
