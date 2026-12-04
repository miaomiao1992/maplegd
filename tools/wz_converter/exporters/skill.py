"""Exports character skills (Skill/<job>.img/skill/<id>): their data per level, names, icons and animations; and
skill books (one per job image: its name, icon and skills)."""
from __future__ import annotations

from ..godot.tres import TresDocument, TypedArray
from ..wz import NodeKind, WzNode
from .common import (ANIMATION_SCRIPT, ExportContext, animation_resource, numbered_children, properties_of,
                     sprite_resource)

SKILL_SCRIPT = "res://skill/data/skill_data.gd"
SKILL_BOOK_SCRIPT = "res://skill/data/skill_book_data.gd"
STRING_IMAGE = "String/Skill.img"
# The three icon looks a skill entry has.
ICON_NODES = {"icon": "icon", "iconMouseOver": "icon_mouse_over", "iconDisabled": "icon_disabled"}
# Animation nodes of a skill (and of its levels), exported as animations rather than as data.
ANIMATION_NODES = frozenset({"effect", "hit", "ball", "icon", "iconMouseOver", "iconDisabled", "affected",
                             "special", "prepare", "keydown", "keydownend", "mob", "effect0", "effect1", "effect2",
                             "screen", "tile", "finish", "repeat", "state", "afterimage", "CharLevel"})
DATA_NODES = frozenset({"level", "common", "info", "action", "req"})


def skill_image_path(skill_id: int) -> str:
    """The Skill image holding ``skill_id`` (e.g. 1001001 -> ``Skill/100.img``, 1000 -> ``Skill/000.img``)."""
    return f"Skill/{skill_id // 10000:03d}.img"


def _animations(context: ExportContext, document: TresDocument, image_path: str, node: WzNode | None,
                image_dir: str) -> list:
    """The animations of ``node``: itself when its children are frames, else each numbered child (a skill's
    "hit" holds layers 0, 1, ...)."""
    if node is None:
        return []
    node = node.resolve()
    children = numbered_children(node)
    if children and all(child.resolve().kind is NodeKind.CANVAS for child in children):
        animation = animation_resource(context, document, image_path, node, image_dir)
        return [animation] if animation is not None else []
    result = []
    for child in children:
        animation = animation_resource(context, document, image_path, child, image_dir)
        if animation is not None:
            result.append(animation)
    return result


def _mob_loop(entry: WzNode) -> WzNode | None:
    """A skill's looping mob art: "mob" itself, or its "loop" when it has a "pre" / "loop" pair."""
    mob = entry.child("mob")
    if mob is None:
        return None
    loop = mob.resolve().child("loop")
    return loop if loop is not None else mob


def _mob_pre(entry: WzNode) -> WzNode | None:
    """A skill's mob art played once before the loop ("mob/pre"), or None."""
    mob = entry.child("mob")
    return mob.resolve().child("pre") if mob is not None else None


def _mob_pos(entry: WzNode) -> int:
    """Where a skill's mob art sits ("pos": 1 position, 2 head, 3 body center) on "mob", else its loop."""
    mob = entry.child("mob")
    if mob is None:
        return 0
    for node in (mob, mob.resolve().child("loop")):
        if node is not None and "pos" in properties_of(node.resolve()):
            return int(properties_of(node.resolve())["pos"])
    return 0


def _first(animations: list):
    return animations[0] if animations else None


def _string(context: ExportContext, path: str) -> str:
    """A String/Skill.img value ("" when missing)."""
    if not context.wz.has_image(STRING_IMAGE):
        return ""
    value = context.wz.image(STRING_IMAGE).get(path, "")
    return str(value) if value is not None else ""


def _texts(context: ExportContext, skill_id: int) -> dict:
    """Skill ``skill_id``'s String/Skill.img texts besides its name and description (the per-level "h1".."hN"
    lines a level's "hs" names, …)."""
    if not context.wz.has_image(STRING_IMAGE):
        return {}
    node = context.wz.image(STRING_IMAGE).child(f"{skill_id:07d}")
    if node is None:
        return {}
    return {name: str(child.resolve().value) for name, child in node.resolve().children.items()
            if name not in ("name", "desc") and child.resolve().kind is NodeKind.STRING}


def _sprite(context: ExportContext, document: TresDocument, image_path: str, node: WzNode | None, image_dir: str):
    """A SpriteData for canvas ``node``, or None."""
    if node is None or node.resolve().kind is not NodeKind.CANVAS:
        return None
    return sprite_resource(context, document, image_path, node, image_dir)


def book_skill_ids(context: ExportContext, job: int) -> list[int]:
    """The skill ids job ``job``'s book (Skill/<job>.img) lists, in the image's order; empty when there is none."""
    image_path = f"Skill/{job:03d}.img"
    if not context.wz.has_image(image_path):
        return []
    skills = context.wz.image(image_path).child("skill")
    return [int(name) for name in skills.children] if skills is not None else []


