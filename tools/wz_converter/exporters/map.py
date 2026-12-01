"""Exports maps (Map/Map/*.img) and the tile, object and background sets they reference."""
from __future__ import annotations

from dataclasses import dataclass, field

from ..godot.tres import Rect2i, SubResource, TresDocument, TypedArray, Vector2i
from ..wz import NodeKind, WzFileSystem, WzNode
from .common import ExportContext, animation_resource, numbered_children, properties_of, sprite_resource

MAP_SCRIPT = "res://field/data/map_data.gd"
INFO_SCRIPT = "res://field/data/map_info_data.gd"
FOOTHOLD_SCRIPT = "res://field/data/foothold_data.gd"
LADDER_ROPE_SCRIPT = "res://field/data/ladder_rope_data.gd"
PORTAL_SCRIPT = "res://field/data/portal_data.gd"
LIFE_SCRIPT = "res://field/data/life_data.gd"
BACKGROUND_SCRIPT = "res://field/data/background_data.gd"
LAYER_SCRIPT = "res://field/data/map_layer_data.gd"
MINIMAP_SCRIPT = "res://field/data/minimap_data.gd"
FIELD_GENERATOR_SCRIPT = "res://field/data/field_generator_data.gd"
TILE_SCRIPT = "res://field/data/map_tile_data.gd"
OBJECT_SCRIPT = "res://field/data/map_object_data.gd"
TILE_SET_SCRIPT = "res://field/data/map_tile_set_data.gd"
OBJECT_SET_SCRIPT = "res://field/data/map_object_set_data.gd"
BACKGROUND_SET_SCRIPT = "res://field/data/map_background_set_data.gd"
ANIMATION_SET_SCRIPT = "res://core/sprite_animation_set_data.gd"

LAYER_COUNT = 8
INFO_FIELDS = frozenset({"bgm", "returnMap", "forcedReturn", "town", "swim", "fly", "fs", "mobRate",
                         "VRLeft", "VRTop", "VRRight", "VRBottom", "VRLimit", "fieldLimit"})
VIEW_RANGE_EDGES = ("VRLeft", "VRTop", "VRRight", "VRBottom")
PORTAL_FIELDS = frozenset({"pn", "pt", "x", "y", "tm", "tn", "script"})
# Map object frames default to 120 ms (map-rendering.md 5).
OBJECT_DELAY_MS = 120
OBJECT_FIELDS = frozenset({"oS", "l0", "l1", "l2", "x", "y", "z", "zM", "f"})


@dataclass
class MapReferences:
    """Set images and life templates referenced by the exported maps."""

    tile_sets: set[str] = field(default_factory=set)
    object_sets: set[str] = field(default_factory=set)
    background_sets: set[str] = field(default_factory=set)
    mobs: set[int] = field(default_factory=set)
    npcs: set[int] = field(default_factory=set)
    reactors: set[int] = field(default_factory=set)


def map_image_path(wz: WzFileSystem, map_id: int) -> str:
    """Returns where a map lives: ``Map/Map/Map<n>/`` in release clients, directly in ``Map/Map/`` in the alpha."""
    grouped = f"Map/Map/Map{map_id // 100000000}/{map_id:09d}.img"
    flat = f"Map/Map/{map_id:09d}.img"
    return flat if not wz.has_image(grouped) and wz.has_image(flat) else grouped


def _sorted_numeric(node: WzNode | None) -> list[WzNode]:
    if node is None:
        return []
    return sorted(node, key=lambda child: int(child.name) if child.name.lstrip("-").isdigit() else 1 << 31)


def _no_skill(node: WzNode | None) -> dict:
    """The map's "noSkill" node: banned skill ids ("skill"), banned job levels ("class"), exempt ids ("classExcept")
    and the date gate ("start"), as lists (decomp/spec/field.md "noSkill")."""
    if node is None:
        return {}
    result = {}
    for key in ("skill", "class", "classExcept"):
        child = node.child(key)
        if child is not None:
            result[key] = [int(entry.value) for entry in child if entry.value is not None]
    if node.child("start") is not None:
        result["start"] = node.get_string("start")
    return result


