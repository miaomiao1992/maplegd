"""Writes the recurring quest pools (Quest/RecurringQuestGroup.img: the citizenship dailies / weeklies and the
crafting weekly) into src/server/data/recurring_quest_groups.json: per group its type ("daily" / "weekly"),
the quest-ex record and key the server writes the offered quest into (qrID, qrKey), how many it offers (selectCount),
the quest list and the "doNotRepeat" ids (the first greetings).

Run from this tools folder: python -I build_recurring_groups.py <client folder>
"""

import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from wz_converter.wz import WzFileSystem  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
OUTPUT = os.path.join(HERE, "..", "src", "server", "data", "recurring_quest_groups.json")


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        return 1
    fs = WzFileSystem(sys.argv[1])
    image = fs.image("Quest/RecurringQuestGroup.img")
    groups = []
    for name, node in image.children.items():
        def value(key, default=None):
            child = node.children.get(key)
            return child.value if child is not None else default

        def ids(key):
            child = node.children.get(key)
            return [int(entry.value) for entry in child.children.values()] if child is not None else []

        groups.append({"group": int(name), "info": value("info", ""), "type": value("type", ""),
                       "qr_id": int(value("qrID", 0)), "qr_key": value("qrKey", ""),
                       "select_count": int(value("selectCount", 1)), "list": ids("list"),
                       "do_not_repeat": ids("doNotRepeat")})
    with open(OUTPUT, "w", encoding="utf-8", newline="\n") as f:
        json.dump({"source": "Quest/RecurringQuestGroup.img (tools/build_recurring_groups.py)", "groups": groups},
                  f, indent=1)
        f.write("\n")
    print(f"{len(groups)} groups -> {OUTPUT}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
