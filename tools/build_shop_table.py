"""Builds the server's NPC shop lists (src/server/data/shop_table_cw.tres) from the roadmap's NiaMeowDB
shop data (docs/roadmap/data/meowdb/shops.tsv, shop_items.tsv), resolving the site's item names to the client's
item ids (String/Eqp, Consume, Ins, Etc in the frozen client; non-cash items; the lowest id on a tie).

Only shops the site lists as available at launch are kept (the Maple Island shops with their COT2 prices too).
Names that don't resolve are reported and left out. Also writes shop_item_ids.txt (every item id the shops sell)
next to this script, for converting them (--items / --equips).

Run from this tools folder: python -I build_shop_table.py <client folder>
"""

import csv
import os
import random
import string
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from wz_converter.wz import WzFileSystem  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
MEOWDB = os.path.join(HERE, "..", "docs", "roadmap", "data", "meowdb")
OUTPUT = os.path.join(HERE, "..", "src", "server", "data", "shop_table_cw.tres")
ID_LIST = os.path.join(HERE, "shop_item_ids.txt")

# Citizenship grades by title (docs/roadmap/cw-systems.md, "Grades").
GRADES = {"Traveler": 1, "Visitor": 2, "Helpful Stranger": 3, "Recognized Guest": 4, "Town Resident": 5,
          "Trusted Neighbor": 6, "Distinguished Citizen": 7, "Town Patron": 8, "Guardian of the Village": 9,
          "Citizen of Honor": 10}
# The citizenship shops sell their own account-sharable copies of these items (CW v2.0.0: Elixir and ten Lesser
# scrolls; the same names as the tradable ones).
CITIZEN_COPIES = {2000011, 2040324, 2040325, 2040412, 2040520, 2040521, 2040522, 2040523, 2040612, 2040816, 2040817}
# Site names that differ from the client's.
ALIASES = {"Arrow for Bow": "Arrows for Bows", "Arrow for Crossbow": "Arrows for Crossbows",
           "Subi Throwing-Stars": "Subi Throwing Stars", "Subi Throwing-Star": "Subi Throwing Stars",
           "Blue Jeans Shorts": "Blue Jean Shorts", "Red Pao Bottom": "Red Pao Bottoms",
           "Blue Pao Bottom": "Blue Pao Bottoms", "Black Pao Bottom": "Black Pao Bottoms",
           "Nyroth's Mystery Deco Box": "Nyroth’s Mystery Deco Box"}

SOURCE_TEXT = (
    "Classic World's shop lists are server-side. Built by tools/build_shop_table.py from NiaMeowDB's launch shop "
    "pages (docs/roadmap/data/meowdb, collected 2026-10-18; the Forgotten Hollow shops 2026-11-19), item names "
    "resolved to the client's ids. The site "
    "warned some pages still showed second-test (COT2) prices; the Maple Island shops are COT2 values."
)


def read_tsv(name):
    with open(os.path.join(MEOWDB, name), encoding="utf-8", newline="") as f:
        return list(csv.DictReader(f, delimiter="\t"))


def normalize(name):
    """A name for matching: lower case, no "(M)" / "(F)", hyphens as spaces, single spaces."""
    name = name.lower().replace("(m)", " ").replace("(f)", " ").replace("-", " ")
    return " ".join(name.split())


def gender_of(name):
    """0 for a site name ending "(M)", 1 for "(F)", None otherwise."""
    name = name.strip().lower()
    return 0 if name.endswith("(m)") else 1 if name.endswith("(f)") else None


