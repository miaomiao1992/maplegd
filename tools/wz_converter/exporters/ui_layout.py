"""Exports declarative UI window images (UI/<name>.img, e.g. StatusBar) as one UiLayoutData resource."""
from __future__ import annotations

from ..godot.tres import PackedStringArray, TresDocument, Vector2i
from ..wz import NodeKind, WzNode
from .common import ExportContext, animation_resource, sprite_resource

UI_LAYOUT_SCRIPT = "res://ui/data/ui_layout_data.gd"
# The states a "button:" node draws (decomp/spec/ui.md "Declarative layout nodes").
BUTTON_STATES = ("normal", "pressed", "disabled", "mouseOver", "keyFocused", "checked")


def export_ui_layout(context: ExportContext, name: str) -> str | None:
    """Converts ``UI/<name>.img`` into ``assets/ui/<name>.tres``. Every piece is keyed by its path in the image
    ("gauge/layer:gaugeHp"): canvases, animations (numbered canvases with delays, e.g. "alertHP"), character sets
    (named canvases such as a digit font, e.g. "gauge/number"), buttons (their state animations and id) and
    "vector:" points, plain values (numbers and strings, e.g. KeyBindings' palette "pid/0"), plus every path in the
    image's order (the draw order). None when the client has no such image."""
    image_path = f"UI/{name}.img"
    if not context.wz.has_image(image_path):
        return None
    document = TresDocument(UI_LAYOUT_SCRIPT, "UiLayoutData")
    image_dir = f"ui/{name}"
    layout = {"canvases": {}, "animations": {}, "sets": {}, "buttons": {}, "button_ids": {}, "vectors": {},
              "values": {}, "order": []}
    _walk(context, document, image_path, context.wz.image(image_path), "", image_dir, layout)
    layout["order"] = PackedStringArray(layout["order"])
    document.properties.update(layout)
    return context.write(document, f"ui/{name}.tres")


def export_map_helper(context: ExportContext) -> str | None:
    """Converts the minimap's markers and the maps' marks of ``Map/MapHelper.img`` ("minimap/user", "mark/<name>")
    into ``assets/ui/MapHelper.tres`` (a UiLayoutData, read like a UI image)."""
    return _export_parts(context, "Map/MapHelper.img", ("minimap", "mark", "worldMap", "weather"), "MapHelper")


def export_world_maps(context: ExportContext) -> list[str]:
    """Converts every ``Map/WorldMap/WorldMap<nnn>.img`` (its BaseImg and MapList spots: "MapList/<i>/spot", "type",
    "mapNo/<j>", "title") into ``assets/ui/WorldMap<nnn>.tres``."""
    written = []
    for index in range(1000):
        name = f"WorldMap{index:03d}"
        image_path = f"Map/WorldMap/{name}.img"
        if not context.wz.has_image(image_path):
            continue
        path = _export_parts(context, image_path, ("info", "BaseImg", "MapList"), name)
        if path:
            written.append(path)
    return written


def export_area_codes(context: ExportContext) -> str | None:
    """Converts ``Map/Map/AreaCode.img`` (map area = id / 10,000,000 → its continent; items.md "Return scrolls" 2)
    into ``assets/ui/AreaCode.tres``, its values keyed by the two-digit area ("00", "01", …)."""
    image_path = "Map/Map/AreaCode.img"
    if not context.wz.has_image(image_path):
        return None
    document = TresDocument(UI_LAYOUT_SCRIPT, "UiLayoutData")
    layout = {"canvases": {}, "animations": {}, "sets": {}, "buttons": {}, "button_ids": {}, "vectors": {},
              "values": {}, "order": []}
    _walk(context, document, image_path, context.wz.image(image_path), "", "ui/AreaCode", layout)
    layout["order"] = PackedStringArray(layout["order"])
    document.properties.update(layout)
    return context.write(document, "ui/AreaCode.tres")