def _info(document: TresDocument, info: WzNode | None, no_skill: WzNode | None = None) -> SubResource:
    info = info or WzNode("info")
    properties = properties_of(info, INFO_FIELDS)
    banned = _no_skill(no_skill)
    if banned:
        properties["noSkill"] = banned
    return document.sub(INFO_SCRIPT, {
        "bgm": info.get_string("bgm"),
        "return_map": info.get_int("returnMap", 999999999),
        "forced_return": info.get_int("forcedReturn", 999999999),
        "town": info.get_int("town") != 0,
        "swim": info.get_int("swim") != 0,
        "fly": info.get_int("fly") != 0,
        "field_speed": info.get_float("fs"),
        "mob_rate": info.get_float("mobRate", 1.0),
        "view_range_edges": sum(1 << bit for bit, key in enumerate(VIEW_RANGE_EDGES) if info.child(key) is not None),
        "view_range_left": info.get_int("VRLeft"),
        "view_range_top": info.get_int("VRTop"),
        "view_range_right": info.get_int("VRRight"),
        "view_range_bottom": info.get_int("VRBottom"),
        "view_range_limits_movement": info.get_int("VRLimit") != 0,
        "field_limit": info.get_int("fieldLimit"),
        "properties": properties,
    })


def _footholds(document: TresDocument, root: WzNode | None) -> list[SubResource]:
    # Stored order, not numeric: the client builds its per-group foothold lists in this order (and mobs pick
    # from them by index).
    footholds = []
    for layer in (root or []):
        for group in layer:
            for foothold in group:
                footholds.append(document.sub(FOOTHOLD_SCRIPT, {
                    "id": int(foothold.name),
                    "layer": int(layer.name),
                    "group": int(group.name),
                    "x1": foothold.get_int("x1"),
                    "y1": foothold.get_int("y1"),
                    "x2": foothold.get_int("x2"),
                    "y2": foothold.get_int("y2"),
                    "prev_id": foothold.get_int("prev"),
                    "next_id": foothold.get_int("next"),
                    "force": foothold.get_int("force"),
                    "cant_through": foothold.get_int("cantThrough") != 0,
                    "forbid_fall_down": foothold.get_int("forbidFallDown") != 0,
                }))
    return footholds


def _ladder_ropes(document: TresDocument, root: WzNode | None) -> list[SubResource]:
    return [document.sub(LADDER_ROPE_SCRIPT, {
        "id": int(item.name),
        "is_ladder": item.get_int("l") != 0,
        "has_upper_foothold": item.get_int("uf") != 0,
        "x": item.get_int("x"),
        "y1": item.get_int("y1"),
        "y2": item.get_int("y2"),
        "layer": item.get_int("page"),
    }) for item in _sorted_numeric(root)]


def _portals(document: TresDocument, root: WzNode | None) -> list[SubResource]:
    return [document.sub(PORTAL_SCRIPT, {
        "id": int(item.name),
        "portal_name": item.get_string("pn"),
        "type": item.get_int("pt"),
        "x": item.get_int("x"),
        "y": item.get_int("y"),
        "target_map": item.get_int("tm", 999999999),
        "target_portal_name": item.get_string("tn"),
        "script_name": item.get_string("script"),
        "properties": properties_of(item, PORTAL_FIELDS),
    }) for item in _sorted_numeric(root)]


def _life(document: TresDocument, root: WzNode | None, references: MapReferences) -> list[SubResource]:
    life = []
    for item in _sorted_numeric(root):
        is_npc = item.get_string("type") == "n"
        template_id = item.get_int("id")
        (references.npcs if is_npc else references.mobs).add(template_id)
        life.append(document.sub(LIFE_SCRIPT, {
            "id": int(item.name),
            "type": 1 if is_npc else 0,
            "template_id": template_id,
            "x": item.get_int("x"),
            "y": item.get_int("y"),
            "cy": item.get_int("cy"),
            "foothold_id": item.get_int("fh"),
            "flipped": item.get_int("f") != 0,
            "range_left": item.get_int("rx0"),
            "range_right": item.get_int("rx1"),
            "respawn_time": item.get_int("mobTime"),
            "hidden": item.get_int("hide") != 0,
        }))
    return life


