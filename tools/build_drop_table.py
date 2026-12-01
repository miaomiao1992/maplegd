"""Builds the server's drop table (src/server/data/drop_table_cw.tres) from the roadmap's drop data
(docs/roadmap/data/drops/drops.tsv and mesos.tsv; the reactors' from reactor_drops.tsv and reactor_mesos.tsv: the
items NiaMeowDB lists per CW breakable, with Cosmic's v83 reactor rates, by choice).
Rows listed in removed_drops.tsv (written by the editor's Data screen, "Remove Drop") are left out, and the values
in edited_drops.tsv (the Data screen records Inspector edits there) replace the built ones.

Every item row with a CW item id is kept with its source flags, so CW observations can override rows later. Rows
no source gives a rate for (community-only) get chance 0: they never drop until a rate is known. Mesos use
OSMLib's chance; their amount is the range CW players reported when there are reports with more up than down
votes, else OSMLib's single amount. Mobs with reports but no OSMLib row get the common OSMLib chance (assumed).

Run from this tools folder: python -I build_drop_table.py
"""

import csv
import os
import random
import string

HERE = os.path.dirname(os.path.abspath(__file__))
DROPS_DIR = os.path.join(HERE, "..", "docs", "roadmap", "data", "drops")
OUTPUT = os.path.join(HERE, "..", "src", "server", "data", "drop_table_cw.tres")

# The drops removed by hand (kind, owner_id, item_id, owner, item, removed), skipped when building.
REMOVED_FILE = "removed_drops.tsv"
# Values edited by hand (kind, owner_id, item_id, field, value, owner, item, edited), applied over the built ones.
EDITED_FILE = "edited_drops.tsv"
# The fields edited_drops.tsv may set: an item's, and the mesos' (item id 0).
ITEM_FIELDS = {"chance": float, "min_count": int, "max_count": int, "observed": bool}
MESO_FIELDS = ("meso_chance", "meso_min", "meso_max")
# Most OSMLib mobs drop mesos 65 % of the time; mobs with only community reports use it.
COMMUNITY_MESO_CHANCE = 0.65
# CW-only mobs (no OSMLib row at all: the Forgotten Hollow mobs, Rotten Mushmom, Shade) have NiaMeowDB's community
# item lists but no rate from any source. Their items the community votes up get the typical OSMLib rate of the
# item's kind (the median over this table's rated rows; the scrolls' mean, their median being the 60 % scrolls').
# Assumed: none of it is CW's.
ASSUMED_RATES = {"mob_etc": 0.4, "potion": 0.01, "ammo": 0.008, "ore": 0.003, "scroll": 0.003, "equip": 0.00008}
ASSUMED_RATE_OTHER = 0.003
# A quest's item that no source lists for the mob its quest names (drops.tsv item_map "quest-text": the quest's own
# text says which mob has it). Assumed rate, the one the table's other quest items have; quest items drop only while
# their quest needs them.
QUEST_TEXT_MAP = "quest-text"
ASSUMED_QUEST_RATE = 0.4


def item_kind(item_id):
    """The rate group of a CW item id."""
    prefix = item_id // 10000
    if item_id // 1000000 == 1:
        return "equip"
    if prefix == 204:
        return "scroll"
    if prefix in (200, 201, 202):
        return "potion"
    if prefix in (206, 207):
        return "ammo"
    if prefix == 400:
        return "mob_etc"
    if prefix in (401, 402):
        return "ore"
    return "other"

SOURCE_TEXT = (
    "Classic World's drop tables are server-side and unpublished. Built by tools/build_drop_table.py from "
    "docs/roadmap/data/drops (collected 2026-10-19): OSMLib's old-GMS rates and quantities mapped to CW item ids, "
    "with NiaMeowDB community votes and the pre-Big Bang MSEA reference list as flags on each row. Community-only "
    "items have no rate (chance 0), except on CW-only mobs (no OSMLib row at all: the Forgotten Hollow mobs, "
    "Rotten Mushmom, Shade), whose voted-up items get the typical OSMLib rate of their kind and whose mesos, "
    "without a report, are assumed from the level. Meso amounts are the CW players' reported range where reports exist, else "
    "OSMLib's amount. Reactors: NiaMeowDB's CW breakable drop lists with Cosmic's v83 reactor rates (each item "
    "1 / chance on its own; mesos and a minimum item count as Cosmic's reactor scripts). None of this is CW's real "
    "table."
)


