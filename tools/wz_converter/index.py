"""Builds the data browser's index: one ``<asset root>/index/<category>.json`` per category (equips, items, mobs, NPCs,
reactors, skills, maps, music, quests, drops, crafting, hair, faces, skins), summarizing the converted resources
already on disk and the server's data tables, for the editor's Data screen (``res://addons/data_browser``).

It reads the .tres files the converter wrote, so it always matches the asset root, whatever subset each converter
run touched. The converter rebuilds it at the end of every run; build it on its own with::

    python -m wz_converter.index --asset-root assets_cw

Each file holds ``title``, ``icon`` (the category's, or null), ``columns`` (``key``, ``title``, ``type`` "int" or
"text", "float", "audio" (a sound's res:// path)), ``facets`` (the filter buttons: a column ``key``, its ``title``,
``split`` for a column listing several values, ``bands`` to group numbers by tens, ``colors`` by value) and ``rows``: ``id``, ``name``, ``path`` (the
resource), ``scene`` (its editable scene's path, which may not exist yet), ``focus`` (optional: the property path inside the
resource to inspect, e.g. ["mobs", 2, "items", 5] for one drop), ``icon`` ([atlas page, x, y, width,
height] or null), ``tooltip`` and ``values`` (one per column).
"""
from __future__ import annotations

import argparse
import json
import re
import sys
import time
from dataclasses import dataclass, field
from pathlib import Path
from typing import Callable

from .godot.tres_reader import Call, Ref, TresFile, read

DEFAULT_PROJECT = Path(__file__).resolve().parents[2] / "src"
INDEX_FOLDER = "index"

# Job names by job id (ui/status_bar.gd JOB_NAMES, the client's StringPool names).
JOB_NAMES = {0: "Beginner", 100: "Swordsman", 110: "Fighter", 120: "Page", 130: "Spearman", 200: "Magician",
             210: "Wizard (Fire,Poison)", 220: "Wizard (Ice,Lightning)", 230: "Cleric", 300: "Archer", 310: "Hunter",
             320: "Crossbowman", 400: "Rogue", 410: "Assassin", 420: "Bandit"}
# An equip's reqJob bits (0 = every job, -1 = beginners only).
REQ_JOB_BITS = ((1, JOB_NAMES[100]), (2, JOB_NAMES[200]), (4, JOB_NAMES[300]), (8, JOB_NAMES[400]), (16, "Pirate"))
# Equipment types by item id / 10000.
EQUIP_TYPES = {100: "Hat", 101: "Face Accessory", 102: "Eye Accessory", 103: "Earrings", 104: "Top", 105: "Overall",
               106: "Bottom", 107: "Shoes", 108: "Gloves", 109: "Shield", 110: "Cape", 111: "Ring", 112: "Pendant",
               113: "Belt", 114: "Medal", 130: "One-Handed Sword", 131: "One-Handed Axe", 132: "One-Handed Blunt",
               133: "Dagger", 137: "Wand", 138: "Staff", 140: "Two-Handed Sword", 141: "Two-Handed Axe",
               142: "Two-Handed Blunt", 143: "Spear", 144: "Polearm", 145: "Bow", 146: "Crossbow", 147: "Claw",
               148: "Knuckle", 149: "Gun", 170: "Cash Weapon"}
# Inventory tabs by item id / 1,000,000.
ITEM_TABS = {2: "Use", 3: "Setup", 4: "Etc", 5: "Cash", 9: "Mesos"}
# Item families with a clearer name than their tab, by item id / 10000.
ITEM_FAMILIES = {200: "Potion", 201: "Food", 202: "Food", 203: "Return Scroll", 204: "Scroll", 206: "Arrow",
                 207: "Throwing Star", 210: "Summoning Sack", 301: "Chair", 400: "Monster Drop", 401: "Ore",
                 402: "Jewel Ore", 403: "Quest Item", 413: "Crafting"}
# Element letters of a mob's elemAttr ("F3": weak to fire) and a skill's elemAttr ("f"), and the mob's strength digit.
ELEMENTS = {"f": "Fire", "i": "Ice", "l": "Lightning", "s": "Poison", "h": "Holy", "d": "Dark", "p": "Physical"}
ELEMENT_STRENGTHS = {"1": "Immune", "2": "Strong", "3": "Weak"}
# The mob sounds shown as columns (Sound/Mob.img/<id>/<name>; the rarer Attack2, Skill2… are left out).
MOB_SOUNDS = ("Damage", "Die", "Attack1", "CharDam1", "Skill1")
# Hair colors (id % 10) and face colors (id / 100 % 10), with button swatches.
HAIR_COLORS = {0: ("Black", "#2b2b2b"), 1: ("Red", "#c0392b"), 2: ("Orange", "#e67e22"), 3: ("Blonde", "#f1c40f"),
               4: ("Green", "#27ae60"), 5: ("Blue", "#2980b9"), 6: ("Purple", "#8e44ad"), 7: ("Brown", "#8b5a2b")}
FACE_COLORS = {0: ("Black", "#2b2b2b"), 1: ("Blue", "#2980b9"), 2: ("Red", "#c0392b"), 3: ("Green", "#27ae60"),
               4: ("Hazel", "#a0782c"), 5: ("Sapphire", "#1f5fbf"), 6: ("Violet", "#9b59b6"),
               7: ("Amethyst", "#7d3c98"), 8: ("White", "#e8e8e8")}
# Crafting professions by index (item/crafting.gd PROFESSION_NAMES).
PROFESSIONS = ("Smithing", "Weaponcrafting", "Tailoring", "Woodcrafting", "Leatherworking", "Arcforge")
# Stat bonuses shown in the equips' and scrolls' "Stats" column: info key, label.
STAT_KEYS = (("incSTR", "STR"), ("incDEX", "DEX"), ("incINT", "INT"), ("incLUK", "LUK"), ("incMHP", "HP"),
             ("incMMP", "MP"), ("incACC", "Acc"), ("incEVA", "Avoid"), ("incSpeed", "Speed"), ("incJump", "Jump"),
             ("incCRD", "Crit"))
