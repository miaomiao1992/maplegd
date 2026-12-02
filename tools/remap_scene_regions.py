"""Remaps AtlasTexture regions of saved scenes after a reconvert repacked UI atlases.

For each region pointing into a changed atlas: when it is a sprite rect of the old atlas (backup), finds the rect of
the new atlas with the same pixels and rewrites the region. Dry run unless --apply.
"""
import re
import sys
from collections import defaultdict
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1] / "src"
# The UI assets to compare against: a backup folder as the first argument, else the newest backups/assets_cw-*.
OLD = (
	Path(sys.argv[1])
	if len(sys.argv) > 1 and not sys.argv[1].startswith("-")
	else sorted((ROOT.parent / "backups").glob("assets_cw-*"))[-1] / "ui"
)
NEW = ROOT / "assets_cw" / "ui"
APPLY = "--apply" in sys.argv
# Scenes re-imported from the new atlases already.
REIMPORTED = {"StatusBar", "Equipment", "UserListWindow", "EffectSettingsWindow", "BuddyGroupPanel"}
RECT = re.compile(r"Rect2\(([-\d.]+), ([-\d.]+), ([-\d.]+), ([-\d.]+)\)")


SUB = re.compile(r'SubResource\("([^"]+)"\)')


def tres_rects(folder):
    """({png name: set of rects}, {(png name, usage label): rect}) over every layout .tres of a folder. A usage
    label is the path of a frame from the layout's dictionaries, the same in both conversions."""
    rects = defaultdict(set)
    labels = {}
    for tres in folder.glob("*.tres"):
        text = tres.read_text(encoding="utf-8")
        ext = dict((i, Path(p).name) for p, i in re.findall(r'path="res://assets_cw/ui/([^"]+\.png)" id="([^"]+)"', text))
        blocks = text.split(chr(10) + "[")
        subs = {}
        root = ""
        for block in blocks:
            if block.startswith("sub_resource"):
                subs[re.search(r'id="([^"]+)"', block).group(1)] = block
            elif block.startswith("resource]"):
                root = block
        atlas_of = {}
        for sub_id, block in subs.items():
            m = re.search(r'atlas = ExtResource\("([^"]+)"\)\nregion = Rect2\(([-\d.]+), ([-\d.]+), ([-\d.]+), ([-\d.]+)\)', block)
            if m and m.group(1) in ext:
                rect = tuple(int(float(v)) for v in m.group(2, 3, 4, 5))
                atlas_of[sub_id] = (ext[m.group(1)], rect)
                rects[ext[m.group(1)]].add(rect)

        def walk(sub_id, label, depth=0):
            if sub_id in atlas_of:
                name, rect = atlas_of[sub_id]
                labels[(name, tres.name + ":" + label)] = rect
                return
            if depth > 6 or sub_id not in subs:
                return
            for index, child in enumerate(SUB.findall(subs[sub_id])):
                walk(child, f"{label}/{index}", depth + 1)

        key, ordinal, stack, seen = "", 0, [], set()
        pattern = r'"((?:[^"\\]|\\.)*)"(:?)|SubResource\("([^"]+)"\)|^(\w+) = |([{}])'
        for token in re.finditer(pattern, root, re.M):
            if token.group(5) == "{":
                stack.append(key)
                key, ordinal = "", 0
            elif token.group(5) == "}":
                key, ordinal = stack.pop(), 0
            elif token.group(4) is not None:
                key, ordinal, stack = "=" + token.group(4), 0, []
            elif token.group(1) is not None:
                if token.group(2):
                    key, ordinal = token.group(1), 0
            else:
                label = "|".join(stack + [key]) + f"#{ordinal}"
                assert label not in seen, (tres.name, label)
                seen.add(label)
                walk(token.group(3), label)
                ordinal += 1
    return rects, labels


changed = [p.name for p in NEW.glob("*.png") if (OLD / p.name).exists() and p.read_bytes() != (OLD / p.name).read_bytes()]
(old_rects, old_labels), (new_rects, new_labels) = tres_rects(OLD), tres_rects(NEW)
by_name = defaultdict(set)
for (png, label), rect in old_labels.items():
    if (png, label) in new_labels:
        by_name[(png, rect)].add(new_labels[(png, label)])
images = {}


def crop(folder, name, rect):
    key = (folder, name)
    if key not in images:
        images[key] = Image.open(folder / name).convert("RGBA")
    x, y, w, h = rect
    return images[key].crop((x, y, x + w, y + h)).tobytes()


new_by_pixels = {}
for name in changed:
    table = defaultdict(list)
    for rect in new_rects[name]:
        table[(rect[2], rect[3], crop(NEW, name, rect))].append(rect)
    new_by_pixels[name] = table