def read_tsv(name):
    with open(os.path.join(DROPS_DIR, name), encoding="utf-8", newline="") as f:
        return list(csv.DictReader(f, delimiter="\t"))


def read_removed():
    """The drops removed by hand: {("mob" | "reactor", owner id, item id)}, item id 0 for the mesos."""
    path = os.path.join(DROPS_DIR, REMOVED_FILE)
    if not os.path.exists(path):
        return set()
    return {(row["kind"].strip(), int(row["owner_id"]), int(row["item_id"])) for row in read_tsv(REMOVED_FILE)}


def drop_removed(removed, kind, mesos, items):
    """Takes the removed rows out of ``mesos`` (owner id -> values) and ``items`` (owner id -> entries)."""
    for removed_kind, owner_id, item_id in removed:
        if removed_kind != kind:
            continue
        if item_id == 0:
            mesos.pop(owner_id, None)
        elif owner_id in items:
            items[owner_id] = [entry for entry in items[owner_id] if entry["item_id"] != item_id]


def read_edits():
    """The values edited by hand: {(kind, owner id, item id): {field: text}} (item id 0 for the mesos)."""
    path = os.path.join(DROPS_DIR, EDITED_FILE)
    if not os.path.exists(path):
        return {}
    edits = {}
    for row in read_tsv(EDITED_FILE):
        key = (row["kind"].strip(), int(row["owner_id"]), int(row["item_id"]))
        edits.setdefault(key, {})[row["field"].strip()] = row["value"].strip()
    return edits


def apply_edits(edits, kind, mesos, items, reactor=False):
    """Sets the edited values in ``mesos`` (owner id -> values) and ``items`` (owner id -> entries); returns how many
    fields applied (an edit whose drop is gone, or a field it can't set, is skipped)."""
    applied = 0
    for (edit_kind, owner_id, item_id), fields in edits.items():
        if edit_kind != kind:
            continue
        if item_id == 0:
            meso_fields = {field: value for field, value in fields.items() if field in MESO_FIELDS}
            if not meso_fields:
                continue
            values = list(mesos.get(owner_id, (0.0, 0, 0, 0 if reactor else "edited")))
            for field, value in meso_fields.items():
                index = MESO_FIELDS.index(field)
                values[index] = number(value) if index == 0 else number(value, int)
                applied += 1
            mesos[owner_id] = tuple(values)
            continue
        for entry in items.get(owner_id, []):
            if entry["item_id"] != item_id:
                continue
            for field, value in fields.items():
                if field not in ITEM_FIELDS:
                    continue
                kind_of = ITEM_FIELDS[field]
                entry[field] = value.lower() == "true" if kind_of is bool else number(value, kind_of)
                applied += 1
    return applied


def number(text, kind=float, default=0):
    text = (text or "").strip()
    return kind(float(text)) if text else default


_used_ids = set()


def resource_id(rng):
    while True:
        made = "Resource_" + "".join(rng.choice(string.ascii_lowercase + string.digits) for _ in range(5))
        if made not in _used_ids:
            _used_ids.add(made)
            return made


def gd_float(value):
    text = repr(float(value))
    return text[:-2] if text.endswith(".0") else text