# Consumable effects shown in the items' "Effect" column: spec key, label.
SPEC_KEYS = (("hp", "HP"), ("mp", "MP"), ("hpR", "HP%"), ("mpR", "MP%"), ("pad", "Atk"), ("mad", "M.Atk"),
             ("pdd", "W.Def"), ("mdd", "M.Def"), ("acc", "Acc"), ("eva", "Avoid"), ("speed", "Speed"),
             ("jump", "Jump"), ("exp", "EXP"), ("expBuff", "EXP%"), ("morph", "Morph"))


@dataclass
class Column:
    key: str
    title: str
    type: str = "int"


@dataclass
class Facet:
    """A row of filter buttons for one column: one button per value (or per ``bands``-wide number range)."""

    key: str
    title: str
    # A column listing several values ("Swordsman, Archer") is split on this.
    split: str = ""
    bands: int = 0
    # Button swatches by value ("Black": "#202020"); other values show an entry's icon.
    colors: dict[str, str] = field(default_factory=dict)


@dataclass
class Category:
    name: str
    title: str
    script_class: str
    folder: str
    columns: list[Column]
    # (index, parsed file, file path) -> row values by column key, plus "name" and "tooltip"; None skips the file.
    row: Callable[["Index", TresFile, Path], dict | None] | None = None
    scene_folder: str = ""
    scene_digits: int = 7
    facets: list[Facet] = field(default_factory=list)
    # The entry whose icon stands for the category in the dock's list.
    icon_id: int = 0
    # Builds the rows itself (data that isn't one .tres per entry): index -> rows with "id", "name", "path",
    # "scene", "icon", "tooltip" and the values by column key.
    build: Callable[["Index"], list[dict]] | None = None


class Index:
    """The rows of every category, built in order (later categories can look up earlier ones' names)."""

    def __init__(self, project_dir: Path, asset_root: str) -> None:
        self.project_dir = project_dir
        self.asset_root = asset_root
        self.root = project_dir / asset_root
        self.names: dict[str, dict[int, str]] = {}
        self.mob_maps: dict[int, list[int]] = {}
        self.npc_maps: dict[int, list[int]] = {}
        self.npc_quests: dict[int, list[int]] = {}
        self.reactor_maps: dict[int, list[int]] = {}
        # BGM name ("Bgm00/FloralLife") -> the maps playing it.
        self.bgm_maps: dict[str, list[int]] = {}
        # Item icons by item id (equips and items), for the drop and crafting rows.
        self.item_icons: dict[int, list] = {}
        self.quest_areas = self._quest_areas()
        self.beauty_coupons = self._beauty_coupons()

    def _beauty_coupons(self) -> dict[str, dict[int, str]]:
        """The coupons each hair and face style is on (server/data/beauty_lists.json), by kind and style id."""
        path = self.project_dir / "server" / "data" / "beauty_lists.json"
        if not path.exists():
            return {}
        data = json.loads(path.read_text(encoding="utf-8"))
        coupons: dict[str, dict[int, str]] = {}
        for kind in ("hair", "face"):
            for coupon, genders in (data.get(kind) or {}).items():
                for ids in (genders or {}).values():
                    for style in ids:
                        previous = coupons.setdefault(kind, {}).get(style)
                        name = coupon.capitalize()
                        coupons[kind][style] = f"{previous}, {name}" if previous and name not in previous else name
        return coupons

    def sound_path(self, name: str) -> str | None:
        """The res:// path of converted sound ``name`` ("Bgm00/FloralLife", "Mob/0100100/Die"), or None."""
        for extension in (".mp3", ".wav", ".ogg"):
            path = self.root / "sound" / f"{name}{extension}"
            if path.exists():
                return self.res_path(path)
        return None

    def _quest_areas(self) -> dict[int, str]:
        """Quest area names by area id (Quest/QuestCategory.img, in the quest index)."""
        path = self.root / "quest" / "index.tres"
        if not path.exists():
            return {}
        categories = read(path).resource.get("categories") or {}
        return {entry["category"]: str(entry.get("title", "")) for key, entry in categories.items()
                if key.isdigit() and isinstance(entry, dict) and "category" in entry}

    def name_of(self, category: str, entry_id: int) -> str:
        """The name of ``entry_id`` in an already built category, or its id."""
        name = self.names.get(category, {}).get(entry_id, "")
        return f"{name} ({entry_id})" if name else (str(entry_id) if entry_id else "")

    def res_path(self, path: Path) -> str:
        return "res://" + path.relative_to(self.project_dir).as_posix()

    def scene_path(self, category: Category, entry_id: int) -> str:
        if not category.scene_folder:
            return ""
        client = self.asset_root.removeprefix("assets_")
        return f"res://{category.scene_folder}/{client}/{entry_id:0{category.scene_digits}d}.tscn"


def _int(value) -> int | None:
    """``value`` as an int when it is a number or a number string (WZ keeps some numbers as strings)."""
    if isinstance(value, bool):
        return int(value)
    if isinstance(value, int):
        return value
    if isinstance(value, float):
        return int(value)
    if isinstance(value, str):
        try:
            return int(value.strip())
        except ValueError:
            return None
    return None


def _first_region(tres: TresFile, value) -> list | None:
    """The atlas page and region of the first frame ``value`` (a SpriteAnimationData, SpriteData or AtlasTexture
    sub-resource) leads to, as [page, x, y, width, height]."""
    for _ in range(4):
        if not isinstance(value, Ref) or value.id not in tres.subs:
            return None
        resource_type, properties = tres.subs[value.id]
        if resource_type == "AtlasTexture":
            page = tres.ext_path(properties.get("atlas"))
            region = properties.get("region")
            if page is None or not isinstance(region, Call) or len(region.args) != 4:
                return None
            return [page, *(int(round(part)) for part in region.args)]
        if "texture" in properties:
            value = properties["texture"]
        elif isinstance(properties.get("frames"), list) and properties["frames"]:
            value = properties["frames"][0]
        else:
            return None
    return None


