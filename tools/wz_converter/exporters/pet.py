"""Exports pets (Item/Pet/<id>.img; decomp/spec/pets.md) and pet equipment (Character/PetEquip/<id>.img)."""
from __future__ import annotations

from ..godot.tres import PackedStringArray, TresDocument
from ..wz import NodeKind, WzNode
from .common import NPC_DELAY_MS, ExportContext, animation_resource, numbered_children, properties_of
from .item import ITEM_SCRIPT, _equip_string

PET_SCRIPT = "res://item/data/pet_data.gd"
PET_EQUIP_SCRIPT = "res://item/data/pet_equip_data.gd"
PET_BEHAVIOR_SCRIPT = "res://item/data/pet_behavior_data.gd"
PET_BEHAVIOR_IMAGE = "Etc/HousingPetBehavior.img"
# A behavior node's positional int arguments (decomp/spec/pets.md "House roaming" 10).
PET_BEHAVIOR_ARGUMENTS = ("0", "1", "2", "3")
PET_STRINGS_IMAGE = "String/Pet.img"
PET_DIALOG_IMAGE = "String/PetDialog.img"
PET_COMMAND_IMAGE = "String/PetCommand.img"
# Children of a pet image that aren't actions.
PET_NON_ACTIONS = frozenset({"info", "interact", "food", "slang"})


def pet_ids(context: ExportContext) -> list[int]:
    """Every pet the client has (Item/Pet/<id>.img, the _Canvas copies skipped)."""
    ids = set()
    for path in context.wz.image_paths("Item/Pet/"):
        name = path.removeprefix("Item/Pet/")
        if "/" not in name and name.removesuffix(".img").isdigit():
            ids.add(int(name.removesuffix(".img")))
    return sorted(ids)


def _behavior_node(node: WzNode) -> dict:
    """One behavior-tree node as the image has it: its type, the arguments present (index -> value), its weight
    when it has one and its children in order (read up to the first missing index, like the client)."""
    node = node.resolve()
    entry: dict = {"type": node.get_int("type", -1)}
    arguments = {int(name): node.get_int(name) for name in PET_BEHAVIOR_ARGUMENTS if node.child(name) is not None}
    if arguments:
        entry["args"] = arguments
    if node.child("weight") is not None:
        entry["weight"] = node.get_int("weight")
    children = node.child("children")
    if children is not None:
        entry["children"] = [_behavior_node(child) for child in numbered_children(children.resolve())]
    return entry


def export_pet_behavior(context: ExportContext) -> str | None:
    """Converts Etc/HousingPetBehavior.img's ``root`` (the house pets' Roam Freely behavior tree; decomp/spec/pets.md
    "House roaming" 10-14) into ``pet/housing_behavior.tres`` (PetBehaviorData), values unclamped. None when the
    client has no tree (before v2.0.0 the image held a tuning table)."""
    if not context.wz.has_image(PET_BEHAVIOR_IMAGE):
        return None
    root = context.wz.image(PET_BEHAVIOR_IMAGE).child("root")
    if root is None:
        return None
    document = TresDocument(PET_BEHAVIOR_SCRIPT, "PetBehaviorData")
    document.properties["root"] = _behavior_node(root)
    return context.write(document, "pet/housing_behavior.tres")


def pet_equip_ids(context: ExportContext) -> list[int]:
    """Every pet equip the client has (Character/PetEquip/<id>.img)."""
    ids = set()
    for path in context.wz.image_paths("Character/PetEquip/"):
        name = path.removeprefix("Character/PetEquip/")
        if "/" not in name and name.removesuffix(".img").isdigit():
            ids.add(int(name.removesuffix(".img")))
    return sorted(ids)


def _strings(context: ExportContext, image: str, pet_id: int) -> WzNode | None:
    if not context.wz.has_image(image):
        return None
    entry = context.wz.image(image).child(str(pet_id))
    return entry.resolve() if entry is not None else None


def _text(node: WzNode | None, key: str) -> str:
    found = node.child(key) if node is not None else None
    return str(found.resolve().value) if found is not None and found.resolve().value is not None else ""


def _reactions(node: WzNode | None, dialog: WzNode | None) -> list[dict]:
    """A "success" / "fail" list: each entry's action ("act") and its lines (PetDialog keys resolved)."""
    if node is None:
        return []
    reactions = []
    for entry in numbered_children(node.resolve()):
        entry = entry.resolve()
        keys = [str(child.resolve().value) for child in numbered_children(entry)
                if child.resolve().kind is NodeKind.STRING]
        reactions.append({"action": entry.get_string("act"),
                          "lines": PackedStringArray([_text(dialog, key) for key in keys])})
    return reactions


