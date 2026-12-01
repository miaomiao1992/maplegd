"""Exports items that aren't avatar parts: the ammunition ranged weapons fire (Item/Consume/020[67].img)."""
from __future__ import annotations

from ..godot.tres import TresDocument, TypedArray, Vector2i
from ..wz import NodeKind, WzNode
from .common import ExportContext, animation_resource, numbered_children, properties_of

ANIMATION_SCRIPT = "res://core/sprite_animation_data.gd"

BULLET_SCRIPT = "res://item/data/bullet_data.gd"


def bullet_image_path(item_id: int) -> str:
    """The Item image holding consumable ``item_id`` (e.g. 2060000 -> ``Item/Consume/0206.img``)."""
    return f"Item/Consume/{item_id // 10000:04d}.img"


def export_bullet(context: ExportContext, item_id: int) -> str | None:
    """Converts arrow or throwing star ``item_id`` into ``assets/item/bullet/<id>.tres``: its info and flight
    animation. None when the client has no such item."""
    image_path = bullet_image_path(item_id)
    if not context.wz.has_image(image_path):
        return None
    item = context.wz.image(image_path).child(f"{item_id:08d}")
    if item is None:
        return None
    document = TresDocument(BULLET_SCRIPT, "BulletData")
    bullet = item.child("bullet")
    document.properties.update({
        "id": item_id,
        "info": properties_of(item.child("info") or WzNode("info")),
        "animation": animation_resource(context, document, image_path, bullet, "item/bullet")
        if bullet is not None else None,
    })
    return context.write(document, f"item/bullet/{item_id:08d}.tres")


ITEM_SCRIPT = "res://item/data/item_data.gd"
# Item images by item id / 1,000,000, and the String image (and the folder inside it) that names them.
ITEM_CATEGORIES = {2: ("Consume", "String/Consume.img", ""), 3: ("Install", "String/Ins.img", ""),
                   4: ("Etc", "String/Etc.img", "Etc"), 5: ("Cash", "String/Cash.img", ""),
                   9: ("Special", None, None)}