def _animation_region(tres: TresFile, animations, names=("stand", "fly", "move", "say")) -> list | None:
    """The first frame of the first of ``names`` an animations dictionary has (any animation otherwise)."""
    if not isinstance(animations, dict):
        return None
    for name in names:
        if name in animations:
            region = _first_region(tres, animations[name])
            if region:
                return region
    for value in animations.values():
        region = _first_region(tres, value)
        if region:
            return region
    return None


def _summary(values: dict, keys) -> str:
    parts = []
    for key, label in keys:
        number = _int(values.get(key))
        if number:
            parts.append(f"{label} {number:+d}" if label not in ("Morph",) else f"{label} {number}")
    return ", ".join(parts)


def _plain(text) -> str:
    """``text`` without the client's color and style codes (#c…#, #b, #k, #e, #n)."""
    text = re.sub(r"#[bcdegknr]", "", str(text).replace("\\n", "\n"))
    return text.replace("#", "")


def _short(text: str, length: int = 120) -> str:
    text = " ".join(_plain(text).split())
    return text if len(text) <= length else text[:length - 1] + "…"


def _mob_elements(value) -> str:
    """A mob's elemAttr ("H2L2S3") as "Holy: Strong, Lightning: Strong, Poison: Weak"."""
    text = str(value or "")
    parts = []
    for index in range(0, len(text) - 1, 2):
        element = ELEMENTS.get(text[index].lower(), text[index])
        parts.append(f"{element}: {ELEMENT_STRENGTHS.get(text[index + 1], text[index + 1])}")
    return ", ".join(parts)


def _skill_element(value) -> str:
    """A skill's elemAttr ("f") as "Fire"."""
    text = str(value or "")
    return ", ".join(ELEMENTS.get(char.lower(), char) for char in text)


def _req_job(value) -> str:
    job = _int(value) or 0
    if job == 0:
        return "All"
    if job == -1:
        return JOB_NAMES[0]
    names = [name for bit, name in REQ_JOB_BITS if job & bit]
    return ", ".join(names) or str(job)


