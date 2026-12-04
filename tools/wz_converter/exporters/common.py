"""Shared helpers: asset paths, texture export and generic WZ-to-Godot value conversion."""
from __future__ import annotations

from dataclasses import dataclass, field
from pathlib import Path

from ..godot.tres import Rect2i, SubResource, TresDocument, TypedArray, Vector2i
from ..wz import NodeKind, WzFileSystem, WzNode

ASSET_ROOT = "assets"

SPRITE_SCRIPT = "res://core/sprite_data.gd"
ANIMATION_SCRIPT = "res://core/sprite_animation_data.gd"

# A frame without a "delay" lasts 120 ms in CW: skill, mob skill, mob attack and hit art, mob actions, afterimages
# and effects alike (animation-and-effects.md 18z); NPC and pet actions use NPC_DELAY_MS.
DEFAULT_DELAY_MS = 120
NPC_DELAY_MS = 180
# Avatar body frames keep 100 (not in the RE's list; every live body frame has its own delay).
AVATAR_DELAY_MS = 100

# Canvas children that SpriteData stores in dedicated fields rather than in its properties dictionary, the
# links 64-bit clients use to point at the pixels, and the pixel hash .ms pack canvases carry.
SPRITE_FIELDS = frozenset({"origin", "z", "delay", "_outlink", "_inlink", "_hash"})


@dataclass
class ExportContext:
    """Where converted assets go. Each document packs its textures into atlas pages of its own."""

    wz: WzFileSystem
    project_dir: Path
    asset_root: str = ASSET_ROOT
    written: list[Path] = field(default_factory=list)
    # The res:// path each texture had as a PNG of its own (before atlases) mapped to its atlas page and region,
    # for migrating saved scenes that still point at those PNGs (--texture-map).
    texture_map: dict[str, tuple[str, Rect2i]] = field(default_factory=dict)

    def res_path(self, relative: str) -> str:
        return f"res://{self.asset_root}/{relative}"

    def file_path(self, relative: str) -> Path:
        return self.project_dir / self.asset_root / relative

    def write(self, document: TresDocument, relative: str) -> str:
        res_path = self.res_path(relative)
        self.written += document.write(self.file_path(relative), res_path)
        for label, region in document.atlas_regions.items():
            self.texture_map.setdefault(label, region)
        return res_path


def to_variant(node: WzNode):
    """Converts a WZ node into a plain Godot-encodable value (canvases and sounds are dropped)."""
    node = node.resolve()
    if node.kind in (NodeKind.INT, NodeKind.FLOAT, NodeKind.STRING):
        return node.value
    if node.kind is NodeKind.VECTOR:
        return Vector2i(*node.value)
    if node.kind is NodeKind.CONVEX:
        return [Vector2i(*child.value) for child in node if child.kind is NodeKind.VECTOR]
    if node.kind is NodeKind.PROPERTY:
        return {name: to_variant(child) for name, child in node.children.items()
                if child.resolve().kind not in (NodeKind.CANVAS, NodeKind.SOUND)}
    return None


def properties_of(node: WzNode, excluded: frozenset[str] = frozenset()) -> dict:
    """Converts every child of ``node`` that is not a canvas/sound and not in ``excluded``."""
    result = {}
    for name, child in node.children.items():
        if name in excluded or child.resolve().kind in (NodeKind.CANVAS, NodeKind.SOUND):
            continue
        result[name] = to_variant(child)
    return result


def numbered_children(node: WzNode) -> list[WzNode]:
    """Returns the children named 0, 1, 2... in numeric order (stopping at the first gap, like the client)."""
    frames = []
    index = 0
    while (child := node.child(str(index))) is not None:
        frames.append(child)
        index += 1
    return frames


def path_in_image(node: WzNode) -> str:
    """Returns the node's path below its image root, e.g. ``"stand1/0/body"``."""
    parts = []
    while node.parent is not None:
        parts.append(node.name)
        node = node.parent
    return "/".join(reversed(parts))


def _safe_file_path(path: str) -> str:
    """``path`` with characters Windows file names can't hold replaced (UI layout nodes are named like
    "canvas:backgrnd1", font glyphs like "." or "%")."""
    parts = []
    for part in path.split("/"):
        safe = "".join("_" if char in ':*?"<>|%' else char for char in part)
        parts.append(safe if safe.strip(".") else "dot" * len(safe))
    return "/".join(parts)


def texture_resource(context: ExportContext, document: TresDocument, image_path: str, canvas: WzNode,
                     image_dir: str) -> SubResource:
    """Packs ``canvas`` into the document's atlas (once per canvas, even when reached through UOLs) and returns its
    AtlasTexture sub-resource. ``<image_dir>/<path in image>.png`` names it in the texture map (where it was
    written as a PNG of its own before atlases)."""
    canvas = canvas.resolve()
    label = context.res_path(f"{image_dir}/{_safe_file_path(path_in_image(canvas))}.png")
    return document.texture(id(canvas), label, lambda: context.wz.decode(image_path, canvas))


def sprite_resource(context: ExportContext, document: TresDocument, image_path: str, canvas: WzNode,
                    image_dir: str, default_delay: int = DEFAULT_DELAY_MS) -> SubResource:
    """Adds a SpriteData sub-resource for ``canvas``, its texture packed into the document's atlas."""
    canvas = canvas.resolve()
    texture = texture_resource(context, document, image_path, canvas, image_dir)
    z_value = canvas.get("z", 0)
    return document.sub(SPRITE_SCRIPT, {
        "texture": texture,
        "origin": Vector2i(*canvas.get_vector("origin")),
        "z": z_value if isinstance(z_value, int) else 0,
        "delay": canvas.get_int("delay", default_delay),
        "properties": properties_of(canvas, SPRITE_FIELDS),
    })


def animation_resource(context: ExportContext, document: TresDocument, image_path: str, node: WzNode,
                       image_dir: str, default_delay: int = DEFAULT_DELAY_MS,
                       extra_properties: dict | None = None) -> SubResource | None:
    """Adds a SpriteAnimationData sub-resource built from the numbered canvas children of ``node``.

    ``extra_properties`` are merged under the node's own, for values kept on a parent node (an ItemEff effect's
    z and action, which every one of its state animations shares)."""
    node = node.resolve()
    frames = []
    for frame in numbered_children(node):
        resolved = frame.resolve()
        if resolved.kind is NodeKind.CANVAS:
            frames.append(sprite_resource(context, document, image_path, resolved, image_dir, default_delay))
    if not frames and node.kind is NodeKind.CANVAS:
        frames.append(sprite_resource(context, document, image_path, node, image_dir, default_delay))
    if not frames:
        return None
    excluded = frozenset(child.name for child in numbered_children(node))
    properties = dict(extra_properties or {})
    properties.update(properties_of(node, excluded))
    return document.sub(ANIMATION_SCRIPT, {
        "frames": TypedArray(document.script(SPRITE_SCRIPT), frames),
        "properties": properties,
    })