files = [p for p in ROOT.rglob("*.tscn") if "assets_cw" not in p.parts and ".godot" not in p.parts]
files += [p for p in ROOT.rglob("*.tres") if "assets_cw" not in p.parts and ".godot" not in p.parts]
total = defaultdict(int)
for path in files:
    raw = path.read_bytes().decode("utf-8")
    ext = dict((i, n) for n, i in re.findall(r'path="res://assets_cw/ui/([^"/]+\.png)" id="([^"]+)"', raw))
    ext = {i: n for i, n in ext.items() if n in changed}
    if not ext or path.stem in REIMPORTED:
        continue
    counts = defaultdict(int)

    def fix(match):
        name = ext.get(match.group(1))
        if name is None:
            return match.group(0)
        rect = tuple(int(float(v)) for v in match.group(3, 4, 5, 6))
        in_old, in_new = rect in old_rects[name], rect in new_rects[name]
        if not in_old and not in_new:
            # A hand-made crop of a larger sprite: move it with its container.
            holders = [
                r for r in old_rects[name]
                if r[0] <= rect[0] and r[1] <= rect[1] and rect[0] + rect[2] <= r[0] + r[2] and rect[1] + rect[3] <= r[1] + r[3]
            ]
            pixels = crop(OLD, name, rect)
            for holder in holders:
                targets = set(by_name.get((name, holder), set()))
                targets |= set(new_by_pixels[name].get((holder[2], holder[3], crop(OLD, name, holder)), []))
                for target in sorted(targets):
                    moved = (target[0] + rect[0] - holder[0], target[1] + rect[1] - holder[1], rect[2], rect[3])
                    if crop(NEW, name, moved) == pixels:
                        counts["crop moved" if moved != rect else "same"] += 1
                        return f'atlas = ExtResource("{match.group(1)}"){match.group(2)}region = Rect2({moved[0]}, {moved[1]}, {moved[2]}, {moved[3]})'
            for holder in holders:
                targets = by_name.get((name, holder), set())
                if len(targets) == 1:
                    target = next(iter(targets))
                    moved = (target[0] + rect[0] - holder[0], target[1] + rect[1] - holder[1], rect[2], rect[3])
                    counts["crop moved, art changed"] += 1
                    return f'atlas = ExtResource("{match.group(1)}"){match.group(2)}region = Rect2({moved[0]}, {moved[1]}, {moved[2]}, {moved[3]})'
            counts["unknown rect"] += 1
            print("   unknown", path.name, name, rect, "holders", holders)
            return match.group(0)
        if not in_old:
            counts["already new"] += 1
            return match.group(0)
        pixels = crop(OLD, name, rect)
        named = by_name.get((name, rect), set())
        if len(named) == 1:
            target = next(iter(named))
            counts["same" if target == rect else "remapped by name"] += 1
            if target != rect and in_new:
                counts["...of which the old rect is also a new rect"] += 1
            return f'atlas = ExtResource("{match.group(1)}"){match.group(2)}region = Rect2({target[0]}, {target[1]}, {target[2]}, {target[3]})'
        if len(named) > 1:
            same_pixels = {r for r in named if crop(NEW, name, r) == pixels} or named
            target = rect if rect in same_pixels else sorted(same_pixels)[0]
            counts["by name, several"] += 1
            if len({crop(NEW, name, r) for r in named}) > 1:
                print("   names disagree", path.name, name, rect, sorted(named))
            return f'atlas = ExtResource("{match.group(1)}"){match.group(2)}region = Rect2({target[0]}, {target[1]}, {target[2]}, {target[3]})'
        if in_new and crop(NEW, name, rect) == pixels:
            counts["unchanged"] += 1
            return match.group(0)
        found = new_by_pixels[name].get((rect[2], rect[3], pixels), [])
        if not found:
            counts["no match"] += 1
            print("   no match", path.name, name, rect)
            return match.group(0)
        if len(found) > 1:
            counts["several matches"] += 1
        target = sorted(found)[0]
        counts["remapped"] += 1
        return f'atlas = ExtResource("{match.group(1)}"){match.group(2)}region = Rect2({target[0]}, {target[1]}, {target[2]}, {target[3]})'

    fixed = re.sub(
        r'atlas = ExtResource\("([^"]+)"\)(\r?\n)region = Rect2\(([-\d.]+), ([-\d.]+), ([-\d.]+), ([-\d.]+)\)', fix, raw
    )
    if counts:
        print(path.relative_to(ROOT).as_posix(), dict(counts))
    for key, value in counts.items():
        total[key] += value
    if APPLY and fixed != raw:
        path.write_bytes(fixed.encode("utf-8"))
print("changed atlases:", changed)
print("total", dict(total))
