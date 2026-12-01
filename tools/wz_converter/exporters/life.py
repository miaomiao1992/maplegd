"""Exports mob (Mob/*.img) and NPC (Npc/*.img) templates with their animations."""
from __future__ import annotations

from ..godot.tres import PackedStringArray, Rect2i, StringName, TresDocument, TypedArray, Vector2i
from ..wz import NodeKind, WzNode
from .common import ANIMATION_SCRIPT, DEFAULT_DELAY_MS, NPC_DELAY_MS, ExportContext, animation_resource, numbered_children, properties_of

MOB_SCRIPT = "res://life/data/mob_data.gd"
MORPH_SCRIPT = "res://life/data/morph_data.gd"
NPC_SCRIPT = "res://life/data/npc_data.gd"
ATTACK_SCRIPT = "res://life/data/mob_attack_data.gd"
MOB_SKILL_SCRIPT = "res://life/data/mob_skill_data.gd"
MOB_SKILL_IMAGE = "Skill/MobSkill.img"
## Newer data (Classic World) splits it into one image per skill.
MOB_SKILL_SPLIT_IMAGE = "Skill/MobSkill/%d.img"
SKILL_ENTRY_SCRIPT = "res://life/data/mob_skill_entry.gd"

# Attack types that read their range as a start point and a reach, or as area columns (CMobTemplate 0x67FD81).
## Attack types aimed along "range/sp" + "range/r" (targeted, projectile).
AIMED_TYPES = (1, 2)
## The client keeps at most this many areas per area attack.
MAX_AREA_COUNT = 32
AREA_TYPES = (3, 4)


def _animations(context: ExportContext, document: TresDocument, image_path: str, root: WzNode,
                image_dir: str, default_delay: int = DEFAULT_DELAY_MS) -> dict:
    animations = {}
    for action in root:
        if action.name == "info" or action.resolve().kind not in (NodeKind.PROPERTY, NodeKind.CANVAS):
            continue
        animation = animation_resource(context, document, image_path, action, image_dir, default_delay)
        if animation is not None:
            animations[action.name] = animation
    return animations


def _rect(range_node: WzNode) -> Rect2i:
    left, top = range_node.get_vector("lt")
    right, bottom = range_node.get_vector("rb")
    return Rect2i(left, top, right - left, bottom - top)


def _attack_records(info: WzNode) -> dict[int, WzNode]:
    """Maps attack numbers (1 for "attack1") to their "info/attack/<n>" records, which newer data (Classic
    World) has: a record names its attack with "action", else it is attack n + 1."""
    records = {}
    record_root = info.child("attack")
    for child in record_root.resolve() if record_root is not None else []:
        record = child.resolve()
        number = record.get_int("action", int(child.name) + 1 if child.name.isdigit() else 0)
        if number > 0:
            records.setdefault(number, record)
    return records