def item_image_path(item_id: int) -> str | None:
    """The Item image holding ``item_id`` (e.g. 4000002 -> ``Item/Etc/0400.img``), or None for equipment."""
    category = ITEM_CATEGORIES.get(item_id // 1000000)
    return f"Item/{category[0]}/{item_id // 10000:04d}.img" if category else None


def _item_string(context: ExportContext, item_id: int, key: str) -> str:
    """Item ``item_id``'s String text ``key`` ("name", "desc"), "" when missing."""
    _, string_image, folder = ITEM_CATEGORIES[item_id // 1000000]
    if string_image is None or not context.wz.has_image(string_image):
        return ""
    node = context.wz.image(string_image)
    if folder:
        node = node.child(folder)
    entry = node.child(str(item_id)) if node is not None else None
    return entry.get_string(key) if entry is not None else ""


# Equipment by item id / 10000: its Character.wz folder and its String/Eqp.img/Eqp folder.
EQUIP_FOLDERS = {100: ("Cap", "Cap"), 101: ("Accessory", "Accessory"), 102: ("Accessory", "Accessory"),
                 103: ("Accessory", "Accessory"), 104: ("Coat", "Top"), 105: ("Longcoat", "Overall"),
                 106: ("Pants", "Bottom"), 107: ("Shoes", "Shoes"), 108: ("Glove", "Glove"),
                 109: ("Shield", "Shield"), 110: ("Cape", "Cape"), 111: ("Ring", "Ring"),
                 112: ("Accessory", "Accessory"), 180: ("PetEquip", "PetEquip")}
EQUIP_STRING_IMAGE = "String/Eqp.img"


def equip_category(item_id: int) -> tuple[str, str] | None:
    """Equip ``item_id``'s Character.wz folder and String/Eqp.img folder (weapons 130-170 are "Weapon"), or None."""
    family = item_id // 10000
    if 130 <= family <= 170:
        return ("Weapon", "Weapon")
    return EQUIP_FOLDERS.get(family)


def _equip_string(context: ExportContext, item_id: int, key: str) -> str:
    """Equip ``item_id``'s String/Eqp.img text ``key``, "" when missing."""
    category = equip_category(item_id)
    if category is None or not context.wz.has_image(EQUIP_STRING_IMAGE):
        return ""
    image = context.wz.image(EQUIP_STRING_IMAGE)
    # Classic World keeps them under "ClassicWorld/<Character folder>"; v83 under "Eqp/<String folder>".
    if image.child("ClassicWorld") is not None:
        node = image.child("ClassicWorld").child(category[0])
    else:
        node = image.child("Eqp")
        node = node.child(category[1]) if node is not None else None
    entry = node.child(str(item_id)) if node is not None else None
    return entry.get_string(key) if entry is not None else ""


def export_equip_item(context: ExportContext, item_id: int) -> str | None:
    """Converts equip ``item_id``'s inventory side into ``assets/item/<id>.tres``: its name and description
    (String/Eqp.img), its "info" (requirements, stats, upgrade slots) and icons. The worn look is the avatar part
    (export_avatar_part). None when the client has no such equip."""
    category = equip_category(item_id)
    if category is None:
        return None
    image_path = f"Character/{category[0]}/{item_id:08d}.img"
    if not context.wz.has_image(image_path):
        return None
    info = context.wz.image(image_path).child("info")
    document = TresDocument(ITEM_SCRIPT, "ItemData")
    image_dir = f"item/equip/{item_id:08d}"
    icon = info.child("icon") if info is not None else None
    icon_raw = info.child("iconRaw") if info is not None else None
    document.properties.update({
        "id": item_id,
        "item_name": _equip_string(context, item_id, "name"),
        "description": _equip_string(context, item_id, "desc"),
        "info": properties_of(info) if info is not None else {},
        "icon": animation_resource(context, document, image_path, icon, image_dir) if icon is not None else None,
        "icon_raw": animation_resource(context, document, image_path, icon_raw, image_dir)
        if icon_raw is not None else None,
    })
    return context.write(document, f"item/{item_id:08d}.tres")


def export_item(context: ExportContext, item_id: int) -> str | None:
    """Converts item ``item_id`` (Consume, Install, Etc or Special, e.g. the meso icons 9000000-9000007) into
    ``assets/item/<id>.tres``: its name, info, consumable spec and icons. None when the client has no such item."""
    image_path = item_image_path(item_id)
    if image_path is None or not context.wz.has_image(image_path):
        return None
    # Special items (the Cash Shop's packages 910xxxx) are keyed without the leading 0, with their name and icon
    # inline.
    item = context.wz.image(image_path).child(f"{item_id:08d}") or context.wz.image(image_path).child(str(item_id))
    if item is None:
        return None
    info = item.child("info")
    document = TresDocument(ITEM_SCRIPT, "ItemData")
    image_dir = f"item/{item_id // 10000:04d}"
    icon = (info.child("icon") if info is not None else None) or item.child("icon")
    # Meso icons keep their (animated) "iconRaw" at the top of the entry.
    icon_raw = (info.child("iconRaw") if info is not None else None) or item.child("iconRaw")
    document.properties.update({
        "id": item_id,
        "item_name": _item_string(context, item_id, "name") or item.get_string("name"),
        "description": _item_string(context, item_id, "desc"),
        # A weather item's message template ("%s's Snowy Message: %s"; decomp/spec/field.md "Weather" 1).
        "message": _item_string(context, item_id, "msg"),
        "info": properties_of(info) if info is not None else {},
        # Consumable effects ("hp", "mpR", "time", …), applied by the server.
        "spec": properties_of(item.child("spec")) if item.child("spec") is not None else {},
        "icon": animation_resource(context, document, image_path, icon, image_dir) if icon is not None else None,
        "icon_raw": animation_resource(context, document, image_path, icon_raw, image_dir)
        if icon_raw is not None else None,
    })
    # A chair's "effect" / "effect2" layers (decomp/spec/field.md "Seats and chairs" 8) with their z and pos.
    effects = []
    settings = []
    for name in ("effect", "effect2"):
        node = item.child(name)
        if node is None:
            continue
        # An effect item's (Cash/0501) layer sits under "effect/default" (decomp/spec/ui-windows.md item keys).
        if node.child("default") is not None:
            node = node.child("default")
        animation = animation_resource(context, document, image_path, node, image_dir)
        if animation is None:
            continue
        node = node.resolve()
        effects.append(animation)
        settings.append({"z": node.get_int("z"), "pos": node.get_int("pos")})
    # A summoning sack's "mob" list: (id, prob) each.
    mobs = item.child("mob")
    if mobs is not None:
        document.properties["summons"] = TypedArray("Vector2i", [
            Vector2i(entry.get_int("id"), entry.get_int("prob", 100)) for entry in mobs])
    if effects:
        document.properties["effects"] = TypedArray(document.script(ANIMATION_SCRIPT), effects)
        document.properties["effect_settings"] = settings
    furniture = _furniture(context, document, image_path, item, image_dir)
    if furniture:
        document.properties["furniture"] = furniture
    return context.write(document, f"item/{item_id:08d}.tres")


def _furniture(context: ExportContext, document: TresDocument, image_path: str, item: WzNode, image_dir: str) -> dict:
    """A house furniture's pieces (decomp/spec/housing.md 13): its "image" states (state name -> animation; a state
    holds its frames, or one more level "0" with them; "<a>_to_<b>" are transitions), the "imageSelector" toggle (state
    names and their sounds) and the "playerAnim" seats (each seat's properties; "dist" the use range)."""
    image = item.child("image")
    if image is None:
        return {}
    states = {}
    for state in image.resolve():
        node = state.resolve()
        children = numbered_children(node)
        if children and children[0].resolve().kind is not NodeKind.CANVAS:
            node = children[0].resolve()
        animation = animation_resource(context, document, image_path, node, image_dir)
        if animation is not None:
            states[state.name] = animation
    furniture = {"states": states}
    selector = item.child("imageSelector")
    if selector is not None:
        selector = selector.resolve()
        furniture["selector"] = [str(child.resolve().value) for child in numbered_children(selector)]
        sounds = selector.child("sound")
        furniture["sounds"] = [str(child.resolve().value) for child in numbered_children(sounds.resolve())]             if sounds is not None else []
    anim = item.child("playerAnim")
    if anim is not None:
        anim = anim.resolve()
        furniture["seats"] = [properties_of(seat.resolve()) for seat in numbered_children(anim)]
        furniture["dist"] = anim.get_int("dist")
    return furniture
