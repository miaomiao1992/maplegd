# Converting the assets

Maple.GD ships no MapleStory content. Every sprite, sound, font and map image comes out of **your own
Classic World installation**, converted into Godot resources by `tools/wz_converter`. Nothing in this
repository can be played until you have done this once.

## What you need

- **Python 3.11 or newer**, with `pycryptodome`, `numpy` and `Pillow`:
  `pip install pycryptodome numpy Pillow`
- **Windows**, for a full conversion. The UI fonts are baked by asking Windows GDI to draw the same glyphs
  the client asks it for, so the text matches pixel for pixel. Everything else converts anywhere.
- **A Classic World installation.** The converter reads the `Data` folder of a 64-bit client, which nests
  its archives by path (`Data/Map/Map/Map0/Map0_000.wz`) and keeps the live content in `.ms` packs under
  `Data/Packs/`. On a default install that folder is under
  `C:/Nexon/Library/maplestorycw/appdata`.
- **Disk space:** the converted assets are about 420 MB.

> Copy the `Data` folder somewhere before converting, and convert from the copy. Classic World patches
> itself, and a patch arriving halfway through gives you an asset set from two different versions.

## Which version

This repository's committed map scenes, tilesets and server tables were made from **Classic World v2.1.0**
(the 2026-11-24 data). A newer patch usually still works, but where Nexon changed a map, the scene in
`src/maps/` and the images your client holds can disagree — a tile in the wrong place, a missing object. If
you hit that, it is worth saying so in an issue: it tells everyone that the repository needs a refresh.

## Running the converter

From the `tools/` folder. The converter takes what to convert as options; `--asset-root assets_cw` is the
folder the game reads, and `--balloon-font-quality nonantialiased` matches Classic World's aliased text.

```bash
python -m wz_converter --client "<your Data folder>" --asset-root assets_cw \
    --balloon-font-quality nonantialiased \
    --login --quests --pets --pet-behavior --cash-shop --avatar default \
    --ui $(cat ui_images.txt) \
    --npcs $(cat npc_ids.txt) --mobs $(cat mob_ids.txt) \
    --maps <map ids> --skill-books 0 100 110 120 130 200 210 220 230 300 310 320 400 410 420
```

In PowerShell the UI list is `--ui (Get-Content ui_images.txt)`.

What the options do is listed in [tools/README.md](../tools/README.md); the ones that matter most:

| Option | What it brings in |
|---|---|
| `--maps` | The maps, **and** their tile and object sets, backgrounds, BGM, minimaps, and every mob and NPC they place |
| `--npcs`, `--mobs` | Extra NPCs and mobs beyond the ones the maps place — quest mobs, summons, the scripted NPCs. `tools/npc_ids.txt` and `tools/mob_ids.txt` list the ones the clone's own scenes and scripts expect |
| `--login` | The login screen, the world and channel select, character creation |
| `--ui` | The UI window images you **name**: `--ui` on its own converts nothing. `tools/ui_images.txt` lists the 54 the clone needs. It also bakes the UI fonts, and any `--ui` run re-bakes all of them, so always pass `--balloon-font-quality nonantialiased` with it |
| `--skill-books` | A job's skill book and every skill in it, with names, icons and effects |
| `--items`, `--equips` | Inventory items, and equipment with its worn look |
| `--avatar` | Character parts: `default` is a new character's, `Hair:<id>` / `Face:<id>` add others |
| `--quests`, `--pets`, `--cash-shop` | The quest data, pets and pet equipment, the Cash Shop catalog |
| `--include-unreleased` | Also converts what the packs' `pack_ignore.txt` hides — third-job skills and 106 unreleased mobs. Not needed to play |

The map ids the repository expects are the file names in `src/maps/cw/` (340 scenes). On a shell that can
list them:

```bash
ls ../src/maps/cw/*.tscn | xargs -n1 basename | sed 's/\.tscn$//'
```

Converting all of them in one run makes a very long command line; the converter also accepts a file of
arguments, one per line, as `python -m wz_converter @list.args`.

## The two server tables

Two tables are read straight out of the client's data, so they are not in the repository either. Rebuild
them after converting:

```bash
python -I build_craft_recipes.py "<your Data folder>"
python -I build_recurring_groups.py "<your Data folder>"
```

Without them, crafting and the recurring citizenship and crafting quests have no data. The game says so on
startup if you forget.

## Importing

A conversion writes `.png` and `.tres` files; Godot still has to **import** the images into its own texture
format before anything can load them. Open `src/` in the editor once and let it finish, or run:

```bash
godot --headless --path src --import
```

Do this after every conversion that added or changed images. Skipping it gives "No loader found for
resource" on startup, which is the game telling you this step is missing.

## The tile textures

The tile sets in `src/maps/tilesets/` are in the repository; the padded tile textures they point at are
converted data and are not. After importing, write them:

```bash
godot --headless --path src --script res://importer/import_map_scene.gd -- res://assets_cw --tile-textures
```

Without them a map fails to load with "Cannot open file … /tile_map/….res". The command writes only
what is missing.

## Keeping it in step

- `python reconvert_assets.py "<your Data folder>"` reconverts **everything already in the asset root** from
  one client folder. Use it after switching to a newer Classic World build, so the whole asset set comes
  from one patch rather than a mixture.
- After a reconvert, re-import the map scenes with `importer/import_map_scene.gd --force` for any map whose
  images changed.
- `--no-ui` leaves the UI images and fonts alone, which is much faster when only content changed.

## Everything else

The command above brings in the maps, the UI, the skills, whichever items you named and the default
character's look. To sweep up the long tail — every item, every piece of equipment, and every skin, hair
and face the client has — run:

```bash
python -I convert_all_content.py "<your Data folder>"
```

It reads the client to find them (the images under `Character/<slot>/`, the skins at the root of
`Character/`, and the numbered entries in the `Item/` images, keeping only the ones the `String` images
give a real name), skips whatever the asset root
already holds, and converts the rest in batches. A batch that fails is retried one entry at a time, so a
single broken image doesn't stop the run. Pets are not included: `--pets` converts those.

On a fresh asset root this is thousands of entries and takes a long time. It is also re-runnable: run it
again after a Classic World patch and it converts only what is new.