def export_pet(context: ExportContext, pet_id: int) -> str | None:
    """Converts pet ``pet_id`` into ``assets/pet/<id>.tres`` (PetData: actions, commands, food and slang reactions
    with their lines, dead icons) and its inventory side into ``assets/item/<id>.tres`` (ItemData). None when the
    client has no such pet."""
    image_path = f"Item/Pet/{pet_id:07d}.img"
    if not context.wz.has_image(image_path):
        return None
    root = context.wz.image(image_path)
    info = (root.child("info") or WzNode("info")).resolve()
    names = _strings(context, PET_STRINGS_IMAGE, pet_id)
    dialog = _strings(context, PET_DIALOG_IMAGE, pet_id)
    commands = _strings(context, PET_COMMAND_IMAGE, pet_id)
    image_dir = f"pet/{pet_id:07d}"

    item = TresDocument(ITEM_SCRIPT, "ItemData")
    icons = {key: info.child(name) for key, name in
             (("icon", "icon"), ("icon_raw", "iconRaw"), ("icon_dead", "iconD"), ("icon_raw_dead", "iconRawD"))}
    item.properties.update({
        "id": pet_id,
        "item_name": _text(names, "name"),
        "description": _text(names, "desc"),
        "info": properties_of(info),
        "icon": animation_resource(context, item, image_path, icons["icon"], image_dir)
        if icons["icon"] is not None else None,
        "icon_raw": animation_resource(context, item, image_path, icons["icon_raw"], image_dir)
        if icons["icon_raw"] is not None else None,
    })
    context.write(item, f"item/{pet_id:08d}.tres")

    document = TresDocument(PET_SCRIPT, "PetData")
    animations = {}
    for action in root:
        if action.name in PET_NON_ACTIONS or action.resolve().kind is not NodeKind.PROPERTY:
            continue
        # Pet frames without a delay last 180 ms (pets.md "Speech and actions" 0).
        animation = animation_resource(context, document, image_path, action, image_dir, NPC_DELAY_MS)
        if animation is not None:
            animations[action.name] = animation
    interactions = []
    for entry in numbered_children((root.child("interact") or WzNode("interact")).resolve()):
        entry = entry.resolve()
        words = _text(commands, entry.get_string("command"))
        interactions.append({
            "words": PackedStringArray([word for word in words.split("|") if word]),
            "inc": entry.get_int("inc"), "prob": entry.get_int("prob"),
            "l0": entry.get_int("l0"), "l1": entry.get_int("l1"),
            "success": _reactions(entry.child("success"), dialog),
            "fail": _reactions(entry.child("fail"), dialog),
        })
    foods = []
    for entry in numbered_children((root.child("food") or WzNode("food")).resolve()):
        entry = entry.resolve()
        foods.append({"l0": entry.get_int("l0"), "l1": entry.get_int("l1"),
                      "success": _reactions(entry.child("success"), dialog),
                      "fail": _reactions(entry.child("fail"), dialog)})
    slangs = []
    for entry in numbered_children((root.child("slang") or WzNode("slang")).resolve()):
        entry = entry.resolve()
        keys = [str(child.resolve().value) for child in numbered_children(entry)
                if child.resolve().kind is NodeKind.STRING]
        slangs.append({"l0": entry.get_int("l0"), "l1": entry.get_int("l1"), "action": entry.get_string("act"),
                       "lines": PackedStringArray([_text(dialog, key) for key in keys])})
    document.properties.update({
        "id": pet_id,
        "pet_name": _text(names, "name"),
        "description_dead": _text(names, "descD"),
        "info": properties_of(info),
        "icon_dead": animation_resource(context, document, image_path, icons["icon_dead"], image_dir)
        if icons["icon_dead"] is not None else None,
        "icon_raw_dead": animation_resource(context, document, image_path, icons["icon_raw_dead"], image_dir)
        if icons["icon_raw_dead"] is not None else None,
        "animations": animations,
        "interactions": interactions,
        "foods": foods,
        "slangs": slangs,
    })
    return context.write(document, f"pet/{pet_id:07d}.tres")


def export_pet_equip(context: ExportContext, item_id: int) -> str | None:
    """Converts pet equip ``item_id`` into ``assets/pet_equip/<id>.tres`` (PetEquipData: each pet it fits and that
    pet's actions) and its inventory side into ``assets/item/<id>.tres``. None when the client has no such equip."""
    image_path = f"Character/PetEquip/{item_id:08d}.img"
    if not context.wz.has_image(image_path):
        return None
    root = context.wz.image(image_path)
    info = (root.child("info") or WzNode("info")).resolve()
    image_dir = f"pet_equip/{item_id:08d}"
    item = TresDocument(ITEM_SCRIPT, "ItemData")
    icon, icon_raw = info.child("icon"), info.child("iconRaw")
    item.properties.update({
        "id": item_id,
        "item_name": _equip_string(context, item_id, "name"),
        "description": _equip_string(context, item_id, "desc"),
        "info": properties_of(info),
        "icon": animation_resource(context, item, image_path, icon, image_dir) if icon is not None else None,
        "icon_raw": animation_resource(context, item, image_path, icon_raw, image_dir)
        if icon_raw is not None else None,
    })
    context.write(item, f"item/{item_id:08d}.tres")
    document = TresDocument(PET_EQUIP_SCRIPT, "PetEquipData")
    pets = {}
    for pet in root:
        if not pet.name.isdigit() or pet.resolve().kind is not NodeKind.PROPERTY:
            continue
        actions = {}
        for action in pet.resolve():
            animation = animation_resource(context, document, image_path, action, image_dir, NPC_DELAY_MS)
            if animation is not None:
                actions[action.name] = animation
        pets[int(pet.name)] = actions
    document.properties.update({"id": item_id, "pets": pets})
    return context.write(document, f"pet_equip/{item_id:08d}.tres")
