"""Exports avatar parts (Character/*.img) and the avatar layer tables (zmap.img / smap.img)."""
from __future__ import annotations

from ..godot.tres import PackedStringArray, Rect2i, StringName, SubResource, TresDocument, TypedArray, Vector2i
from ..wz import NodeKind, WzNode
from .common import (AVATAR_DELAY_MS, DEFAULT_DELAY_MS, ExportContext, animation_resource, numbered_children, properties_of,
                     texture_resource)

PART_SCRIPT = "res://avatar/data/avatar_part_data.gd"
FRAME_SCRIPT = "res://avatar/data/avatar_frame_data.gd"
SPRITE_SCRIPT = "res://avatar/data/avatar_sprite_data.gd"
LAYER_SCRIPT = "res://avatar/data/avatar_layer_data.gd"
AFTERIMAGE_SCRIPT = "res://avatar/data/afterimage_data.gd"
ANIMATION_SET_SCRIPT = "res://core/sprite_animation_set_data.gd"
HIT_EFFECTS_IMAGE = "Character/Afterimage/hit.img"
CASH_WEAPON_LINKS_SCRIPT = "res://avatar/data/cash_weapon_link_data.gd"
CASH_WEAPON_LINKS_IMAGE = "Character/Weapon/LinkCashWeaponData.img"
CASH_WEAPON_FAMILY = 170

# Children of an action that hold sprites shared by the action frames rather than being actions themselves.
NON_ACTION_NODES = frozenset({"info"})


def character_image_path(category: str, item_id: int) -> str:
    """Returns e.g. ``Character/00002000.img`` (category "") or ``Character/Face/00020000.img``."""
    folder = f"{category}/" if category else ""
    return f"Character/{folder}{item_id:08d}.img"


def _sprite(context: ExportContext, document: TresDocument, image_path: str, image_dir: str,
            part: WzNode) -> SubResource:
    canvas = part.resolve()
    map_points = {}
    for point in canvas.child("map") or []:
        if point.kind is NodeKind.VECTOR:
            map_points[point.name] = Vector2i(*point.value)
    layer = canvas.get("z", "")
    return document.sub(SPRITE_SCRIPT, {
        "part_name": StringName(part.name),
        "texture": texture_resource(context, document, image_path, canvas, image_dir),
        "origin": Vector2i(*canvas.get_vector("origin")),
        "layer": StringName(layer if isinstance(layer, str) else str(layer)),
        "map_points": map_points,
        "group": StringName(canvas.get_string("group")),
    })


def _frame(context: ExportContext, document: TresDocument, image_path: str, image_dir: str,
           frame: WzNode) -> SubResource:
    frame = frame.resolve()
    sprites = [
        _sprite(context, document, image_path, image_dir, part)
        for part in frame
        if part.resolve().kind is NodeKind.CANVAS
    ]
    return document.sub(FRAME_SCRIPT, {
        "delay": frame.get_int("delay", AVATAR_DELAY_MS),
        "sprites": TypedArray(document.script(SPRITE_SCRIPT), sprites),
        "properties": properties_of(frame, frozenset({"delay"})),
    })


def _part_name(context: ExportContext, category: str, item_id: int) -> str:
    """The part's String/Eqp.img name (Classic World: "ClassicWorld/<category>/<id>"; the heads 12000 + skin are
    named under "Skin"), "" when missing."""
    if not context.wz.has_image("String/Eqp.img"):
        return ""
    root = context.wz.image("String/Eqp.img").child("ClassicWorld")
    if root is None:
        return ""
    folder = category or ("Skin" if 12000 <= item_id < 13000 else "")
    node = root.child(folder) if folder else None
    entry = node.child(str(item_id)) if node is not None else None
    return entry.get_string("name") if entry is not None else ""


def _part_actions(context: ExportContext, document: TresDocument, image_path: str, image_dir: str,
                  node: WzNode) -> dict:
    """The frames of every action below ``node`` (a part's image, or one weapon type folder of a cash weapon)."""
    actions = {}
    for action in node:
        if action.name in NON_ACTION_NODES:
            continue
        resolved = action.resolve()
        frames = numbered_children(resolved)
        if frames:
            actions[action.name] = [_frame(context, document, image_path, image_dir, frame) for frame in frames]
        elif any(child.resolve().kind is NodeKind.CANVAS for child in resolved):
            actions[action.name] = [_frame(context, document, image_path, image_dir, resolved)]
    return actions


def is_cash_weapon(category: str, item_id: int) -> bool:
    """Cash weapons (170xxxx) keep their actions per covered weapon type: ``<type>/<action>/<frame>``."""
    return category == "Weapon" and item_id // 10000 == CASH_WEAPON_FAMILY


