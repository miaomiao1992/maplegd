"""Reconverts everything already in an asset root from a (frozen) client folder: the maps, mobs, NPCs, items,
equips, bullets, skill books and UI images it holds now, plus the default avatar and the debug weapons. Use it after
switching to a new frozen build so the whole asset root comes from one patch.

Run from this tools folder: python reconvert_assets.py <client folder> [asset root, default assets_cw]
    [--no-ui] [converter options, e.g. --texture-map map.json]

--no-ui leaves the UI images as they are (for a patch whose UI changes wait for their layout rules).
"""
import subprocess
import sys
import tempfile
from pathlib import Path

PROJECT = Path(__file__).resolve().parent.parent / "src"
AVATAR = ["default", "Weapon:1302000", "Weapon:1452002", "Weapon:1462001", "Weapon:1472000", "Weapon:1332000",
          "Weapon:1372000"]


def ids(folder: Path, prefix: str = "") -> list[int]:
    """The numbers of the ``<prefix><number>.tres`` files in ``folder``."""
    stems = (path.stem.removeprefix(prefix) for path in folder.glob(f"{prefix}*.tres"))
    return sorted(int(stem) for stem in stems if stem.isdigit())


def main() -> int:
    if len(sys.argv) < 2:
        print(__doc__)
        return 1
    client = sys.argv[1]
    named_root = len(sys.argv) > 2 and not sys.argv[2].startswith("--")
    asset_root = sys.argv[2] if named_root else "assets_cw"
    extra = sys.argv[3 if named_root else 2:]
    with_ui = "--no-ui" not in extra
    extra = [option for option in extra if option != "--no-ui"]
    root = PROJECT / asset_root
    items = ids(root / "item")
    books = ids(root / "skill", "book_")
    groups = {
        "--maps": ids(root / "map" / "map"),
        "--mobs": ids(root / "mob"),
        "--npcs": ids(root / "npc"),
        "--morphs": ids(root / "morph"),
        "--bullets": ids(root / "item" / "bullet"),
        "--equips": [item for item in items if item // 1000000 == 1],
        "--items": [item for item in items if item // 1000000 != 1],
        "--skill-books": books,
    }
    # Avatar parts converted without an inventory item (starter clothes, debug weapons): Character/<Folder>/<id>.img,
    # the body and head (folder "base") with no category.
    equips = set(groups["--equips"])
    avatar = list(AVATAR)
    for folder in sorted(path for path in (root / "character").glob("*") if path.is_dir() and path.name != "afterimage"):
        category = "" if folder.name == "base" else folder.name.capitalize()
        avatar += [f"{category}:{item_id}" for item_id in ids(folder) if item_id not in equips]
    args = ["--client", client, "--asset-root", asset_root,
            "--balloon-font-quality", "nonantialiased", "--avatar", *dict.fromkeys(avatar)]
    if with_ui:
        args += ["--ui", *sorted(path.stem for path in (root / "ui").glob("*.tres"))]
    if (root / "quest" / "index.tres").exists():
        args.append("--quests")
    if (root / "map" / "login.tres").exists():
        args.append("--login")
    if any((root / "pet").glob("*.tres")):
        args.append("--pets")
    if (root / "etc" / "cash_shop.tres").exists():
        args.append("--cash-shop")
    # Sounds: each converted sound image whole (Game, UI, Mob, ...), and only the BGMs already present.
    sounds = []
    for folder in sorted(path for path in (root / "sound").glob("*") if path.is_dir()):
        if folder.name.startswith("Bgm"):
            sounds += sorted({f"{folder.name}/{path.stem}" for path in folder.glob("*.*") if path.suffix != ".import"})
        else:
            sounds.append(folder.name)
    if sounds:
        args += ["--sounds", *sounds]
    for option, values in groups.items():
        if values:
            args += [option, *map(str, values)]
    args += extra
    print(", ".join(f"{option[2:]} {len(values)}" for option, values in groups.items()), flush=True)
    # The list is longer than a Windows command line: the converter reads it from a file.
    with tempfile.NamedTemporaryFile("w", suffix=".args", delete=False, encoding="utf-8") as file:
        file.write("\n".join(args))
    try:
        command = [sys.executable, "-m", "wz_converter", f"@{file.name}"]
        return subprocess.run(command, cwd=Path(__file__).resolve().parent).returncode
    finally:
        Path(file.name).unlink()


if __name__ == "__main__":
    sys.exit(main())