def _backgrounds(document: TresDocument, root: WzNode | None, references: MapReferences) -> list[SubResource]:
    backgrounds = []
    for item in _sorted_numeric(root):
        set_name = item.get_string("bS")
        if set_name:
            references.background_sets.add(set_name)
        backgrounds.append(document.sub(BACKGROUND_SCRIPT, {
            "id": int(item.name),
            "background_set_name": set_name,
            "number": item.get_int("no"),
            "animated": item.get_int("ani") != 0,
            "x": item.get_int("x"),
            "y": item.get_int("y"),
            "rx": item.get_int("rx"),
            "ry": item.get_int("ry"),
            "cx": item.get_int("cx"),
            "cy": item.get_int("cy"),
            "type": item.get_int("type"),
            "alpha": item.get_int("a", 255),
            "front": item.get_int("front") != 0,
            "flipped": item.get_int("f") != 0,
            "flow": item.child("flowX") is not None or item.child("flowY") is not None,
            "flow_x": item.get_int("flowX"),
            "flow_y": item.get_int("flowY"),
        }))
    return backgrounds


def _layers(document: TresDocument, root: WzNode, references: MapReferences) -> list[SubResource]:
    layers = []
    for index in range(LAYER_COUNT):
        layer = root.child(str(index)) or WzNode(str(index))
        tile_set = layer.get_string("info/tS")
        tiles = [document.sub(TILE_SCRIPT, {
            "x": tile.get_int("x"),
            "y": tile.get_int("y"),
            "variant": tile.get_string("u"),
            "number": tile.get_int("no"),
            "z_m": tile.get_int("zM"),
        }) for tile in _sorted_numeric(layer.child("tile"))]
        if tiles and tile_set:
            references.tile_sets.add(tile_set)
        objects = []
        for obj in _sorted_numeric(layer.child("obj")):
            set_name = obj.get_string("oS")
            references.object_sets.add(set_name)
            objects.append(document.sub(OBJECT_SCRIPT, {
                "object_set_name": set_name,
                "animation_path": "/".join(obj.get_string(key) for key in ("l0", "l1", "l2")),
                "x": obj.get_int("x"),
                "y": obj.get_int("y"),
                "z": obj.get_int("z"),
                "z_m": obj.get_int("zM"),
                "flipped": obj.get_int("f") != 0,
                "properties": properties_of(obj, OBJECT_FIELDS),
            }))
        layers.append(document.sub(LAYER_SCRIPT, {
            "tile_set_name": tile_set,
            "tiles": TypedArray(document.script(TILE_SCRIPT), tiles),
            "objects": TypedArray(document.script(OBJECT_SCRIPT), objects),
        }))
    return layers


MAP_STRINGS_IMAGE = "String/Map.img"


def _reactors(root: WzNode, references: MapReferences) -> list[dict]:
    """The map's reactor placements ("reactor/<n>": id, x, y, f, reactorTime, name); the server spawns them."""
    placed = []
    node = root.child("reactor")
    for entry in _sorted_numeric(node.resolve() if node is not None else None):
        entry = entry.resolve()
        reactor_id = int(entry.get_string("id") or entry.get_int("id"))
        references.reactors.add(reactor_id)
        placed.append({"id": reactor_id, "x": entry.get_int("x"), "y": entry.get_int("y"),
                       "flipped": entry.get_int("f") != 0, "time": entry.get_int("reactorTime"),
                       "name": entry.get_string("name")})
    return placed


def _minimap(context: ExportContext, document: TresDocument, image_path: str, map_id: int,
             node: WzNode | None) -> SubResource | None:
    """The map's "miniMap": its canvas and the world area it covers (decomp/spec/ui-drawing.md "Minimap")."""
    canvas = node.child("canvas") if node is not None else None
    if canvas is None or canvas.resolve().kind is not NodeKind.CANVAS:
        return None
    return document.sub(MINIMAP_SCRIPT, {
        "canvas": sprite_resource(context, document, image_path, canvas, f"map/minimap/{map_id:09d}"),
        "width": node.get_int("width"),
        "height": node.get_int("height"),
        "center_x": node.get_int("centerX"),
        "center_y": node.get_int("centerY"),
        "mag": node.get_int("mag"),
    })


def _map_names(context: ExportContext, map_id: int) -> dict:
    """The map's "mapName" and "streetName" from String/Map.img (grouped by region, ids 9 digits in CW)."""
    names = {"map_name": "", "street_name": "", "map_desc": ""}
    if not context.wz.has_image(MAP_STRINGS_IMAGE):
        return names
    for region in context.wz.image(MAP_STRINGS_IMAGE):
        entry = region.resolve().child(f"{map_id:09d}") or region.resolve().child(str(map_id))
        if entry is None:
            continue
        for key, wz_key in (("map_name", "mapName"), ("street_name", "streetName"), ("map_desc", "mapDesc")):
            found = entry.resolve().child(wz_key)
            if found is not None and found.resolve().value is not None:
                names[key] = str(found.resolve().value)
        break
    return names