def export_avatar_part(context: ExportContext, category: str, item_id: int) -> str:
    """Converts one Character image into ``assets/character/<category>/<id>.tres``. A cash weapon's weapon type
    folders ("30", "47", ...) go into ``weapon_types`` as the client has them (a folder that links to another one
    shares its frames); which folder draws is the game's lookup."""
    image_path = character_image_path(category, item_id)
    root = context.wz.image(image_path)
    folder = category.lower() if category else "base"
    image_dir = f"character/{folder}/{item_id:08d}"
    document = TresDocument(PART_SCRIPT, "AvatarPartData")
    weapon_types = {}
    if is_cash_weapon(category, item_id):
        exported = {}
        for type_folder in root:
            if not type_folder.name.isdigit():
                continue
            resolved = type_folder.resolve()
            if id(resolved) not in exported:
                exported[id(resolved)] = _part_actions(context, document, image_path, image_dir, resolved)
            weapon_types[int(type_folder.name)] = exported[id(resolved)]
    document.properties.update({
        "id": item_id,
        "item_name": _part_name(context, category, item_id),
        "info": properties_of(root.child("info") or WzNode("info")),
        "actions": _part_actions(context, document, image_path, image_dir, root),
    })
    if weapon_types:
        document.properties["weapon_types"] = weapon_types
    return context.write(document, f"character/{folder}/{item_id:08d}.tres")


def export_cash_weapon_links(context: ExportContext) -> str | None:
    """Converts ``Character/Weapon/LinkCashWeaponData.img`` (the weapon type a cash weapon without a folder for
    the worn weapon's type draws instead, and its frame links) into ``assets/character/cash_weapon_links.tres``;
    None when the client has none."""
    if not context.wz.has_image(CASH_WEAPON_LINKS_IMAGE):
        return None
    root = context.wz.image(CASH_WEAPON_LINKS_IMAGE)
    document = TresDocument(CASH_WEAPON_LINKS_SCRIPT, "CashWeaponLinkData")
    document.properties.update({
        "weapon_types": {int(node.name): int(node.value) for node in root.child("weaponType") or []
                         if node.name.isdigit()},
        "frames": {node.name: str(node.value) for node in root.child("action") or []},
    })
    return context.write(document, "character/cash_weapon_links.tres")


def export_afterimage(context: ExportContext, name: str) -> str | None:
    """Converts ``Character/Afterimage/<name>.img`` into ``assets/character/afterimage/<name>.tres``: per
    mastery set and action, the attack range and the trail animations by the body frame they start on. None
    when the client has no such afterimage."""
    image_path = f"Character/Afterimage/{name}.img"
    if not context.wz.has_image(image_path):
        return None
    document = TresDocument(AFTERIMAGE_SCRIPT, "AfterimageData")
    ranges = {}
    trails = {}
    for bucket in context.wz.image(image_path):
        if not bucket.name.isdigit():
            continue
        actions = {}
        action_trails = {}
        for action in bucket:
            action = action.resolve()
            if action.child("lt") is not None and action.child("rb") is not None:
                left, top = action.get_vector("lt")
                right, bottom = action.get_vector("rb")
                actions[StringName(action.name)] = Rect2i(left, top, right - left, bottom - top)
            by_frame = {}
            for child in action:
                if child.name.isdigit():
                    animation = animation_resource(context, document, image_path, child,
                                                   f"character/afterimage/{name}")
                    if animation is not None:
                        by_frame[int(child.name)] = animation
            if by_frame:
                action_trails[StringName(action.name)] = by_frame
        ranges[int(bucket.name)] = actions
        trails[int(bucket.name)] = action_trails
    document.properties.update({"ranges": ranges, "trails": trails})
    return context.write(document, f"character/afterimage/{name}.tres")


def export_hit_effects(context: ExportContext) -> str | None:
    """Converts the basic attacks' hit effects (``Character/Afterimage/hit.img``: sword1, sword2, swordF, mace1,
    ...) into ``assets/character/afterimage/hit.tres``; None when the client has none."""
    if not context.wz.has_image(HIT_EFFECTS_IMAGE):
        return None
    document = TresDocument(ANIMATION_SET_SCRIPT, "SpriteAnimationSetData")
    animations = {}
    for effect in context.wz.image(HIT_EFFECTS_IMAGE):
        animation = animation_resource(context, document, HIT_EFFECTS_IMAGE, effect, "character/afterimage/hit")
        if animation is not None:
            animations[effect.name] = animation
    document.properties.update({"animations": animations})
    return context.write(document, "character/afterimage/hit.tres")


def export_avatar_layers(context: ExportContext) -> str:
    """Converts zmap.img (layer order) and smap.img (slot coverage) into one AvatarLayerData resource."""
    zmap = context.wz.image("zmap.img") if context.wz.has_image("zmap.img") else context.wz.image("Base/zmap.img")
    smap = context.wz.image("smap.img") if context.wz.has_image("smap.img") else context.wz.image("Base/smap.img")
    document = TresDocument(LAYER_SCRIPT, "AvatarLayerData")
    document.properties.update({
        "order": PackedStringArray([node.name for node in zmap]),
        "slots": {node.name: node.value or "" for node in smap},
    })
    return context.write(document, "character/avatar_layers.tres")