def build_mesos():
    """Returns mob id → (chance, min, max, source)."""
    osmlib = {}
    reports = {}
    assumed = {}
    for row in read_tsv("mesos.tsv"):
        mob_id = int(row["mob_id"])
        if row["source"] == "osmlib":
            osmlib[mob_id] = (number(row["prob"]), number(row["osmlib_mesos"], int))
        elif row["source"] == "assumed":
            assumed[mob_id] = (number(row["community_min"], int), number(row["community_max"], int))
        elif row["source"] == "community":
            up, _, down = (row["votes"] or "0/0").partition("/")
            if number(up) > number(down):
                reports.setdefault(mob_id, []).append(
                    (number(row["community_min"], int), number(row["community_max"], int)))
    mesos = {}
    for mob_id in sorted(set(osmlib) | set(reports) | set(assumed)):
        ranges = reports.get(mob_id)
        if mob_id not in osmlib and not ranges:
            mesos[mob_id] = (COMMUNITY_MESO_CHANCE, assumed[mob_id][0], assumed[mob_id][1], "assumed")
        elif mob_id in osmlib:
            chance, amount = osmlib[mob_id]
            if ranges:
                mesos[mob_id] = (chance, min(r[0] for r in ranges), max(r[1] for r in ranges), "osmlib+community")
            else:
                mesos[mob_id] = (chance, amount, amount, "osmlib")
        else:
            mesos[mob_id] = (COMMUNITY_MESO_CHANCE, min(r[0] for r in ranges), max(r[1] for r in ranges),
                             "community")
    return mesos


def build_items():
    """Returns mob id → list of entry dictionaries, in the file's order."""
    items = {}
    rows = read_tsv("drops.tsv")
    rated_mobs = {int(row["mob_id"]) for row in rows if row["osmlib_prob"].strip()}
    for row in rows:
        if not row["cw_item"].strip():
            continue
        has_rate = bool(row["osmlib_prob"].strip())
        minimum = number(row["min"], int, 1) if has_rate else 1
        chance = number(row["osmlib_prob"]) if has_rate else 0.0
        voted_up = number(row["community_up"]) > number(row["community_down"])
        if int(row["mob_id"]) not in rated_mobs and voted_up:
            chance = ASSUMED_RATES.get(item_kind(int(row["cw_item"])), ASSUMED_RATE_OTHER)
        if row["item_map"] == QUEST_TEXT_MAP:
            chance = ASSUMED_QUEST_RATE
        items.setdefault(int(row["mob_id"]), []).append({
            "item_id": int(row["cw_item"]),
            "chance": chance,
            "min_count": minimum,
            "max_count": max(number(row["max"], int, minimum), minimum),
            "from_osmlib": has_rate,
            "gms_item": number(row["gms_item"], int),
            "item_map": row["item_map"].strip(),
            "shown_in_meowdb_osmlib": row["shown_in_meowdb_osmlib"].strip() == "y",
            "in_msea_reference": row["in_msea_ref"].strip() == "y",
            "community_up": number(row["community_up"]),
            "community_down": number(row["community_down"]),
        })
    return items


def build_reactors():
    """Returns (reactor id → (chance, min, max, min items), reactor id → list of entry dictionaries)."""
    mesos = {}
    for row in read_tsv("reactor_mesos.tsv"):
        mesos[int(row["reactor_id"])] = (number(row["meso_chance"]), number(row["meso_min"], int),
                                         number(row["meso_max"], int), number(row["min_items"], int))
    items = {}
    for row in read_tsv("reactor_drops.tsv"):
        up, _, down = (row["meowdb_votes"] or "0/0").partition("/")
        items.setdefault(int(row["reactor_id"]), []).append({
            "item_id": int(row["cw_item"]),
            "chance": number(row["chance"]),
            "gms_item": number(row["cosmic_item"], int),
            "item_map": "name",
            "community_up": number(up),
            "community_down": number(down),
        })
    return mesos, items