def export_map(context: ExportContext, map_id: int, references: MapReferences, image_path: str = "",
               output: str = "") -> str:
    """Converts one map into ``assets/map/map/<id>.tres`` and records what it references. ``image_path`` and
    ``output`` convert a map image found elsewhere (the login stage, UI/MapLogin.img) under another name."""
    image_path = image_path or map_image_path(context.wz, map_id)
    root = context.wz.image(image_path)
    document = TresDocument(MAP_SCRIPT, "MapData")
    info = _info(document, root.child("info"), root.child("noSkill"))
    footholds = _footholds(document, root.child("foothold"))
    ladder_ropes = _ladder_ropes(document, root.child("ladderRope"))
    portals = _portals(document, root.child("portal"))
    life = _life(document, root.child("life"), references)
    backgrounds = _backgrounds(document, root.child("back"), references)
    layers = _layers(document, root, references)
    minimap = _minimap(context, document, image_path, map_id, root.child("miniMap"))
    reactors = _reactors(root, references)
    seat = root.child("seat")
    seats = [Vector2i(*entry.resolve().value) for entry in _sorted_numeric(seat.resolve() if seat is not None else None)
             if entry.resolve().kind is NodeKind.VECTOR]
    if seats:
        document.properties["seats"] = TypedArray("Vector2i", seats)
    if reactors:
        document.properties["reactors"] = reactors
    if minimap is not None:
        document.properties["minimap"] = minimap
    ship = root.child("shipObj")
    if ship is not None:
        ship = ship.resolve()
        art_path = ship.get_string("shipObj")
        image_name, _, inner = art_path.partition(".img/")
        art = context.wz.image(image_name + ".img").child(inner) if context.wz.has_image(image_name + ".img") else None
        document.properties["ship"] = {
            "x": ship.get_int("x"), "x0": ship.get_int("x0"), "y": ship.get_int("y"), "t_move": ship.get_int("tMove"),
            "flipped": ship.get_int("f") != 0, "kind": ship.get_int("shipKind"),
            "art": animation_resource(context, document, image_name + ".img", art, "map/ship") if art is not None
            else None,
        }
    # The "area" rects (KPQ's rope / platform / barrel spots), read only by the server (field.md KPQ).
    area = root.child("area")
    areas = []
    for entry in _sorted_numeric(area.resolve() if area is not None else None):
        node = entry.resolve()
        x1, y1, x2, y2 = node.get_int("x1"), node.get_int("y1"), node.get_int("x2"), node.get_int("y2")
        areas.append(Rect2i(x1, y1, x2 - x1, y2 - y1))
    if areas:
        document.properties["areas"] = TypedArray("Rect2i", areas)
    clock = root.child("clock")
    if clock is not None:
        clock = clock.resolve()
        document.properties["clock"] = Rect2i(clock.get_int("x"), clock.get_int("y"), clock.get_int("width"),
                                              clock.get_int("height"))
    document.properties.update({
        "id": map_id,
        **_map_names(context, map_id),
        "info": info,
        "footholds": TypedArray(document.script(FOOTHOLD_SCRIPT), footholds),
        "ladder_ropes": TypedArray(document.script(LADDER_ROPE_SCRIPT), ladder_ropes),
        "portals": TypedArray(document.script(PORTAL_SCRIPT), portals),
        "life": TypedArray(document.script(LIFE_SCRIPT), life),
        "backgrounds": TypedArray(document.script(BACKGROUND_SCRIPT), backgrounds),
        "layers": TypedArray(document.script(LAYER_SCRIPT), layers),
    })
    return context.write(document, output or f"map/map/{map_id:09d}.tres")


def export_tile_set(context: ExportContext, name: str) -> str:
    image_path = f"Map/Tile/{name}.img"
    root = context.wz.image(image_path)
    document = TresDocument(TILE_SET_SCRIPT, "MapTileSetData")
    variants = {}
    for variant in root:
        if variant.name == "info":
            continue
        sprites = []
        for frame in numbered_children(variant):
            if frame.resolve().kind is NodeKind.CANVAS:
                sprites.append(sprite_resource(context, document, image_path, frame, f"map/tile/{name}"))
        variants[variant.name] = sprites
    document.properties["variants"] = variants
    return context.write(document, f"map/tile/{name}.tres")


