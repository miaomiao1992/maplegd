"""Builds src/server/data/crates.json: each Mystery Fashion Crate's items (decomp/spec/login-and-channels.md
"The Cash Shop window" 7: CW's server sends the lists) with Nexon's published rates, the names resolved to item ids
from the client's String/Eqp.img. Sources (2026-10-20): nexon.com/src/general-post/46331 (Mystery Fashion
Crate), 45538 (Founder's) and 45659 (Aurora); the Halloween crate's from MeowDB's crate simulator (2026-10-29). Run from tools/: python crate_lists.py ../decomp/bin/2026-10-21
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from wz_converter.wz import WzFileSystem  # noqa: E402

CRATES = {
    5222000: """Starred Hunting Hat	2.00
Black Blazer	1.00
Blue Frill Blouse	2.00
Blue Bell Dress	2.00
Black Suit Pants	1.00
Frameless Glasses	1.00
Gentleman's Mustache	1.00
Black Dress Shoes	2.50
Cute Mouse Ears	1.00
Superstar Hoodie	1.00
Black "Hit Me" Shirt	1.50
Black Classic Sneakers	2.50
Green Camping Hat	3.00
Green Camping Shirt	3.00
Green Camping Shorts	3.00
Camping Boots	3.00
Ragged Top	1.00
Torn-up Jeans	1.00
Crusader T-Shirt	2.50
Black Cardigan Set	2.50
Heart Balloon	1.00
Puffy Brown Hat	2.50
Orange Hooded Vest	2.50
Plastic Slingshot	2.00
White Beanie	2.50
White Casual Suit	2.50
Faded Bell-Bottom Jeans	2.50
Washed Jeans	2.50
Race Ace Cap	1.00
Race Ace Suit	2.50
Race Queen Uniform	2.50
Race Queen Boots	2.50
Detective Hat	2.50
Premium Trenchcoat	2.50
Wild Pants	2.50
Brown Dress Shoes	2.50
Beige Checkered Hat	2.50
Kitty Camping Hat	2.50
Brown Casual Look	2.50
Orange Hard-Rimmed Glasses	1.00
Michael Wings	1.00
Silver Earrings	1.00
Stylish Pink Cotton Cap	1.00
Cherry Layered T	2.50
Buddy Overall Jeans (Blue)	2.00
Buddy Overall Jeans (Red)	2.00
Denim Wrinkled Skirt	2.50
Green Overall	2.00
Velcro High Tops	2.50
Toy Rifle	1.00""",
    5222001: """Angel Halo	1.00
Toga	1.00
Baby Angel Wings	1.00
Angel Wand	1.00
Cherub's Bow	1.00
Blue Cap	2.00
Orange Baseball Jacket	2.50
Rainbow Knit	2.50
Ripped Jeans	2.50
Orange Toy Hammer	1.00
Blue Bucket Hat	2.50
Tourist T	2.50
White Jeans	2.50
Black Sunglasses	1.00
Cat Hat	2.50
Cat Suit	2.50
Gold Kitty Slippers	2.50
Kitty Chat Ring	2.50
Meshcap	2.50
Pink Allstar	2.50
Jean Shorts	2.50
Beret	2.50
Red Sailor Shirt	2.50
Red Sailor Skirt	2.50
Black Enamel Shoes	2.50
Patissier Hat	3.00
Patissier Uniform	3.00
Yellow Spatula	1.00
Bunny Ears	1.00
Bunny Earmuffs	1.00
Orange Mushroom Balloon	1.00
Blue Watch	2.50
Red Trainer Jacket	2.50
Red Trainer Pants	2.50
Yellow Rainbow Sneaks	2.50
Dollish Pink	1.00
Purple Dorothy Dress	2.50
Sailor Hat	2.00
Sailor Outfit	2.00
White Ribboned Sailor Dress	2.00
Slime T-Shirt	1.00
Slime Slippers	1.00
Slime Earrings	1.00
Reggae Hat	2.50
Orange Hooded Shirt	2.50
White Hooded Vest	2.50
Butterfly Skirt	2.50
Beetle Long Sleeve	2.50
Lined Hip-Hop Pants	2.50
White Label Ring	1.00""",
    5222100: """White Choco Bunny	1.50