def write_group(lines, rng, scripts, ids, mesos, items, reactor=False):
    """Appends the sub-resources of ``ids`` (mobs or reactors) to ``lines``; returns id → resource id."""
    entry_script, mob_script = scripts
    refs = {}
    for group_id in ids:
        entry_ids = []
        for entry in items.get(group_id, []):
            entry_id = resource_id(rng)
            entry_ids.append(entry_id)
            lines += [f'[sub_resource type="Resource" id="{entry_id}"]', f'script = ExtResource("{entry_script}")']
            for key, value in entry.items():
                if isinstance(value, bool):
                    if value:
                        lines.append(f"{key} = true")
                elif isinstance(value, float):
                    if value:
                        lines.append(f"{key} = {gd_float(value)}")
                elif isinstance(value, str):
                    if value:
                        lines.append(f'{key} = "{value}"')
                elif value or key == "item_id":
                    if not (key in ("min_count", "max_count") and value == 1):
                        lines.append(f"{key} = {value}")
            lines.append("")
        ref = resource_id(rng)
        refs[group_id] = ref
        lines += [f'[sub_resource type="Resource" id="{ref}"]', f'script = ExtResource("{mob_script}")',
                  f"mob_id = {group_id}"]
        if group_id in mesos:
            if reactor:
                chance, low, high, min_items = mesos[group_id]
                lines += [f"meso_chance = {gd_float(chance)}", f"meso_min = {low}", f"meso_max = {high}",
                          'meso_source = "cosmic"']
                if min_items:
                    lines.append(f"min_items = {min_items}")
            else:
                chance, low, high, source = mesos[group_id]
                lines += [f"meso_chance = {gd_float(chance)}", f"meso_min = {low}", f"meso_max = {high}",
                          f'meso_source = "{source}"']
        if entry_ids:
            joined = ", ".join(f'SubResource("{entry_id}")' for entry_id in entry_ids)
            lines.append(f'items = Array[ExtResource("{entry_script}")]([{joined}])')
        lines.append("")
    return refs


def main():
    rng = random.Random(83)
    mesos = build_mesos()
    items = build_items()
    reactor_mesos, reactor_items = build_reactors()
    removed = read_removed()
    drop_removed(removed, "mob", mesos, items)
    drop_removed(removed, "reactor", reactor_mesos, reactor_items)
    edits = read_edits()
    edited = apply_edits(edits, "mob", mesos, items) + apply_edits(edits, "reactor", reactor_mesos, reactor_items, True)
    entry_script, mob_script, table_script = "1_entry", "2_mob", "3_table"
    lines = [
        '[gd_resource type="Resource" script_class="DropTableData" format=3]',
        "",
        f'[ext_resource type="Script" path="res://server/data/drop_entry_data.gd" id="{entry_script}"]',
        f'[ext_resource type="Script" path="res://server/data/mob_drops_data.gd" id="{mob_script}"]',
        f'[ext_resource type="Script" path="res://server/data/drop_table_data.gd" id="{table_script}"]',
        "",
    ]
    mob_ids = write_group(lines, rng, (entry_script, mob_script), sorted(set(mesos) | set(items)), mesos, items)
    reactor_ids = write_group(lines, rng, (entry_script, mob_script),
                              sorted(set(reactor_mesos) | set(reactor_items)), reactor_mesos, reactor_items, True)
    mobs = ",\n".join(f'{mob_id}: SubResource("{ref}")' for mob_id, ref in mob_ids.items())
    reactors = ",\n".join(f'{reactor_id}: SubResource("{ref}")' for reactor_id, ref in reactor_ids.items())
    lines += ["[resource]", f'script = ExtResource("{table_script}")', f'source = "{SOURCE_TEXT}"',
              f'mobs = Dictionary[int, ExtResource("{mob_script}")]({{\n{mobs}\n}})',
              f'reactors = Dictionary[int, ExtResource("{mob_script}")]({{\n{reactors}\n}})', ""]
    with open(OUTPUT, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines))
    print(f"{len(mob_ids)} mobs, {sum(len(v) for v in items.values())} item rows, {len(reactor_ids)} reactors "
          f"({len(removed)} removed and {edited} values edited by hand) -> {OUTPUT}")


if __name__ == "__main__":
    main()