def export_object_set(context: ExportContext, name: str) -> str:
    image_path = f"Map/Obj/{name}.img"
    root = context.wz.image(image_path)
    document = TresDocument(OBJECT_SET_SCRIPT, "MapObjectSetData")
    animations = {}
    for l0 in root:
        for l1 in l0:
            for l2 in l1:
                path = f"{l0.name}/{l1.name}/{l2.name}"
                animation = animation_resource(context, document, image_path, l2, f"map/obj/{name}",
                                               OBJECT_DELAY_MS)
                if animation is not None:
                    animations[path] = animation
    document.properties["animations"] = animations
    return context.write(document, f"map/obj/{name}.tres")


def export_background_set(context: ExportContext, name: str) -> str:
    image_path = f"Map/Back/{name}.img"
    root = context.wz.image(image_path)
    document = TresDocument(BACKGROUND_SET_SCRIPT, "MapBackgroundSetData")
    sprites = {}
    for item in root.child("back") or []:
        if item.resolve().kind is NodeKind.CANVAS and item.name.isdigit():
            sprites[int(item.name)] = sprite_resource(context, document, image_path, item, f"map/back/{name}")
    animations = {}
    for item in root.child("ani") or []:
        if item.name.isdigit():
            animation = animation_resource(context, document, image_path, item, f"map/back/{name}")
            if animation is not None:
                animations[int(item.name)] = animation
    document.properties.update({"sprites": sprites, "animations": animations})
    return context.write(document, f"map/back/{name}.tres")


MAP_HELPER_IMAGE = "Map/MapHelper.img"
PORTAL_SPRITES_PATH = "portal/game/pv"
DEFAULT_PORTAL_IMAGE = "default"
HIDDEN_PORTAL_SETS = ("ph", "psh")


def export_portal_sprites(context: ExportContext) -> str | None:
    """Converts the visible portals' animation (``Map/MapHelper.img/portal/game/pv``) into
    ``assets/map/portal.tres``, by portal ``image`` name: newer clients keep several ("default", "1", ...),
    older ones a single animation, stored as "default". None when the client has none."""
    if not context.wz.has_image(MAP_HELPER_IMAGE):
        return None
    sprites = context.wz.image(MAP_HELPER_IMAGE).child(PORTAL_SPRITES_PATH)
    if sprites is None:
        return None
    document = TresDocument(ANIMATION_SET_SCRIPT, "SpriteAnimationSetData")
    animations = {}
    if numbered_children(sprites):
        animation = animation_resource(context, document, MAP_HELPER_IMAGE, sprites, "map/portal")
        if animation is not None:
            animations[DEFAULT_PORTAL_IMAGE] = animation
    else:
        for image in sprites:
            animation = animation_resource(context, document, MAP_HELPER_IMAGE, image, "map/portal")
            if animation is not None:
                animations[image.name] = animation
    # The hidden portals' reveal (field.md Portals 7): "ph" (pt 10) and "psh" (pt 11), each image's portalStart,
    # portalContinue and portalExit, keyed "<set>/<image>/<phase>".
    for hidden_set in HIDDEN_PORTAL_SETS:
        node = context.wz.image(MAP_HELPER_IMAGE).child(f"portal/game/{hidden_set}")
        if node is None:
            continue
        for image in node:
            for phase in image:
                animation = animation_resource(context, document, MAP_HELPER_IMAGE, phase, "map/portal")
                if animation is not None:
                    animations[f"{hidden_set}/{image.name}/{phase.name}"] = animation
    if not animations:
        return None
    document.properties["animations"] = animations
    return context.write(document, "map/portal.tres")


def export_field_generator(context: ExportContext) -> str | None:
    """Converts ``Map/Map/FieldGenerator.img`` (instanced maps: template, baseMapID, term, count) into
    ``assets/map/field_generator.tres`` (a FieldGeneratorData)."""
    image_path = "Map/Map/FieldGenerator.img"
    if not context.wz.has_image(image_path):
        return None
    document = TresDocument(FIELD_GENERATOR_SCRIPT, "FieldGeneratorData")
    entries = []
    for entry in _sorted_numeric(context.wz.image(image_path)):
        entries.append({"template": entry.get_int("template"), "base": entry.get_int("baseMapID"),
                        "term": entry.get_int("term", 1), "count": entry.get_int("count")})
    document.properties["entries"] = TypedArray("Dictionary", entries)
    return context.write(document, "map/field_generator.tres")