def _equip_row(index: Index, tres: TresFile, path: Path) -> dict | None:
    item_id = tres.resource.get("id", 0)
    if item_id // 1000000 != 1:
        return None
    info = tres.resource.get("info") or {}
    requirements = ", ".join(f"{stat} {info[f'req{stat}']}" for stat in ("STR", "DEX", "INT", "LUK")
                             if _int(info.get(f"req{stat}")))
    kind = EQUIP_TYPES.get(item_id // 10000, str(item_id // 10000))
    return {
        "name": tres.resource.get("item_name", ""),
        "tooltip": _plain(tres.resource.get("description", "")),
        "icon": _first_region(tres, tres.resource.get("icon")),
        "type": kind + (" (Cash)" if _int(info.get("cash")) else ""),
        "level": _int(info.get("reqLevel")),
        "job": _req_job(info.get("reqJob")),
        "requires": requirements,
        "attack": _int(info.get("incPAD")) or _int(info.get("incWAT")),
        "magic": _int(info.get("incMAD")),
        "defense": _int(info.get("incPDD")),
        "magic_defense": _int(info.get("incMDD")),
        "stats": _summary(info, STAT_KEYS),
        "slots": _int(info.get("tuc")),
        "speed": _int(info.get("attackSpeed")),
        "price": _int(info.get("price")),
    }


def _item_row(index: Index, tres: TresFile, path: Path) -> dict | None:
    item_id = tres.resource.get("id", 0)
    if item_id // 1000000 == 1:
        return None
    info = tres.resource.get("info") or {}
    spec = tres.resource.get("spec") or {}
    effect = _summary(spec, SPEC_KEYS)
    duration = _int(spec.get("time"))
    if effect and duration and duration > 0:
        effect += f" for {duration // 1000}s"
    if _int(info.get("success")):
        effect = ", ".join(part for part in (f"{info['success']}% success", _summary(info, STAT_KEYS + (
            ("incPAD", "Atk"), ("incWAT", "Atk"), ("incMAD", "M.Atk"), ("incPDD", "W.Def"), ("incMDD", "M.Def"))),
            f"{info['cursed']}% destroy" if _int(info.get("cursed")) else "") if part)
    if not effect and _int(info.get("recoveryHP")):
        effect = f"HP +{info['recoveryHP']}/10s" + (f", MP +{info['recoveryMP']}" if info.get("recoveryMP") else "")
    family = ITEM_FAMILIES.get(item_id // 10000)
    tab = ITEM_TABS.get(item_id // 1000000, "")
    return {
        "name": tres.resource.get("item_name", ""),
        "tooltip": _plain(tres.resource.get("description", "")),
        "icon": _first_region(tres, tres.resource.get("icon")) or _first_region(tres, tres.resource.get("icon_raw")),
        "tab": tab,
        "type": family or tab,
        "level": _int(info.get("reqLevel")),
        "effect": effect,
        "stack": _int(info.get("slotMax")),
        "price": _int(info.get("price")),
        "description": _short(tres.resource.get("description", "")),
    }


def _mob_row(index: Index, tres: TresFile, path: Path) -> dict | None:
    info = tres.resource.get("info") or {}
    flags = [label for key, label in (("boss", "Boss"), ("undead", "Undead"), ("firstAttack", "Aggressive"),
                                      ("invincible", "Invincible"), ("hideName", "Hidden name"))
             if _int(info.get(key))]
    if "fly" in (tres.resource.get("animations") or {}):
        flags.append("Flying")
    link = _int(info.get("link"))
    mob_id = tres.resource.get("id", 0)
    sounds = {}
    for sound in MOB_SOUNDS:
        sounds[sound.lower()] = (index.sound_path(f"Mob/{mob_id:07d}/{sound}")
                                 or (index.sound_path(f"Mob/{link:07d}/{sound}") if link else None))
    return {
        **sounds,
        "name": tres.resource.get("mob_name", ""),
        "tooltip": "",
        "icon": _animation_region(tres, tres.resource.get("animations")),
        "level": _int(info.get("level")),
        "hp": _int(info.get("maxHP")),
        "mp": _int(info.get("maxMP")),
        "exp": _int(info.get("exp")),
        "attack": _int(info.get("PADamage")),
        "magic": _int(info.get("MADamage")),
        "defense": _int(info.get("PDDamage")),
        "magic_defense": _int(info.get("MDDamage")),
        "accuracy": _int(info.get("acc")),
        "avoid": _int(info.get("eva")),
        "speed": _int(info.get("speed")),
        "element": _mob_elements(info.get("elemAttr")),
        "flags": ", ".join(flags),
        "skills": len(tres.resource.get("skills") or []),
        "link": link or None,
    }


def _npc_row(index: Index, tres: TresFile, path: Path) -> dict | None:
    info = tres.resource.get("info") or {}
    scripts = info.get("script") if isinstance(info.get("script"), dict) else {}
    script_names = [entry.get("script", "") for entry in scripts.values() if isinstance(entry, dict)]
    flags = [label for key, label in (("trunkPut", "Storage"), ("citizenshipTown", "Citizenship"),
                                      ("housingPostBox", "Housing"), ("MapleTV", "MapleTV"), ("hideName", "Hidden name"))
             if _int(info.get(key))]
    if tres.resource.get("shop_action", -1) not in (-1, None):
        flags.append("Shop action")
    speeches = tres.resource.get("speeches") or []
    return {
        "name": tres.resource.get("npc_name", ""),
        "tooltip": "\n".join(str(line) for line in speeches[:5]),
        "icon": _animation_region(tres, tres.resource.get("animations")),
        "role": tres.resource.get("role", ""),
        "script": ", ".join(name for name in script_names if name),
        "flags": ", ".join(flags),
        "link": _int(info.get("link")) or None,
    }


def _skill_row(index: Index, tres: TresFile, path: Path) -> dict | None:
    skill_id = tres.resource.get("id", 0)
    properties = tres.resource.get("properties") or {}
    common = tres.resource.get("common") or {}
    levels = tres.resource.get("levels") or []
    requirements = tres.resource.get("requirements") or {}
    job = skill_id // 10000
    kinds = []
    if _int(properties.get("psd")):
        kinds.append("Passive")
    if _int(properties.get("invisible")):
        kinds.append("Hidden")
    return {
        "name": tres.resource.get("skill_name", ""),
        "tooltip": _plain(tres.resource.get("description", "")),
        "icon": _first_region(tres, tres.resource.get("icon")),
        "job": JOB_NAMES.get(job, str(job)),
        "max_level": len(levels) or _int(common.get("maxLevel")),
        "master_level": _int(properties.get("masterLevel")),
        "kind": ", ".join(kinds) or "Active",
        "element": _skill_element(properties.get("elemAttr")),
        "requires": ", ".join(f"{index.name_of('skills', int(skill))} Lv {level}"
                              for skill, level in requirements.items()),
        "description": _short(tres.resource.get("description", "")),
    }


def _map_row(index: Index, tres: TresFile, path: Path) -> dict | None:
    if not path.stem.isdigit():
        return None
    info = tres.sub(tres.resource.get("info")) or {}
    mobs: dict[int, int] = {}
    npcs: list[int] = []
    for spawn in tres.resource.get("life") or []:
        spawn = tres.sub(spawn) or {}
        template = spawn.get("template_id", 0)
        if spawn.get("type", 0) == 1:
            npcs.append(template)
            index.npc_maps.setdefault(template, []).append(tres.resource.get("id", 0))
        else:
            if template not in mobs:
                index.mob_maps.setdefault(template, []).append(tres.resource.get("id", 0))
            mobs[template] = mobs.get(template, 0) + 1
    return_map = _int(info.get("return_map"))
    map_id = tres.resource.get("id", 0)
    for reactor in {_int(entry.get("id")) for entry in tres.resource.get("reactors") or [] if isinstance(entry, dict)}:
        if reactor is not None:
            index.reactor_maps.setdefault(reactor, []).append(map_id)
    bgm = str(info.get("bgm", ""))
    if bgm:
        index.bgm_maps.setdefault(bgm, []).append(map_id)
    return {
        "name": tres.resource.get("map_name", ""),
        "tooltip": tres.resource.get("map_desc", ""),
        # The minimap, as a thumbnail.
        "icon": _first_region(tres, (tres.sub(tres.resource.get("minimap")) or {}).get("canvas")),
        "street": tres.resource.get("street_name", ""),
        "town": "Yes" if info.get("town") else "",
        "mobs": ", ".join(f"{index.names.get('mobs', {}).get(mob, mob)} ×{count}" for mob, count in
                          sorted(mobs.items(), key=lambda pair: -pair[1])),
        "spawns": sum(mobs.values()) or None,
        "npcs": ", ".join(str(index.names.get("npcs", {}).get(npc, npc)) for npc in npcs),
        "portals": len(tres.resource.get("portals") or []) or None,
        "bgm": index.sound_path(bgm) or bgm or None,
        "return_map": None if return_map in (None, 999999999) else return_map,
    }


def _quest_row(index: Index, tres: TresFile, path: Path) -> dict | None:
    if not path.stem.isdigit():
        return None
    info = tres.resource.get("info") or {}
    start = tres.resource.get("start_check") or {}
    complete = tres.resource.get("complete_check") or {}
    repeat = [label for key, label in (("weeklyRepeat", "Weekly"), ("dayByDay", "Daily")) if _int(start.get(key))]
    if _int(start.get("interval")) is not None and "interval" in start:
        repeat.append("Interval")
    jobs = start.get("job") if isinstance(start.get("job"), dict) else {}
    quest_id = tres.resource.get("id", 0)
    for npc in {_int(start.get("npc")) or 0, _int(complete.get("npc")) or 0} - {0}:
        index.npc_quests.setdefault(npc, []).append(quest_id)
    return {
        "name": tres.resource.get("quest_name", ""),
        "tooltip": str(info.get("0", "")).replace("\\n", "\n"),
        "icon": None,
        "parent": str(info.get("parent", "")),
        "area": index.quest_areas.get(_int(info.get("area")) or 0, str(info.get("area", ""))),
        "level": _int(start.get("lvmin")),
        "start_npc": index.name_of("npcs", _int(start.get("npc")) or 0),
        "end_npc": index.name_of("npcs", _int(complete.get("npc")) or 0),
        "jobs": ", ".join(JOB_NAMES.get(_int(job) or 0, str(job)) for job in jobs.values()),
        "repeat": ", ".join(repeat),
        "event": "Yes" if start.get("end") or start.get("start") else "",
    }


CATEGORIES = [
    Category("mobs", "Mobs", "MobData", "mob", [
        Column("id", "ID"), Column("name", "Name", "text"), Column("level", "Lv"), Column("hp", "HP"),
        Column("mp", "MP"), Column("exp", "EXP"), Column("attack", "Atk"), Column("magic", "M.Atk"),
        Column("defense", "W.Def"), Column("magic_defense", "M.Def"), Column("accuracy", "Acc"),
        Column("avoid", "Avoid"), Column("speed", "Speed"), Column("element", "Element", "text"),
        Column("flags", "Flags", "text"), Column("skills", "Skills"), Column("maps", "Spawns In", "text"),
        *[Column(sound.lower(), sound, "audio") for sound in MOB_SOUNDS], Column("drops", "Drops"),
        Column("link", "Link")],
        _mob_row, "mobs", facets=[Facet("level", "Level", bands=10), Facet("flags", "Flags", split=", "),
                                      Facet("element", "Element", split=", ")],
        icon_id=2),
    Category("npcs", "NPCs", "NpcData", "npc", [
        Column("id", "ID"), Column("name", "Name", "text"), Column("role", "Role", "text"),
        Column("maps", "Maps", "text"), Column("quests", "Quests", "text"), Column("script", "Script", "text"),
        Column("flags", "Flags", "text"), Column("link", "Link")],
        _npc_row, "npcs", facets=[Facet("role", "Role"), Facet("flags", "Flags", split=", ")], icon_id=2),
    Category("equips", "Equips", "ItemData", "item", [
        Column("id", "ID"), Column("name", "Name", "text"), Column("type", "Type", "text"), Column("level", "Lv"),
        Column("job", "Job", "text"), Column("requires", "Requires", "text"), Column("attack", "Atk"),
        Column("magic", "M.Atk"), Column("defense", "W.Def"), Column("magic_defense", "M.Def"),
        Column("stats", "Stats", "text"), Column("slots", "Slots"), Column("speed", "Atk Speed"),
        Column("price", "Price"), Column("dropped_by", "Dropped By")],
        _equip_row, facets=[Facet("type", "Type"), Facet("job", "Job", split=", "),
                            Facet("level", "Level", bands=10)],
        icon_id=1302000),
    Category("items", "Items", "ItemData", "item", [
        Column("id", "ID"), Column("name", "Name", "text"), Column("tab", "Tab", "text"),
        Column("type", "Type", "text"), Column("level", "Lv"), Column("effect", "Effect", "text"),
        Column("stack", "Stack"), Column("price", "Price"), Column("dropped_by", "Dropped By"),
        Column("description", "Description", "text")],
        _item_row, facets=[Facet("tab", "Tab"), Facet("type", "Type")], icon_id=2000000),
    Category("skills", "Skills", "SkillData", "skill", [
        Column("id", "ID"), Column("name", "Name", "text"), Column("job", "Job", "text"),
        Column("max_level", "Max Lv"), Column("master_level", "Master Lv"), Column("kind", "Kind", "text"),
        Column("element", "Element", "text"), Column("requires", "Requires", "text"),
        Column("description", "Description", "text")],
        _skill_row, facets=[Facet("job", "Job"), Facet("kind", "Kind")], icon_id=1000),
    Category("maps", "Maps", "MapData", "map/map", [
        Column("id", "ID"), Column("street", "Street", "text"), Column("name", "Name", "text"),
        Column("town", "Town", "text"), Column("spawns", "Spawns"), Column("mobs", "Mobs", "text"),
        Column("npcs", "NPCs", "text"), Column("portals", "Portals"), Column("bgm", "BGM", "audio"),
        Column("return_map", "Return Map")],
        _map_row, "maps", 9, facets=[Facet("street", "Street"), Facet("town", "Town")], icon_id=-1),
    Category("quests", "Quests", "QuestData", "quest", [
        Column("id", "ID"), Column("name", "Name", "text"), Column("parent", "Group", "text"),
        Column("area", "Area", "text"), Column("level", "Lv"), Column("start_npc", "Start NPC", "text"),
        Column("end_npc", "End NPC", "text"), Column("jobs", "Jobs", "text"), Column("repeat", "Repeat", "text"),
        Column("event", "Event", "text")],
        _quest_row, facets=[Facet("area", "Area"), Facet("level", "Level", bands=10),
                            Facet("repeat", "Repeat", split=", ")]),
]
# Skills are built before their own "Requires" names resolve, so they read the skill names in a first pass.
NAME_FIELDS = {"SkillData": "skill_name"}


def _build_category(index: Index, category: Category) -> dict:
    if category.build is not None:
        return _build_custom(index, category)
    folder = index.root / category.folder
    rows = []
    names: dict[int, str] = {}
    parsed: list[tuple[Path, TresFile]] = []
    for path in sorted(folder.glob("*.tres")) if folder.is_dir() else []:
        tres = read(path)
        if tres.script_class != category.script_class:
            continue
        parsed.append((path, tres))
        if category.script_class in NAME_FIELDS:
            names[tres.resource.get("id", 0)] = tres.resource.get(NAME_FIELDS[category.script_class], "")
    if names:
        index.names[category.name] = names
    for path, tres in parsed:
        row = category.row(index, tres, path)
        if row is None:
            continue
        entry_id = row.get("id", tres.resource.get("id", 0))
        entry_id = _int(entry_id) or 0
        names[entry_id] = row["name"]
        if category.name in ("equips", "items") and row.get("icon"):
            index.item_icons[entry_id] = row["icon"]
        values = [entry_id if column.key == "id" else row.get(column.key) for column in category.columns]
        rows.append({
            "id": entry_id,
            "name": row["name"],
            "path": index.res_path(path),
            "scene": index.scene_path(category, entry_id),
            "icon": row.get("icon"),
            "tooltip": row.get("tooltip", ""),
            "values": [value if value not in ("",) else None for value in values],
        })
    index.names[category.name] = names
    return _category_data(index, category, rows)


def _category_data(index: Index, category: Category, rows: list[dict]) -> dict:
    facets = [{"key": facet.key, "title": facet.title, "split": facet.split, "bands": facet.bands,
               "colors": facet.colors} for facet in category.facets]
    icon = next((row["icon"] for row in rows if row["id"] == category.icon_id and row["icon"]), None)
    # Without a chosen entry the first one with an icon stands in (icon_id -1: none, the dock shows an editor icon).
    if icon is None and category.icon_id == 0:
        icon = next((row["icon"] for row in rows if row["icon"]), None)
    return {"title": category.title, "icon": icon, "columns": [column.__dict__ for column in category.columns],
            "facets": facets, "rows": rows}


def _build_custom(index: Index, category: Category) -> dict:
    rows = []
    names: dict[int, str] = {}
    for row in category.build(index):
        names[row["id"]] = row["name"]
        values = [row.get(column.key) for column in category.columns]
        rows.append({
            "id": row["id"],
            "name": row["name"],
            "path": row.get("path", ""),
            "scene": row.get("scene", ""),
            "icon": row.get("icon"),
            "tooltip": row.get("tooltip", ""),
            "values": [value if value not in ("",) else None for value in values],
            **({"focus": row["focus"]} if "focus" in row else {}),
        })
    index.names[category.name] = names
    return _category_data(index, category, rows)


def _reactor_row(index: Index, tres: TresFile, path: Path) -> dict | None:
    if not path.stem.isdigit():
        return None
    values = tres.resource.get("values") or {}
    canvases = tres.resource.get("canvases") or {}
    states = {key.split("/")[0] for key in canvases if key.split("/")[0].isdigit()}
    icon_key = next((key for key in ("0/0", "0") if key in canvases), next(iter(canvases), None))
    return {
        "id": int(path.stem),
        "name": str(values.get("info/info", "")) or f"Reactor {int(path.stem)}",
        "tooltip": "",
        "icon": _first_region(tres, canvases.get(icon_key)) if icon_key else None,
        "states": len(states) or None,
        "script": str(values.get("action", "")),
    }


def _music_rows(index: Index) -> list[dict]:
    rows = []
    sound_dir = index.root / "sound"
    files = sorted(path for folder in sound_dir.glob("Bgm*") if folder.is_dir() for path in folder.iterdir()
                   if path.suffix in (".mp3", ".wav", ".ogg"))
    for number, path in enumerate(files, 1):
        name = f"{path.parent.name}/{path.stem}"
        maps = index.bgm_maps.get(name, [])
        rows.append({
            "id": number,
            "name": path.stem,
            "path": index.res_path(path),
            "folder": path.parent.name,
            "track": index.res_path(path),
            "used": len(maps) or None,
            "maps": ", ".join(index.name_of("maps", map_id) for map_id in maps),
        })
    return rows


def _drop_rows(index: Index) -> list[dict]:
    path = index.project_dir / "server" / "data" / "drop_table_cw.tres"
    if not path.exists():
        return []
    tres = read(path)
    rows = []
    for source_kind, key in (("Mob", "mobs"), ("Reactor", "reactors")):
        table = tres.resource.get(key) or {}
        for owner_id, ref in table.items():
            drops = tres.sub(ref) or {}
            owner = index.name_of("mobs" if source_kind == "Mob" else "reactors", int(owner_id))
            entries = [tres.sub(entry) or {} for entry in drops.get("items") or []]
            # Where each row sits in the table, for the dock to inspect just that entry.
            focus = [[key, int(owner_id), "items", number] for number in range(len(entries))]
            if drops.get("meso_chance"):
                focus.append([key, int(owner_id)])
                entries.append({"item_id": 0, "chance": drops["meso_chance"], "min_count": drops.get("meso_min", 0),
                                "max_count": drops.get("meso_max", 0), "meso_source": drops.get("meso_source", "")})
            for entry, entry_focus in zip(entries, focus):
                item_id = int(entry.get("item_id", 0))
                low, high = int(entry.get("min_count", 1)), int(entry.get("max_count", 1))
                sources = [label for key, label in (("from_osmlib", "OSMLib"), ("in_msea_reference", "MSEA"),
                                                    ("shown_in_meowdb_osmlib", "MeowDB"), ("observed", "Observed"))
                           if entry.get(key)]
                if entry.get("meso_source"):
                    sources.append(str(entry["meso_source"]))
                up, down = float(entry.get("community_up", 0)), float(entry.get("community_down", 0))
                confirmed = entry.get("observed") or entry.get("in_msea_reference") or up > down
                rows.append({
                    "id": len(rows) + 1,
                    "name": "Mesos" if item_id == 0 else index.names.get("equips", {}).get(
                        item_id, index.names.get("items", {}).get(item_id, str(item_id))),
                    "path": index.res_path(path),
                    "focus": entry_focus,
                    "icon": index.item_icons.get(item_id if item_id else 9000000),
                    "source_kind": source_kind,
                    "owner": owner,
                    "owner_id": int(owner_id),
                    "item": item_id or None,
                    "chance": round(float(entry.get("chance", 0)) * 100, 4),
                    "count": f"{low}" if low == high else f"{low}-{high}",
                    "sources": ", ".join(sources),
                    "votes": f"+{up:g} / -{down:g}" if up or down else "",
                    "confirmed": "Yes" if confirmed else "No",
                })
    return rows


def _crafting_rows(index: Index) -> list[dict]:
    path = index.project_dir / "server" / "data" / "craft_recipes.json"
    if not path.exists():
        return []
    data = json.loads(path.read_text(encoding="utf-8"))
    rows = []

    def item_name(item_id: int) -> str:
        return index.names.get("equips", {}).get(item_id, index.names.get("items", {}).get(item_id, str(item_id)))

    for recipe in data.get("recipes", []):
        result = int(recipe.get("result", 0))
        profession = int(recipe.get("profession", 0))
        rows.append({
            "id": int(recipe["key"]),
            "name": item_name(result),
            "path": index.res_path(path),
            "icon": index.item_icons.get(result),
            "profession": PROFESSIONS[profession] if profession < len(PROFESSIONS) else str(profession),
            "level": recipe.get("level"),
            "result": result,
            "count": recipe.get("result_count"),
            "ingredients": ", ".join(f"{item_name(int(item))} ×{count}" for item, count in recipe.get("ingredients", [])),
            "meso": recipe.get("meso") or None,
            "exp": recipe.get("exp") or None,
            "seconds": round(int(recipe.get("process_ms", 0)) / 1000, 1) or None,
            "cooldown": recipe.get("cooldown_sec") or None,
        })
    return rows


# Drawing order of avatar layers in an icon (lower first); unlisted layers sit in the middle.
LAYER_ORDER = {"hairBelowBody": 0, "backHair": 0, "hair": 1, "hairShade": 2, "hairOverHead": 3, "accessoryEar": 3}


def _avatar_icon(tres: TresFile, frames) -> dict | None:
    """The first frame of an avatar action as stacked layers: {"layers": [[page, x, y, width, height, dx, dy], …]},
    each layer's offset (dx, dy) from the shared brow point (its origin plus its brow map point)."""
    if not isinstance(frames, list) or not frames:
        return None
    frame = tres.sub(frames[0]) or {}
    layers = []
    for sprite_ref in frame.get("sprites") or []:
        sprite = tres.sub(sprite_ref) or {}
        region = _first_region(tres, sprite_ref)
        if not region:
            continue
        origin = sprite.get("origin")
        brow = (sprite.get("map_points") or {}).get("brow")
        ox, oy = origin.args if isinstance(origin, Call) else (0, 0)
        bx, by = brow.args if isinstance(brow, Call) else (0, 0)
        order = LAYER_ORDER.get(str(sprite.get("layer", "")), 1)
        layers.append((order, [*region, -(ox + bx), -(oy + by)]))
    layers.sort(key=lambda pair: pair[0])
    return {"layers": [layer for _order, layer in layers]} if layers else None


def _gender(part_id: int) -> str:
    # 30000-30999 / 20000-20999 are male styles, 31000-31999 / 21000-21999 female (by the thousands digit).
    return "Female" if part_id // 1000 % 2 else "Male"


def _hair_row(index: Index, tres: TresFile, path: Path) -> dict | None:
    hair_id = _int(tres.resource.get("id")) or 0
    style = hair_id - hair_id % 10
    actions = tres.resource.get("actions") or {}
    return {
        "id": hair_id,
        "name": tres.resource.get("item_name", "") or f"Hair {hair_id}",
        "tooltip": "",
        "icon": _avatar_icon(tres, actions.get("default")),
        "style": style,
        "color": HAIR_COLORS.get(hair_id % 10, (str(hair_id % 10), ""))[0],
        "gender": _gender(hair_id),
        "coupon": index.beauty_coupons.get("hair", {}).get(style, ""),
    }


def _face_row(index: Index, tres: TresFile, path: Path) -> dict | None:
    face_id = _int(tres.resource.get("id")) or 0
    color = face_id // 100 % 10
    style = face_id - color * 100
    actions = tres.resource.get("actions") or {}
    return {
        "id": face_id,
        "name": tres.resource.get("item_name", "") or f"Face {face_id}",
        "tooltip": "",
        "icon": _avatar_icon(tres, actions.get("default")),
        "style": style,
        "color": FACE_COLORS.get(color, (str(color), ""))[0],
        "gender": _gender(face_id),
        "coupon": index.beauty_coupons.get("face", {}).get(style, ""),
    }


def _skin_rows(index: Index) -> list[dict]:
    rows = []
    base = index.root / "character" / "base"
    for head in sorted(base.glob("000120*.tres")):
        tres = read(head)
        skin = int(head.stem) - 12000
        body = base / f"{2000 + skin:08d}.tres"
        actions = tres.resource.get("actions") or {}
        rows.append({
            "id": skin,
            "name": tres.resource.get("item_name", "") or f"Skin {skin}",
            "path": index.res_path(head),
            "icon": _avatar_icon(tres, actions.get("front") or actions.get("stand1")),
            "head": 12000 + skin,
            "body": 2000 + skin if body.exists() else None,
        })
    return rows


CATEGORIES += [
    Category("reactors", "Reactors", "UiLayoutData", "reactor", [
        Column("id", "ID"), Column("name", "Name", "text"), Column("states", "States"),
        Column("script", "Script", "text"), Column("drops", "Drops"), Column("maps", "Maps", "text")],
        _reactor_row),
    Category("music", "Music", "", "", [
        Column("id", "#"), Column("name", "Name", "text"), Column("track", "Track", "audio"),
        Column("folder", "Folder", "text"), Column("used", "Maps Using"), Column("maps", "Maps", "text")],
        build=_music_rows, facets=[Facet("folder", "Folder")]),
    Category("drops", "Drops", "", "", [
        Column("id", "#"), Column("name", "Item", "text"), Column("item", "Item ID"),
        Column("source_kind", "From", "text"), Column("owner", "Dropped By", "text"), Column("owner_id", "Owner ID"),
        Column("chance", "Chance %", "float"),
        Column("count", "Count", "text"), Column("confirmed", "Confirmed", "text"), Column("sources", "Sources", "text"),
        Column("votes", "Votes", "text")],
        build=_drop_rows, facets=[Facet("source_kind", "From"), Facet("confirmed", "Confirmed"),
                                  Facet("sources", "Sources", split=", ")], icon_id=1),
    Category("crafting", "Crafting", "", "", [
        Column("id", "Key"), Column("name", "Result", "text"), Column("result", "Item ID"),
        Column("count", "Count"), Column("profession", "Profession", "text"), Column("level", "Lv"),
        Column("ingredients", "Ingredients", "text"), Column("meso", "Meso"), Column("exp", "EXP"),
        Column("seconds", "Seconds", "float"), Column("cooldown", "Cooldown")],
        build=_crafting_rows, facets=[Facet("profession", "Profession"), Facet("level", "Level")], icon_id=1000),
    Category("hair", "Hair", "AvatarPartData", "character/hair", [
        Column("id", "ID"), Column("name", "Name", "text"), Column("style", "Style"), Column("color", "Color", "text"),
        Column("gender", "Gender", "text"), Column("coupon", "Coupon", "text")],
        _hair_row, facets=[Facet("color", "Color", colors={name: swatch for name, swatch in HAIR_COLORS.values()}), Facet("gender", "Gender"),
                           Facet("coupon", "Coupon", split=", ")], icon_id=30000),
    Category("faces", "Faces", "AvatarPartData", "character/face", [
        Column("id", "ID"), Column("name", "Name", "text"), Column("style", "Style"), Column("color", "Color", "text"),
        Column("gender", "Gender", "text"), Column("coupon", "Coupon", "text")],
        _face_row, facets=[Facet("color", "Color", colors={name: swatch for name, swatch in FACE_COLORS.values()}), Facet("gender", "Gender"),
                           Facet("coupon", "Coupon", split=", ")], icon_id=20000),
    Category("skins", "Skins", "", "", [
        Column("id", "Skin"), Column("name", "Name", "text"), Column("head", "Head ID"), Column("body", "Body ID")],
        build=_skin_rows, icon_id=0),
]


def build_index(project_dir: Path, asset_root: str, log: Callable[[str], None] = print) -> list[Path]:
    """Writes every category's index file under ``<project>/<asset root>/index/``; returns the files written."""
    index = Index(project_dir, asset_root)
    out_dir = index.root / INDEX_FOLDER
    out_dir.mkdir(parents=True, exist_ok=True)
    built = {}
    for category in CATEGORIES:
        started = time.perf_counter()
        built[category.name] = _build_category(index, category)
        log(f"index {category.name}: {len(built[category.name]['rows'])} rows in "
            f"{time.perf_counter() - started:.1f}s")
    _fill_relations(index, built)
    _fill_drop_counts(built)
    written = []
    for name, data in built.items():
        path = out_dir / f"{name}.json"
        path.write_text(json.dumps(data, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
        written.append(path)
    log(f"index -> {index.res_path(out_dir)}")
    return written


def _fill_relations(index: Index, built: dict[str, dict]) -> None:
    """Fills the columns that list other entries: a mob's and an NPC's maps, an NPC's quests."""
    relations = {("mobs", "maps"): (index.mob_maps, "maps"), ("npcs", "maps"): (index.npc_maps, "maps"),
                 ("npcs", "quests"): (index.npc_quests, "quests"), ("reactors", "maps"): (index.reactor_maps, "maps")}
    for (category, key), (links, target) in relations.items():
        data = built.get(category)
        if data is None:
            continue
        column = next(i for i, spec in enumerate(data["columns"]) if spec["key"] == key)
        for row in data["rows"]:
            ids = list(dict.fromkeys(links.get(row["id"], [])))
            row["values"][column] = ", ".join(index.name_of(target, entry) for entry in ids) or None


def _fill_drop_counts(built: dict[str, dict]) -> None:
    """Fills how many items each mob and reactor drops, and how many mobs and reactors drop each item."""
    drops = built.get("drops")
    if drops is None:
        return
    keys = [spec["key"] for spec in drops["columns"]]
    owned: dict[tuple[str, int], int] = {}
    dropped_by: dict[int, set] = {}
    for row in drops["rows"]:
        values = dict(zip(keys, row["values"]))
        item = values.get("item")
        if item is None:
            continue
        owner = (values["source_kind"], values["owner_id"])
        owned[owner] = owned.get(owner, 0) + 1
        dropped_by.setdefault(item, set()).add(owner)
    counts = {"mobs": ("drops", lambda row: owned.get(("Mob", row["id"]))),
              "reactors": ("drops", lambda row: owned.get(("Reactor", row["id"]))),
              "equips": ("dropped_by", lambda row: len(dropped_by.get(row["id"], ())) or None),
              "items": ("dropped_by", lambda row: len(dropped_by.get(row["id"], ())) or None)}
    for category, (key, count) in counts.items():
        data = built.get(category)
        if data is None:
            continue
        column = next(i for i, spec in enumerate(data["columns"]) if spec["key"] == key)
        for row in data["rows"]:
            row["values"][column] = count(row)


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(prog="wz_converter.index", description=__doc__.splitlines()[0])
    parser.add_argument("--project", default=DEFAULT_PROJECT, type=Path, help="Godot project folder (default: %(default)s)")
    parser.add_argument("--asset-root", default="assets_cw", help="asset root to index (default: %(default)s)")
    args = parser.parse_args(argv)
    if not (args.project / args.asset_root).is_dir():
        print(f"no asset root {args.project / args.asset_root}")
        return 1
    build_index(args.project, args.asset_root)
    return 0


if __name__ == "__main__":
    sys.exit(main())
