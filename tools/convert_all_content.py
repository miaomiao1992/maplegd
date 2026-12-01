"""Converts every valid CW item, equip, hair and face not yet in the asset root, in batches.

    python convert_all_content.py "C:/Users/user/Development/maplestory-clone/decomp/bin/2026-11-18" [--dry-run]

Run from tools/. The lists are docs/roadmap/data/cw/character_items.tsv (equips, hairs, faces) and items_all.tsv (every
other item); an entry with no name or "(null)" as its name is invalid and left out. Equips go through --equips (the
inventory item and the worn look), hairs and faces through --avatar "Hair:<id>" / "Face:<id>", the rest through
--items. Each batch is one converter run (the index is rebuilt after every run).
"""

import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ASSETS = ROOT / "src" / "assets_cw"
DATA = ROOT / "docs" / "roadmap" / "data" / "cw"
BATCH = 400
AVATAR_SLOTS = {"Hair", "Face"}


def ids(folder: Path) -> set[int]:
    if not folder.is_dir():
        return set()
    return {int(p.stem) for p in folder.glob("*.tres") if p.stem.isdigit()}


def valid(name: str) -> bool:
    name = name.strip()
    return bool(name) and name != "(null)"


def main() -> int:
    client = sys.argv[1]
    dry = "--dry-run" in sys.argv
    items = ids(ASSETS / "item")
    parts: set[int] = set()
    for folder in (ASSETS / "character").iterdir():
        if folder.is_dir():
            parts |= ids(folder)
    equips: list[int] = []
    avatar: list[str] = []
    for line in (DATA / "character_items.tsv").read_text(encoding="utf-8").splitlines()[1:]:
        cells = line.split("\t")
        if len(cells) < 3 or not cells[1].isdigit() or not valid(cells[2]):
            continue
        slot, item_id = cells[0], int(cells[1])
        if slot in AVATAR_SLOTS:
            if item_id not in parts:
                avatar.append(f"{slot}:{item_id}")
        elif item_id not in items:
            equips.append(item_id)
    others: list[int] = []
    for line in (DATA / "items_all.tsv").read_text(encoding="utf-8").splitlines()[1:]:
        cells = line.split("\t")
        if len(cells) < 3 or not cells[0].isdigit() or not valid(cells[2]):
            continue
        item_id = int(cells[0])
        # The package placeholders 9100000-9109999 aren't items to show.
        if item_id not in items and not 9100000 <= item_id < 9110000:
            others.append(item_id)
    print(f"to convert: {len(equips)} equips, {len(avatar)} hairs / faces, {len(others)} items")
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