def pick(ids, gender):
    """The id to use among same-named items: the one of the named gender (an equip id's thousands digit: 0 male,
    1 female), else the lowest."""
    if gender is not None:
        matching = [item_id for item_id in ids if item_id // 1000000 == 1 and item_id // 1000 % 10 == gender]
        if matching:
            return matching[0]
    return ids[0]


def item_names(fs):
    """Normalized name → sorted non-cash item ids."""
    names = {}

    def add(item_id, node):
        name = normalize(node.get_string("name"))
        if name and item_id // 1000000 != 5:
            names.setdefault(name, []).append(item_id)

    for image in ("String/Consume.img", "String/Ins.img"):
        for node in fs.image(image):
            if node.name.isdigit():
                add(int(node.name), node)
    etc = fs.image("String/Etc.img").child("Etc")
    for node in etc or []:
        if node.name.isdigit():
            add(int(node.name), node)
    # Classic World keeps the equips under "ClassicWorld/<category>" (v83: "Eqp/<category>").
    eqp = fs.image("String/Eqp.img")
    equips = eqp.child("ClassicWorld") or eqp.child("Eqp")
    for category in equips or []:
        for node in category:
            if node.name.isdigit():
                add(int(node.name), node)
    for ids in names.values():
        ids.sort()
    return names


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        return 1
    fs = WzFileSystem(sys.argv[1])
    names = item_names(fs)
    shops = {row["shop_npc_id"]: row for row in read_tsv("shops.tsv")}
    kept = {}
    missing = []
    for row in read_tsv("shop_items.tsv"):
        shop = shops.get(row["shop_npc_id"])
        if shop is None or not shop["launch_status"].startswith("available"):
            continue
        name = ALIASES.get(row["item_name"].strip(), row["item_name"].strip())
        ids = names.get(normalize(name))
        if not ids:
            missing.append(f"{row['shop_npc_id']} {row['shop_npc']}: {row['item_name']}")
            continue
        grade_text = row["citizenship_rank_required"].strip().rstrip("+")
        price = int(float(row["price_mesos"] or 0))
        grade = GRADES.get(grade_text, 0)
        copies = [item_id for item_id in ids if item_id in CITIZEN_COPIES]
        item_id = copies[0] if grade > 0 and copies else pick([i for i in ids if i not in CITIZEN_COPIES] or ids,
                                                             gender_of(row["item_name"]))
        kept.setdefault(int(row["shop_npc_id"]), []).append((item_id, price, grade))
    rng = random.Random(7)
    used = set()

    def resource_id():
        while True:
            made = "Resource_" + "".join(rng.choice(string.ascii_lowercase + string.digits) for _ in range(5))
            if made not in used:
                used.add(made)
                return made

    lines = ['[gd_resource type="Resource" script_class="ShopTableData" format=3]', "",
             '[ext_resource type="Script" path="res://server/data/shop_table_data.gd" id="1"]',
             '[ext_resource type="Script" path="res://server/data/shop_item_data.gd" id="2"]', ""]
    shop_refs = {}
    for npc_id in sorted(kept):
        refs = []
        for item_id, price, grade in kept[npc_id]:
            ref = resource_id()
            refs.append(ref)
            lines += [f'[sub_resource type="Resource" id="{ref}"]', 'script = ExtResource("2")',
                      f"item_id = {item_id}", f"price = {price}", f"citizen_grade = {grade}", ""]
        shop_refs[npc_id] = refs
    entries = ", ".join(f"{npc_id}: [{', '.join(f'SubResource(\"{ref}\")' for ref in refs)}]"
                        for npc_id, refs in shop_refs.items())
    source = SOURCE_TEXT.replace('"', '\\"')
    lines += ["[resource]", 'script = ExtResource("1")', f'source = "{source}"',
              f"shops = Dictionary[int, Array]({{{entries}}})", ""]
    with open(OUTPUT, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines))
    item_ids = sorted({item_id for rows in kept.values() for item_id, _, _ in rows})
    with open(ID_LIST, "w", encoding="utf-8") as f:
        f.write(" ".join(map(str, item_ids)) + "\n")
    print(f"{len(kept)} shops, {sum(len(rows) for rows in kept.values())} rows, {len(item_ids)} items; "
          f"{len(missing)} names unresolved")
    for line in missing:
        print("  unresolved:", line)
    return 0


if __name__ == "__main__":
    sys.exit(main())
