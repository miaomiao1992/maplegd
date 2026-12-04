"""Exports field effects shared by every map (Effect/*.img): the damage numbers and basic effects."""
from __future__ import annotations

from ..godot.tres import TresDocument, TypedArray
from ..wz import NodeKind, WzNode
from .common import (SPRITE_SCRIPT, ExportContext, animation_resource, numbered_children, properties_of,
                     sprite_resource)

DAMAGE_NUMBER_SCRIPT = "res://core/damage_number_data.gd"
ANIMATION_SET_SCRIPT = "res://core/sprite_animation_set_data.gd"
BASIC_EFFECTS_IMAGE = "Effect/BasicEff.img"
ITEM_EFFECTS_IMAGE = "Effect/ItemEff.img"
# Effect frames without a "delay" last 120 ms, as map objects (CW's effect loader, animation-and-effects.md 18z).
EFFECT_DELAY_MS = 120
# Digit sets the client loads for damage numbers (StringPool 969-976): "0" sets draw the digits after the first,
# "1" sets the larger first digit.
DAMAGE_DIGIT_SETS = ("NoRed0", "NoRed1", "NoBlue0", "NoBlue1", "NoViolet0", "NoViolet1", "NoCri0", "NoCri1")
DIGIT_COUNT = 10
# Effects of BasicEff.img the field plays: the flash of a portal teleport, level up, job change and the
# transformation puff (items.md "Special consumables" 1).
BASIC_EFFECTS = ("Teleport", "LevelUp", "JobChanged", "QuestClear", "Transform", "TransformOnLadder",  # QuestClear: none live
                 "Enchant/Success", "Enchant/Failure",  # the scroll results (items.md "Scrolling" 4)
                 "CitizenshipGet", "CitizenshipGradeUp",  # citizenship user effects 83 / 84 (characters.md)
                 "CraftingLevelUp", "CraftingUnlock")  # a profession learned or leveled up (ui-windows.md 84)


def export_damage_numbers(context: ExportContext) -> str | None:
    """Converts the damage number digits, their "Miss" and "guard" images and the critical hit backdrop of
    ``Effect/BasicEff.img`` into ``assets/effect/damage_numbers.tres``; None when the client has none."""
    if not context.wz.has_image(BASIC_EFFECTS_IMAGE):
        return None
    image = context.wz.image(BASIC_EFFECTS_IMAGE)
    document = TresDocument(DAMAGE_NUMBER_SCRIPT, "DamageNumberData")
    digits = {}
    misses = {}
    guards = {}
    critical_effect = None
    for set_name in DAMAGE_DIGIT_SETS:
        node = image.child(set_name)
        if node is None:
            continue
        canvases = [node.child(str(digit)) for digit in range(DIGIT_COUNT)]
        if any(canvas is None or canvas.resolve().kind is not NodeKind.CANVAS for canvas in canvases):
            continue
        digits[set_name] = TypedArray(document.script(SPRITE_SCRIPT), [
            sprite_resource(context, document, BASIC_EFFECTS_IMAGE, canvas, "effect/basic") for canvas in canvases])
        miss = node.child("Miss")
        if miss is not None and miss.resolve().kind is NodeKind.CANVAS:
            misses[set_name] = sprite_resource(context, document, BASIC_EFFECTS_IMAGE, miss, "effect/basic")
        guard = node.child("guard")
        if guard is not None and guard.resolve().kind is NodeKind.CANVAS:
            guards[set_name] = sprite_resource(context, document, BASIC_EFFECTS_IMAGE, guard, "effect/basic")
        effect = node.child("effect")
        if effect is not None and effect.resolve().kind is NodeKind.CANVAS:
            critical_effect = sprite_resource(context, document, BASIC_EFFECTS_IMAGE, effect, "effect/basic")
    if not digits:
        return None
    document.properties.update({"digits": digits, "misses": misses, "guards": guards})
    if critical_effect is not None:
        document.properties["critical_effect"] = critical_effect
    return context.write(document, "effect/damage_numbers.tres")


def export_effect_image(context: ExportContext, name: str) -> str | None:
    """Converts every animation of ``Effect/<name>.img`` (e.g. "Tomb": ``fall``, ``land``) into
    ``assets/effect/<name lower-cased>.tres``; None when the client has no such image."""
    image_path = f"Effect/{name}.img"
    if not context.wz.has_image(image_path):
        return None
    image = context.wz.image(image_path)
    document = TresDocument(ANIMATION_SET_SCRIPT, "SpriteAnimationSetData")
    animations = {}
    for child_name in image.children:
        node = image.child(child_name)
        animation = animation_resource(context, document, image_path, node, f"effect/{name.lower()}",
                                       EFFECT_DELAY_MS)
        if animation is not None:
            animations[child_name] = animation
    if not animations:
        return None
    document.properties["animations"] = animations
    return context.write(document, f"effect/{name.lower()}.tres")


