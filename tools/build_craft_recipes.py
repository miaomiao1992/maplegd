"""Writes the crafting recipes (Etc/CraftRecipe.img/<profession>/<level>/<idx>; ui-windows.md 84) into
src/server/data/craft_recipes.json: per recipe its key (idx + 1000 × (level + 10 × profession)), profession,
level, index, the cooldown and craft time, the additive (item, count), mesos, ingredients (item, count), the result
(item, count, crafting EXP) and the required profession skill and level.

Run from this tools folder: python -I build_craft_recipes.py <client folder>
"""

import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from wz_converter.wz import WzFileSystem  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
OUTPUT = os.path.join(HERE, "..", "src", "server", "data", "craft_recipes.json")


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        return 1
    fs = WzFileSystem(sys.argv[1])
    image = fs.image("Etc/CraftRecipe.img")
    recipes = []
    for profession_node in image:
        profession = int(profession_node.name)
        for level_node in profession_node.resolve():
            level = int(level_node.name)
            for recipe_node in level_node.resolve():
                index = int(recipe_node.name)
                node = recipe_node.resolve()
                ingredients = node.child("Ingredients")
                results = node.child("Results")
                recipes.append({
                    "key": index + 1000 * (level + 10 * profession),
                    "profession": profession, "level": level, "index": index,
                    "cooldown_sec": node.get_int("CoolTimeSec"), "process_ms": node.get_int("ProcessTimeMS"),
                    "additive": node.get_int("AdditiveItemID"), "additive_count": node.get_int("AdditiveCount"),
                    "meso": node.get_int("Meso"),
                    "ingredients": [[entry.resolve().get_int("item"), entry.resolve().get_int("count")]
                                    for entry in (ingredients.resolve() if ingredients is not None else [])],
                    "result": results.resolve().get_int("item") if results is not None else 0,
                    "result_count": results.resolve().get_int("count", 1) if results is not None else 0,
                    "exp": results.resolve().get_int("exp") if results is not None else 0,
                    "skill": node.get_int("Conditions/SkillCheck/SkillID"),
                    "skill_level": node.get_int("Conditions/SkillCheck/reqSkillLevel"),
                })
    with open(OUTPUT, "w", encoding="utf-8", newline="\n") as f:
        json.dump({"source": "Etc/CraftRecipe.img (tools/build_craft_recipes.py)", "recipes": recipes}, f, indent=1)
        f.write("\n")
    print(f"{len(recipes)} recipes -> {OUTPUT}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
