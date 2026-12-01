"""Points saved scenes and resources (maps, mobs, NPCs, tile sets, UI scenes) made before the converter packed
textures into atlases at the atlas regions instead of the per-frame PNGs, keeping everything else in them as it is.

Each `[ext_resource type="Texture2D" path="<old png>"]` becomes an embedded AtlasTexture sub-resource (the region
of the atlas page the converter's --texture-map lists for that PNG), and its uses switch to it.

Run from this tools folder: python migrate_scene_textures.py <texture map json> [files or folders, default: the
project's maps, mobs, npcs, tilesets, ui and debug folders]
"""
import json
import re
import sys
from pathlib import Path

PROJECT = Path(__file__).resolve().parent.parent / "src"
DEFAULT_FOLDERS = ("maps", "mobs", "npcs", "tilesets", "ui", "debug")
EXT_LINE = re.compile(r'^\[ext_resource type="Texture2D"(?: uid="[^"]*")? path="([^"]+)" id="([^"]+)"\]$')
HEADER = re.compile(r'^\[gd_(scene|resource) .*?load_steps=(\d+)')


def migrate(path: Path, texture_map: dict) -> int:
    text = path.read_text(encoding="utf-8")
    lines = text.split("\n")
    replaced: dict[str, tuple[str, list]] = {}
    kept = []
    for line in lines:
        match = EXT_LINE.match(line)
        if match and match.group(1) in texture_map:
            replaced[match.group(2)] = texture_map[match.group(1)]
            continue
        kept.append(line)
    if not replaced:
        return 0
    pages: dict[str, str] = {}
    page_lines = []
    sub_lines = []
    for old_id, (page, (x, y, width, height)) in replaced.items():
        if page not in pages:
            pages[page] = f"atlas_{len(pages) + 1}"
            page_lines.append(f'[ext_resource type="Texture2D" path="{page}" id="{pages[page]}"]')
        sub_lines += [f'[sub_resource type="AtlasTexture" id="AtlasTexture_{old_id}"]',
                      f'atlas = ExtResource("{pages[page]}")',
                      f"region = Rect2({x}, {y}, {width}, {height})", ""]
    # The new ext_resources go after the last remaining one, the sub-resources before the first section that
    # isn't an ext_resource.
    last_ext = max((index for index, line in enumerate(kept) if line.startswith("[ext_resource")), default=0)
    kept[last_ext + 1:last_ext + 1] = page_lines
    first_section = next(index for index, line in enumerate(kept)
                         if line.startswith("[") and not line.startswith(("[ext_resource", "[gd_")))
    kept[first_section:first_section] = sub_lines
    result = "\n".join(kept)
    for old_id in replaced:
        result = result.replace(f'ExtResource("{old_id}")', f'SubResource("AtlasTexture_{old_id}")')
    header = HEADER.match(result)
    if header:
        steps = int(header.group(2)) + len(pages)
        result = result.replace(f"load_steps={header.group(2)}", f"load_steps={steps}", 1)
    path.write_bytes(result.encode("utf-8"))
    return len(replaced)


def main() -> int:
    if len(sys.argv) < 2:
        print(__doc__)
        return 1
    texture_map = json.loads(Path(sys.argv[1]).read_text(encoding="utf-8"))
    targets = [Path(arg) for arg in sys.argv[2:]] or [PROJECT / folder for folder in DEFAULT_FOLDERS]
    files = []
    for target in targets:
        files += [target] if target.is_file() else sorted([*target.rglob("*.tscn"), *target.rglob("*.tres")])
    total = 0
    for file in files:
        count = migrate(file, texture_map)
        if count:
            print(f"{file.relative_to(PROJECT) if file.is_relative_to(PROJECT) else file}: {count} textures")
            total += count
    print(f"migrated {total} textures")
    return 0


if __name__ == "__main__":
    sys.exit(main())