def export_item_effects(context: ExportContext) -> str | None:
    """Converts ``Effect/ItemEff.img/<id>/effect`` (avatar.md 33a: the effect a worn item draws on the character,
    picked by the character's state) into ``assets/effect/item_effect.tres``, keyed ``"<item id>/<state>"``
    ("default", "prone", "ladder", "rope", "backDefault", ...). The effect node's own values (``z``, ``fixed``,
    ``action``, ``actionExceptRotation``) ride on each of its state animations, since each is drawn on its own;
    None when the client has no such image."""
    if not context.wz.has_image(ITEM_EFFECTS_IMAGE):
        return None
    document = TresDocument(ANIMATION_SET_SCRIPT, "SpriteAnimationSetData")
    animations = {}
    for entry in context.wz.image(ITEM_EFFECTS_IMAGE):
        effect = entry.resolve().child("effect")
        if effect is None:
            continue
        effect = effect.resolve()
        states = [child for child in effect if numbered_children(child.resolve())]
        shared = properties_of(effect, frozenset(child.name for child in states))
        for state in states:
            animation = animation_resource(context, document, ITEM_EFFECTS_IMAGE, state.resolve(),
                                           "effect/item_effect", EFFECT_DELAY_MS, shared)
            if animation is not None:
                animations[f"{entry.name}/{state.name}"] = animation
    if not animations:
        return None
    document.properties["animations"] = animations
    return context.write(document, "effect/item_effect.tres")


def export_map_effects(context: ExportContext) -> str | None:
    """Converts every animation of ``Map/Effect.img`` (the field effect screens, e.g. ``quest/party/clear``; field.md
    "Field effects and KPQ" 1) into ``assets/effect/map_effect.tres``, keyed by their path."""
    return _export_effect_tree(context, "Map/Effect.img", "map_effect")


def export_pet_effects(context: ExportContext) -> str | None:
    """Converts ``Effect/PetEff.img`` (pets.md: ``Basic/LevelUp``, ``Basic/Teleport``, each pet's ``<id>/warp``) into
    ``assets/effect/pet_effect.tres``, keyed by their path."""
    return _export_effect_tree(context, "Effect/PetEff.img", "pet_effect")


def _export_effect_tree(context: ExportContext, image_path: str, out_name: str) -> str | None:
    """Every animation (a node of numbered frames) anywhere in ``image_path``, keyed by its path, into
    ``assets/effect/<out_name>.tres``."""
    if not context.wz.has_image(image_path):
        return None
    document = TresDocument(ANIMATION_SET_SCRIPT, "SpriteAnimationSetData")
    animations = {}

    def walk(node: WzNode, path: str) -> None:
        children = list(node)
        if children and all(child.name.isdigit() for child in children):
            animation = animation_resource(context, document, image_path, node, f"effect/{out_name}", EFFECT_DELAY_MS)
            if animation is not None:
                animations[path] = animation
            return
        for child in children:
            resolved = child.resolve()
            if resolved.kind is NodeKind.PROPERTY:
                walk(resolved, f"{path}/{child.name}" if path else child.name)

    walk(context.wz.image(image_path), "")
    if not animations:
        return None
    document.properties["animations"] = animations
    return context.write(document, f"effect/{out_name}.tres")


def export_basic_effects(context: ExportContext) -> str | None:
    """Converts the ``Effect/BasicEff.img`` animations in ``BASIC_EFFECTS`` into
    ``assets/effect/basic_effects.tres``; None when the client has none of them."""
    if not context.wz.has_image(BASIC_EFFECTS_IMAGE):
        return None
    image = context.wz.image(BASIC_EFFECTS_IMAGE)
    document = TresDocument(ANIMATION_SET_SCRIPT, "SpriteAnimationSetData")
    animations = {}
    for name in BASIC_EFFECTS:
        node = image
        for part in name.split("/"):
            node = node.resolve().child(part) if node is not None else None
        animation = animation_resource(context, document, BASIC_EFFECTS_IMAGE, node, "effect/basic",
                                       EFFECT_DELAY_MS) if node else None
        if animation is not None:
            animations[name] = animation
    if not animations:
        return None
    document.properties["animations"] = animations
    return context.write(document, "effect/basic_effects.tres")