def _attacks(context: ExportContext, document: TresDocument, image_path: str, root: WzNode, info: WzNode,
             image_dir: str) -> list:
    """Reads "attack1/info", "attack2/info", ... in order, with the defaults of the v83 client. Where the attack
    has an "info/attack/<n>" record (Classic World's data), its type, MP cost, damage and other behavior come
    from the record instead, as Classic World loads them (CMobTemplate 0x1404D67A0 / 0x1404D9E70): range and
    timing stay with "attack<n>/info", and that node's copies of the record's keys (and its PADamage) are
    ignored. The attack's physical attack is then its attackRatio percent of the mob's PAD."""
    attacks = []
    records = _attack_records(info)
    index = 0
    while (action := root.child(f"attack{index + 1}")) is not None:
        attack_info = action.resolve().child("info")
        if attack_info is None:
            break
        attack_info = attack_info.resolve()
        record = records.get(index + 1)
        # The keys a record takes over (Classic World), else read from attack<n>/info (v83).
        source = record if record is not None else attack_info
        attack_type = source.get_int("type")
        range_node = attack_info.child("range")
        range_node = range_node.resolve() if range_node is not None else WzNode("range")
        values = {
            "index": index,
            "type": attack_type,
            "inactive": attack_info.get_int("inactive") != 0,
            "mp_cost": source.get_int("conMP", source.get_int("mpCon")),
            "physical_damage": (info.get_int("PADamage") * record.get_int("attackRatio", 100) // 100
                                if record is not None else attack_info.get_int("PADamage", info.get_int("PADamage"))),
            "magic_damage": (info.get_int("MADamage") * record.get_int("attackRatio", 100) // 100
                             if record is not None else attack_info.get_int("MADamage", info.get_int("MADamage"))),
            "attack_count": max(source.get_int("attackCount", 1), 1),
            "after_delay": record.get_int("afterDelay") if record is not None else 0,
            "cooltime": record.get_int("cooltime") if record is not None else 0,
            "magic": source.get_int("magic") != 0,
            "jump_attack": source.get_int("jumpAttack") != 0,
            "bullet_speed": source.get_int("bulletSpeed", 100),
            "deadly": source.get_int("deadlyAttack") != 0,
            "tremble": source.get_int("tremble") != 0,
            "do_first": source.get_int("doFirst") != 0,
            "mp_burn": source.get_int("mpBurn"),
            "knockback": source.get_int("knockback") != 0,
            "special_attack": attack_info.get_int("specialAttack") != 0,
            "effect_after": attack_info.get_int("effectAfter"),
            "attack_after": attack_info.get_int("attackAfter"),
            "element": source.get_string("elemAttr"),
        }
        if attack_type in AIMED_TYPES:
            values["start_point"] = Vector2i(*range_node.get_vector("sp"))
            values["reach"] = range_node.get_int("r")
        elif attack_type in AREA_TYPES:
            values["area_start"] = range_node.get_int("start")
            values["area_count"] = min(range_node.get_int("areaCount"), MAX_AREA_COUNT)
            values["area_attack_count"] = range_node.get_int("attackCount")
            values["area"] = _rect(range_node)
        else:
            values["area"] = _rect(range_node)
        for key, name in (("effect", "effect"), ("ball", "ball"), ("hit", "hit"), ("area_warning", "areaWarning")):
            node = attack_info.child(name)
            if node is not None:
                animation = animation_resource(context, document, image_path, node, image_dir)
                if animation is not None:
                    values[key] = animation
        attacks.append(document.sub(ATTACK_SCRIPT, values))
        index += 1
    return attacks


def _skills(document: TresDocument, info: WzNode) -> list:
    """Reads "info/skill/0", "info/skill/1", ..."""
    skills = []
    skill_root = info.child("skill")
    if skill_root is None:
        return skills
    index = 0
    while (entry := skill_root.child(str(index))) is not None:
        entry = entry.resolve()
        skills.append(document.sub(SKILL_ENTRY_SCRIPT, {
            "skill_id": entry.get_int("skill"),
            "level": entry.get_int("level"),
            "action": entry.get_int("action", 1),
            "effect_after": entry.get_int("effectAfter"),
            "after_delay": entry.get_int("afterDelay"),
        }))
        index += 1
    return skills


def _export_template(context: ExportContext, category: str, template_id: int, script: str, script_class: str) -> str:
    image_path = f"{category}/{template_id:07d}.img"
    root = context.wz.image(image_path)
    info = root.child("info") or WzNode("info")
    linked_id = info.get_int("link")
    animation_root, animation_image = root, image_path
    if linked_id and context.wz.has_image(f"{category}/{linked_id:07d}.img"):
        animation_image = f"{category}/{linked_id:07d}.img"
        animation_root = context.wz.image(animation_image)
    folder = category.lower()
    image_dir = f"{folder}/{animation_root.name.split('/')[-1].removesuffix('.img')}"
    document = TresDocument(script, script_class)
    document.properties.update({
        "id": template_id,
        "info": properties_of(info),
        "animations": _animations(context, document, animation_image, animation_root, image_dir,
                                  NPC_DELAY_MS if category == "Npc" else DEFAULT_DELAY_MS),
    })
    if category == "Npc":
        document.properties.update(_npc_behavior(context, template_id, animation_root, info))
    if category == "Mob":
        document.properties["mob_name"] = _string(context, MOB_STRINGS_IMAGE, template_id, "name")
        document.properties["attacks"] = TypedArray(document.script(ATTACK_SCRIPT),
                                                     _attacks(context, document, animation_image, animation_root,
                                                              info, image_dir))
        document.properties["skills"] = TypedArray(document.script(SKILL_ENTRY_SCRIPT), _skills(document, info))
    return context.write(document, f"{folder}/{template_id:07d}.tres")


def export_mob(context: ExportContext, mob_id: int) -> str:
    return _export_template(context, "Mob", mob_id, MOB_SCRIPT, "MobData")


