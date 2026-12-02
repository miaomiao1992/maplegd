"""Converts every item, equip, skin, hair and face the client has that the asset root doesn't, in batches.

    python -I convert_all_content.py "<your Classic World Data folder>" [--dry-run]

Run from this tools folder. What to convert is read out of the client itself, so this works from a fresh
clone with nothing but a Classic World installation: the character parts are the images under
``Character/<slot>/<id>.img`` (plus the skins at the root of ``Character/``) and the items are the numbered
children of the ``Item/`` images, named ones only: ``String/Eqp.img`` and the ``String`` item images decide
that, and an entry with no name, or "(null)" as its name, is not content. Skins carry no name and are taken
as they come.

Equips go through ``--equips`` (the inventory item and the worn look), hairs, faces and skins through
``--avatar`` ("Hair:<id>", "Face:<id>", ":<id>" for a skin's body and head), the rest through ``--items``.
Pets are left out: ``--pets`` converts them.
Each batch is one converter run, and a batch that fails is retried one entry at a time so a single broken
image doesn't take the rest with it.
"""

import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from wz_converter.wz.archive import WzFileSystem  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
ASSETS = ROOT / "src" / "assets_cw"
BATCH = 400
# Character folders that are not a wearable part.
NOT_PARTS = {"Afterimage"}
# Slots converted as avatar parts rather than inventory equipment.
AVATAR_SLOTS = {"Hair", "Face"}
# Item images that hold tables, not items.
NOT_ITEMS = ("ItemOption.img", "ItemSellPriceStandard.img", "MaplePoint.img")
# Package placeholders, not items to show.
PACKAGES = range(9100000, 9110000)


def ids(folder: Path) -> set[int]:
    """The numbered resources already converted into [param folder]."""
    if not folder.is_dir():
        return set()
    return {int(p.stem) for p in folder.glob("*.tres") if p.stem.isdigit()}


def valid(name: str | None) -> bool:
    return bool(name) and name.strip() not in ("", "(null)")


def _names(file_system: WzFileSystem, path: str, depth: int) -> dict[int, str]:
    """id -> name from a String image whose numbered entries sit [param depth] levels down."""
    found: dict[int, str] = {}

    def walk(node, level: int) -> None:
        for child in node:
            if level < depth:
                walk(child, level + 1)
            elif child.name.isdigit():
                found[int(child.name)] = child.get_string("name")

    archive = file_system.archive_for(path)
    walk(archive.image(path), 0)
    archive.release(path)
    return found


def client_content(client: str) -> tuple[list[str], list[int], list[int]]:
    """What the client has to offer: avatar entries ("Hair:30000"), equip ids and other item ids."""
    file_system = WzFileSystem(client, include_unreleased=False)
    equip_names: dict[int, str] = _names(file_system, "String/Eqp.img", 2)
    item_names: dict[int, str] = {}
    for path, depth in (("String/Consume.img", 0), ("String/Ins.img", 0), ("String/Cash.img", 0),
                        ("String/Etc.img", 1)):
        item_names.update(_names(file_system, path, depth))

    avatar: list[str] = []
    equips: list[int] = []
    for path in file_system.image_paths("Character/"):
        if "/_Canvas/" in path or not path.endswith(".img"):
            continue
        # Skins sit at the root of Character/ as a body (2000+) and a head (12000+), in no slot folder and
        # with no String name: they convert as the nameless category, "--avatar :2000".
        if path.count("/") == 1:
            stem: str = path.rsplit("/", 1)[1][:-4]
            if stem.isdigit():
                avatar.append(":%d" % int(stem))
            continue
        if path.count("/") != 2:
            continue
        slot: str = path.split("/")[1]
        stem: str = path.rsplit("/", 1)[1][:-4]
        if slot in NOT_PARTS or not stem.isdigit():
            continue
        part_id = int(stem)
        if not valid(equip_names.get(part_id)):
            continue
        if slot in AVATAR_SLOTS:
            avatar.append(f"{slot}:{part_id}")
        else:
            equips.append(part_id)

    items: list[int] = []
    for path in file_system.image_paths("Item/"):
        if "/_Canvas/" in path or not path.endswith(".img") or path.endswith(NOT_ITEMS):
            continue
        if path.split("/")[1] == "Pet":
            continue  # --pets converts these.
        archive = file_system.archive_for(path)
        for child in archive.image(path):
            if child.name.isdigit() and valid(item_names.get(int(child.name))):
                items.append(int(child.name))
        archive.release(path)
    return sorted(set(avatar)), sorted(set(equips)), sorted(set(items))


def main() -> int:
    if len(sys.argv) < 2:
        print(__doc__)
        return 2
    client = sys.argv[1]
    dry = "--dry-run" in sys.argv

    print("reading the client...", flush=True)
    all_avatar, all_equips, all_items = client_content(client)
    print(f"the client has {len(all_avatar)} avatar parts, {len(all_equips)} equips, {len(all_items)} items")

    converted_items = ids(ASSETS / "item")
    converted_parts: set[int] = set()
    character = ASSETS / "character"
    if character.is_dir():
        for folder in character.iterdir():
            if folder.is_dir():
                converted_parts |= ids(folder)
    avatar = [entry for entry in all_avatar if int(entry.split(":")[1]) not in converted_parts]
    equips = [item_id for item_id in all_equips if item_id not in converted_items]
    others = [item_id for item_id in all_items if item_id not in converted_items and item_id not in PACKAGES]

    print(f"to convert: {len(equips)} equips, {len(avatar)} avatar parts, {len(others)} items")
    jobs: list[list[str]] = []
    for start in range(0, len(equips), BATCH):
        jobs.append(["--equips", *map(str, equips[start:start + BATCH])])
    for start in range(0, len(avatar), BATCH):
        jobs.append(["--avatar", *avatar[start:start + BATCH]])
    for start in range(0, len(others), BATCH):
        jobs.append(["--items", *map(str, others[start:start + BATCH])])
    broken: list[str] = []
    for number, job in enumerate(jobs, 1):
        print(f"batch {number}/{len(jobs)}: {job[0]} {len(job) - 1}", flush=True)
        if dry:
            continue
        ok, tail = run(client, job)
        print("   ", tail, flush=True)
        if ok:
            continue
        # A broken entry (e.g. an icon linking to a missing canvas) fails the whole run: retry one by one and skip it.
        print(f"    batch {number} failed; retrying its entries one by one", flush=True)
        for entry in job[1:]:
            entry_ok, entry_tail = run(client, [job[0], entry])
            if not entry_ok:
                broken.append(f"{entry}: {entry_tail}")
                print(f"    skipped {entry}: {entry_tail}", flush=True)
    if broken:
        print(f"{len(broken)} broken entries skipped:", *broken, sep="\n  ")
    return 0


def run(client: str, job: list[str]) -> tuple[bool, str]:
    args = [sys.executable, "-m", "wz_converter", "--client", client, "--asset-root", "assets_cw",
            "--balloon-font-quality", "nonantialiased", *job]
    result = subprocess.run(args, cwd=Path(__file__).parent, capture_output=True, text=True, encoding="utf-8",
                            errors="replace")
    lines = (result.stdout + result.stderr).strip().splitlines()
    return result.returncode == 0, " | ".join(lines[-1:] if result.returncode else lines[-3:])


if __name__ == "__main__":
    sys.exit(main())