def export_skill_book(context: ExportContext, job: int) -> str | None:
    """Converts job ``job``'s skill book into ``assets/skill/book_<job>.tres``: its name (String/Skill.img/<job>/
    bookName), its icon ("info/icon") and its skill ids. None when the client has no such book."""
    image_path = f"Skill/{job:03d}.img"
    if not context.wz.has_image(image_path):
        return None
    image = context.wz.image(image_path)
    document = TresDocument(SKILL_BOOK_SCRIPT, "SkillBookData")
    document.properties.update({
        "job": job,
        "book_name": _string(context, f"{job:03d}/bookName"),
        "icon": _sprite(context, document, image_path, image.child("info/icon"), f"skill/{job:03d}"),
        "skill_ids": TypedArray("int", book_skill_ids(context, job)),
    })
    return context.write(document, f"skill/book_{job:03d}.tres")


def export_skill(context: ExportContext, skill_id: int) -> str | None:
    """Converts skill ``skill_id`` into ``assets/skill/<id>.tres``. None when the client has no such skill."""
    image_path = skill_image_path(skill_id)
    if not context.wz.has_image(image_path):
        return None
    skills = context.wz.image(image_path).child("skill")
    entry = skills.child(f"{skill_id:07d}") if skills is not None else None
    if entry is None:
        return None
    image_dir = f"skill/{skill_id // 10000:03d}"
    document = TresDocument(SKILL_SCRIPT, "SkillData")
    levels = []
    level_balls = {}
    level_hits = {}
    level_node = entry.child("level")
    index = 1
    # Levels are numbered from 1.
    while level_node is not None and (level := level_node.resolve().child(str(index))) is not None:
        level = level.resolve()
        levels.append(properties_of(level, ANIMATION_NODES))
        ball = _first(_animations(context, document, image_path, level.child("ball"), image_dir))
        if ball is not None:
            level_balls[index] = ball
        hits = _animations(context, document, image_path, level.child("hit"), image_dir)
        if hits:
            level_hits[index] = TypedArray(document.script(ANIMATION_SCRIPT), hits)
        index += 1
    actions = []
    action_node = entry.child("action")
    if action_node is not None:
        resolved_action = action_node.resolve()
        if resolved_action.kind is NodeKind.STRING:
            # A scalar action is the one action the skill always uses (Steal's "swingO2"), not a list to pick from.
            actions = [str(resolved_action.value)]
        else:
            actions = [str(child.resolve().value) for child in numbered_children(resolved_action)
                       if child.resolve().kind is NodeKind.STRING]
    common = entry.child("common")
    info = entry.child("info")
    req = entry.child("req")
    requirements = {int(name): int(child.resolve().value) for name, child in req.resolve().children.items()} \
        if req is not None else {}
    for node_name, field in ICON_NODES.items():
        document.properties[field] = _sprite(context, document, image_path, entry.child(node_name), image_dir)
    document.properties.update({
        "id": skill_id,
        "skill_name": _string(context, f"{skill_id:07d}/name"),
        "description": _string(context, f"{skill_id:07d}/desc"),
        "texts": _texts(context, skill_id),
        "requirements": requirements,
        "properties": properties_of(entry, ANIMATION_NODES | DATA_NODES),
        "info": properties_of(info) if info is not None else {},
        "common": properties_of(common) if common is not None else {},
        "actions": TypedArray("String", actions),
        "levels": TypedArray("Dictionary", levels),
        "effect": _first(_animations(context, document, image_path, entry.child("effect"), image_dir)),
        # The skill's second effect, drawn at its own z (map-rendering.md 192: 4201002's is z -1, behind the body).
        "effect0": _first(_animations(context, document, image_path, entry.child("effect0"), image_dir)),
        # Played when the skill's stat is set again (Final Attack's CTS 101 proc: skills.md 41).
        "effect1": _first(_animations(context, document, image_path, entry.child("effect1"), image_dir)),
        # Played once on each party member a party buff or Heal reached (buffs.md: user effect type 4).
        "affected": _first(_animations(context, document, image_path, entry.child("affected"), image_dir)),
        "hits": TypedArray(document.script(ANIMATION_SCRIPT),
                           _animations(context, document, image_path, entry.child("hit"), image_dir)),
        "ball": _first(_animations(context, document, image_path, entry.child("ball"), image_dir)),
        # Drawn on a mob while the skill's stat lasts on it, placed by its "pos" (buffs.md "Mob stat effects"); a
        # "pre" / "loop" pair (Amazon's Judgement) plays "pre" once, then loops "loop".
        "mob_effect": _first(_animations(context, document, image_path, _mob_loop(entry), image_dir)),
        "mob_effect_pre": _first(_animations(context, document, image_path, _mob_pre(entry), image_dir)),
        "mob_effect_pos": _mob_pos(entry),
        "level_balls": level_balls,
        "level_hits": level_hits,
    })
    return context.write(document, f"skill/{skill_id:07d}.tres")