Splash Choco Boy	2.50
Splash Choco Girl	2.50
Cacao Bear Shoes	2.50
Chocolate Ribbon	2.50
Soft Chocolate Fondue Scepter	1.50
Choco Candy Cookie	2.00
Black Cat Beanie	5.00
Sky Blue Cat Beanie	5.00
Orange Cat Beanie	5.00
Heart Sunglasses	5.00
Red Check Rider	5.00
Violet Dot Jeans	5.00
Pink Bunny Sweater	5.00
Hearts Tights	5.00
Pink Elephant Slippers	5.00
Loose Fit Sweater	4.50
Stocking Shorts	4.50
Detective Glass	2.00
Blank Eye Patch	2.00
Heartbreaker Lips	2.00
Starlight Heart Scepter	2.00
Ink-and-Wash Thought Bubble Ring	5.75
Ink-and-Wash Painting Name Tag Ring	5.75
Chocolate Label Ring	5.75
Chocolate Chat Ring	5.75""",
    # The Halloween Mystery Fashion Crate (on sale from 2026-10-28; Nexon's published rates as MeowDB's crate
    # simulator lists them, meowdb.com/msclassic/fashion-crate-sim?crate=halloween, 2026-10-29).
    5222002: """Battle Scar	1.00
Cat Soul	1.00
Count Dracula Cape	1.00
Demon Goblin	1.00
Devil Wings	1.00
Evil Skull	1.00
Gargoyle Wings	1.00
Skull Patch	1.00
Witch's Broomstick	1.00
Black Bandage	2.00
Black Coat of Death	2.00
Blue Chinese Undead Costume	2.00
Blue Chinese Undead Hat	2.00
Brown Bandage	2.00
Coffin of Gloom	2.00
Dark Devil Hat	2.00
Devil Horns	2.00
Devilish Horns	2.00
Ghost Suit	2.00
Glowing Pumpkin Basket	2.00
Hat of Death	2.00
Iljimae Mask	2.00
Maple-Stein Face	2.00
Maple-Stein Head	2.00
Mummy Hat	2.00
Mummy Mask	2.00
Mummy Suit	2.00
Prisoner Pants	2.00
Prisoner Top	2.00
Pumpkin Hat	2.00
Pumpkin Headgear	2.00
Pumpkin Suit	2.00
Ragged Gomushin	2.00
Skull Gloves	2.00
Skull T-Shirt	2.00
Stealth Suit	2.00
Tiger Mask	2.00
White Bandage	2.00
Witch Clothes	2.00
Witch Hat	2.00
Grey Skull Overall	2.50
Red Skull Overall	2.50
Black Leather Boots	3.00
Black Shoes of Death	3.00
Bone Buckled Slacks	3.00
Dark Enamel Suit	3.00
Dark Suit	3.00
Ghost Costume	3.00
Scream Mask	3.00
Skull Beanie	3.00""",
}


def main() -> int:
    wz = WzFileSystem(Path(sys.argv[1]), "cp1252", False)
    names: dict[str, list[int]] = {}
    root = wz.image("String/Eqp.img").child("ClassicWorld").resolve()
    for folder in root:
        for entry in folder.resolve():
            if entry.name.isdigit():
                names.setdefault(entry.resolve().get_string("name").lower(), []).append(int(entry.name))
    out = {}
    missing = []
    for crate, text in CRATES.items():
        items = []
        for line in text.splitlines():
            item_name, rate = line.split("\t")
            # Matched ignoring case (the client spells "Torn-Up Jeans"); the lowest (classic) id when the name has more
            # than one (White Jeans, Cat Hat, Sailor Outfit, White Label Ring).
            cash = sorted(names.get(item_name.lower(), []))
            if not cash:
                missing.append((crate, item_name))
                continue
            item_id = cash[0]
            digit = item_id // 1000 % 10
            gender = 0 if digit in (0, 5) else 1 if digit in (1, 6) else 2
            items.append({"item_id": item_id, "name": item_name, "rate": float(rate), "gender": gender,
                          "all_ids": cash})
        out[str(crate)] = items
    target = Path(__file__).parent.parent / "src/server/data/crates.json"
    target.write_text(json.dumps(out, indent=1), encoding="utf-8", newline="\n")
    print("missing:", missing)
    for crate, items in out.items():
        print(crate, len(items), [i["item_id"] for i in items if len(i["all_ids"]) > 1])
    return 0


if __name__ == "__main__":
    sys.exit(main())