def export_npc(context: ExportContext, npc_id: int) -> str:
    return _export_template(context, "Npc", npc_id, NPC_SCRIPT, "NpcData")


def export_morph(context: ExportContext, morph_id: int) -> str | None:
    """Converts ``Morph/<id:04d>.img`` (a morph item's transformation) into ``assets/morph/<id>.tres``."""
    image_path = f"Morph/{morph_id:04d}.img"
    if not context.wz.has_image(image_path):
        return None
    root = context.wz.image(image_path)
    document = TresDocument(MORPH_SCRIPT, "MorphData")
    document.properties.update({
        "id": morph_id,
        "info": properties_of(root.child("info") or WzNode("info")),
        # A frame without a delay advances every 30 ms tick (avatar.md "Transformed characters").
        "animations": _animations(context, document, image_path, root, f"morph/{morph_id:04d}", 0),
    })
    return context.write(document, f"morph/{morph_id:04d}.tres")


# Children of an NPC image that aren't gestures (v83 CNpcTemplate loader 0x6DCE02); names starting with
# "condition" are skipped too.
NPC_NON_ACTIONS = frozenset({"info", "stand", "move"})
NPC_STRINGS_IMAGE = "String/Npc.img"
MOB_STRINGS_IMAGE = "String/Mob.img"


def _string(context: ExportContext, image: str, template_id: int, key: str) -> str:
    """Text ``key`` of ``template_id`` in a String image (ids plain or 7 digits), "" when missing."""
    if not context.wz.has_image(image):
        return ""
    table = context.wz.image(image)
    entry = table.child(str(template_id)) or table.child(f"{template_id:07d}")
    found = entry.resolve().child(key) if entry is not None else None
    return str(found.resolve().value) if found is not None and found.resolve().value is not None else ""


def _numbered_strings(node: WzNode | None) -> list[str]:
    """The string children "0", "1", ... of ``node`` (a "speak" list)."""
    if node is None:
        return []
    return [str(child.resolve().value) for child in numbered_children(node)
            if child.resolve().kind is NodeKind.STRING]


def _npc_behavior(context: ExportContext, npc_id: int, root: WzNode, info: WzNode) -> dict:
    """The NPC's gestures as the client's template keeps them: action names in image order with their speech
    lines, how many are "special", which is the shop action, the lines it says without a gesture, and its name and
    role ("func"). Speech
    keys (e.g. "n0") are resolved to their text in String/Npc.img."""
    strings = None
    if context.wz.has_image(NPC_STRINGS_IMAGE):
        table = context.wz.image(NPC_STRINGS_IMAGE)
        strings = table.child(str(npc_id)) or table.child(f"{npc_id:07d}")

    def text(key: str) -> str:
        found = strings.child(key) if strings is not None else None
        return str(found.resolve().value) if found is not None and found.resolve().value is not None else ""

    actions, speeches, special, shop = [], [], 0, -1
    for child in root:
        if child.name in NPC_NON_ACTIONS or child.name.lower().startswith("condition"):
            continue
        node = child.resolve()
        if child.name == "shop":
            shop = len(actions)
        if node.get_int("special"):
            special += 1
        actions.append(StringName(child.name))
        speeches.append(PackedStringArray([text(key) for key in _numbered_strings(node.child("speak"))]))
    return {
        "npc_name": text("name"),
        "role": text("func"),
        "actions": TypedArray("StringName", actions),
        "action_speeches": speeches,
        "special_action_count": special,
        "shop_action": shop,
        "speeches": PackedStringArray([text(key) for key in _numbered_strings(info.child("speak"))]),
        # The dialog lines the client shows itself ("d0" heads the quest menu, "d1" when every quest is done).
        "dialog_lines": {key: text(key) for key in ("d0", "d1") if text(key)},
        "citizen_speeches": _citizen_speeches(info, text),
    }


def _citizen_speeches(info: WzNode, text) -> list[dict]:
    """The citizen line sets of "info/speak/condition<n>" (npcs.md 5): each set's town ("citizenshipTown"), grade
    ("citizenshipGrade") and lines, resolved to their text."""
    speak = info.child("speak")
    if speak is None:
        return []
    sets = []
    for child in speak:
        if not child.name.lower().startswith("condition"):
            continue
        node = child.resolve()
        sets.append({"town": node.get_int("citizenshipTown"), "grade": node.get_int("citizenshipGrade"),
                     "lines": PackedStringArray([text(key) for key in _numbered_strings(node)])})
    return sets