def export_reactor(context: ExportContext, reactor_id: int) -> str | None:
    """Converts ``Reactor/<id>.img`` into ``assets/reactor/<id>.tres`` (a UiLayoutData): each state's idle frames
    "<state>/<i>", its "<state>/hit" animation, its events "<state>/event/<i>/type" / "state" (and their own "hit"),
    the root "hit" and "action"."""
    image_path = f"Reactor/{reactor_id:07d}.img"
    if not context.wz.has_image(image_path):
        return None
    document = TresDocument(UI_LAYOUT_SCRIPT, "UiLayoutData")
    layout = {"canvases": {}, "animations": {}, "sets": {}, "buttons": {}, "button_ids": {}, "vectors": {},
              "values": {}, "order": []}
    _walk(context, document, image_path, context.wz.image(image_path), "", f"reactor/{reactor_id:07d}", layout)
    layout["order"] = PackedStringArray(layout["order"])
    document.properties.update(layout)
    return context.write(document, f"reactor/{reactor_id:07d}.tres")


def export_map_clock(context: ExportContext) -> str | None:
    """Converts the field clocks' art of ``Map/Obj/etc.img`` ("timer/backgrnd", "clock/fontTime/0") into
    ``assets/ui/MapClock.tres``."""
    return _export_parts(context, "Map/Obj/etc.img", ("timer", "clock"), "MapClock")


def _export_parts(context: ExportContext, image_path: str, parts: tuple[str, ...], name: str) -> str | None:
    """Converts the ``parts`` subtrees of ``image_path`` into ``assets/ui/<name>.tres``, keyed "<part>/<path>"."""
    if not context.wz.has_image(image_path):
        return None
    document = TresDocument(UI_LAYOUT_SCRIPT, "UiLayoutData")
    layout = {"canvases": {}, "animations": {}, "sets": {}, "buttons": {}, "button_ids": {}, "vectors": {},
              "values": {}, "order": []}
    root = context.wz.image(image_path)
    for part in parts:
        node = root.child(part)
        if node is not None:
            _walk(context, document, image_path, node.resolve(), part + "/", f"ui/{name}", layout)
    layout["order"] = PackedStringArray(layout["order"])
    document.properties.update(layout)
    return context.write(document, f"ui/{name}.tres")


def _walk(context: ExportContext, document: TresDocument, image_path: str, node: WzNode, prefix: str,
          image_dir: str, layout: dict) -> None:
    for child_name, child in node.children.items():
        path = prefix + child_name
        resolved = child.resolve()
        layout["order"].append(path)
        if resolved.kind is NodeKind.CANVAS:
            layout["canvases"][path] = sprite_resource(context, document, image_path, resolved, image_dir)
        elif resolved.kind is NodeKind.VECTOR:
            layout["vectors"][path] = Vector2i(*resolved.value)
        elif resolved.kind in (NodeKind.INT, NodeKind.FLOAT, NodeKind.STRING):
            layout["values"][path] = resolved.value
        elif resolved.kind is NodeKind.PROPERTY and child_name.startswith("button:"):
            states = {}
            for state in BUTTON_STATES:
                state_node = resolved.child(state)
                if state_node is not None:
                    animation = animation_resource(context, document, image_path, state_node, image_dir)
                    if animation is not None:
                        states[state] = animation
            layout["buttons"][path] = states
            layout["button_ids"][path] = resolved.get_int("id", 0)
        elif resolved.kind is NodeKind.PROPERTY:
            canvases = {name: grand.resolve() for name, grand in resolved.children.items()
                        if grand.resolve().kind is NodeKind.CANVAS}
            # Only a node made of canvases alone is an animation or a set (a font); others are groups.
            if len(canvases) != len(resolved.children):
                canvases = {}
            # Digit names make an animation only as a run 0, 1, 2…; sparse ones (KeyBindings' "key/1".."key/88",
            # "icon/0".."icon/401") are named canvases, a set.
            consecutive = sorted(int(name) for name in canvases) == list(range(len(canvases))) \
                if all(name.isdigit() for name in canvases) else False
            # A run with a gap but timed frames (Cursor "7": 0, 1, 2, 4) is still an animation; the client plays
            # it up to the gap.
            if not consecutive and canvases and all(name.isdigit() for name in canvases) and "0" in canvases \
                    and all(canvas.child("delay") is not None for canvas in canvases.values()):
                consecutive = True
            if canvases and consecutive:
                animation = animation_resource(context, document, image_path, resolved, image_dir)
                if animation is not None:
                    layout["animations"][path] = animation
            elif canvases:
                layout["sets"][path] = {name: sprite_resource(context, document, image_path, canvas, image_dir)
                                        for name, canvas in canvases.items()}
            _walk(context, document, image_path, resolved, path + "/", image_dir, layout)