def mob_skill_levels(context: ExportContext, mob_id: int) -> list[tuple[int, int]]:
    """Returns the (skill, level) pairs listed in a mob template's "info/skill"."""
    image_path = f"Mob/{mob_id:07d}.img"
    if not context.wz.has_image(image_path):
        return []
    info = context.wz.image(image_path).child("info")
    if info is None:
        return []
    pairs = []
    skill_root = info.child("skill")
    if skill_root is not None:
        pairs += [(entry.resolve().get_int("skill"), entry.resolve().get_int("level")) for entry in skill_root]
    # An attack's disease ("disease" + "level", e.g. Rotten Mushmom's Poison 125) is a mob skill level too.
    attack_root = info.child("attack")
    if attack_root is not None:
        for entry in attack_root:
            entry = entry.resolve()
            if entry.get_int("disease"):
                pairs.append((entry.get_int("disease"), entry.get_int("level", 1)))
    return pairs


def _mob_skill_level(context: ExportContext, skill_id: int, level: int) -> tuple[str, WzNode | None]:
    """Returns the image a mob skill lives in and its "level/<level>" node (None when missing), from either
    layout: one Skill/MobSkill.img (v83) or one image per skill (Classic World)."""
    split = MOB_SKILL_SPLIT_IMAGE % skill_id
    if context.wz.has_image(split):
        return split, context.wz.image(split).child(f"level/{level}")
    if context.wz.has_image(MOB_SKILL_IMAGE):
        return MOB_SKILL_IMAGE, context.wz.image(MOB_SKILL_IMAGE).child(f"{skill_id}/level/{level}")
    return MOB_SKILL_IMAGE, None


def mob_skill_summons(context: ExportContext, skill_id: int, level: int) -> list[int]:
    """Returns the mob ids a mob skill level summons."""
    node = _mob_skill_level(context, skill_id, level)[1]
    if node is None:
        return []
    node = node.resolve()
    return [child.resolve().value for child in node if child.name.isdigit() and isinstance(child.resolve().value, int)]


def export_mob_skill(context: ExportContext, skill_id: int, level: int) -> str | None:
    """Exports one level of a mob skill to mob_skill/<id>_<level>.tres."""
    image_path, node = _mob_skill_level(context, skill_id, level)
    if node is None:
        return None
    node = node.resolve()
    document = TresDocument(MOB_SKILL_SCRIPT, "MobSkillData")
    values = {
        "skill_id": skill_id,
        "level": level,
        "mp_cost": node.get_int("mpCon"),
        "interval": node.get_int("interval"),
        "hp": node.get_int("hp", 100),
        "x": node.get_int("x"),
        "y": node.get_int("y"),
        "time": node.get_int("time"),
        "prop": node.get_int("prop", 100),
        "count": node.get_int("count"),
        "summons": TypedArray("int", mob_skill_summons(context, skill_id, level)),
        "limit": node.get_int("limit"),
        "summon_effect": node.get_int("summonEffect"),
    }
    if node.child("lt") is not None and node.child("rb") is not None:
        values["has_area"] = True
        values["area"] = _rect(node)
    for key, name in (("effect", "effect"), ("mob_effect", "mob"), ("affected", "affected")):
        child = node.child(name)
        if child is not None:
            animation = animation_resource(context, document, image_path, child, f"mob_skill/{skill_id}")
            if animation is not None:
                values[key] = animation
    if node.child("mob") is not None:
        values["mob_effect_pos"] = int(properties_of(node.child("mob").resolve()).get("pos", 0))
    # "mob0", "mob1", ... play once on the affected mob, each at its own "pos" (buffs.md "Mob stat effects").
    once = []
    once_pos = []
    index = 0
    while (child := node.child(f"mob{index}")) is not None:
        animation = animation_resource(context, document, image_path, child, f"mob_skill/{skill_id}")
        if animation is not None:
            once.append(animation)
            once_pos.append(int(properties_of(child.resolve()).get("pos", 0)))
        index += 1
    if once:
        values["mob_effects_once"] = TypedArray(document.script(ANIMATION_SCRIPT), once)
        values["mob_effects_once_pos"] = TypedArray("int", once_pos)
    document.properties.update(values)
    return context.write(document, f"mob_skill/{skill_id}_{level}.tres")
