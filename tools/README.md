# Tools

## wz_converter

Converts client WZ data into typed Godot resources (`.tres` + an atlas `.png` each) inside `../src/assets/`. It
reads both the pre-split `Data.wz` clients (alpha, v12, v40b, …) and the split clients (`Map.wz`,
`Character.wz`, … of v55+), auto-detecting each archive's string key and version.

Requirements: Python 3.11+, `pycryptodome`, `numpy`, `Pillow`.

```bash
python -m wz_converter --client "C:/MapleStory/v12" --physics-client "C:/MapleStory/v83" --maps 104040000 --avatar default
```

Run it from this `tools` folder.

It also reads 64-bit clients such as Classic World, whose `Data` folder nests archives by path
(`Data/Map/Map/Map0/Map0_000.wz`) and keeps pixels in `_Canvas` archives behind `_outlink` / `_inlink` canvases.
Classic World's live skill and mob data is in its `.ms` packs (`Data/Packs/*.ms`), which the converter
mounts over the `.wz` files: a pack image replaces the archive image of the same path. The images a pack's
`pack_ignore.txt` lists (3rd-job skills, 106 mobs) are unreleased and hidden; `--include-unreleased` shows
them. Classic World renumbers its maps (Henesys is 10001000, Henesys Hunting Ground I 10001010).

Convert from the frozen 2026-11-24 data (CW v2.1.0) in `decomp/bin/2026-11-24` (the RE session freezes each Classic World
patch there; `decomp/notes/builds/<date>.md` lists what changed). The live install at
`C:/Nexon/Library/maplestorycw/appdata` changes when Classic World patches, so never convert from it. After switching
to a new build, reconvert everything already converted, so the whole asset root comes from one patch, or, when the
build notes' `datadiff.tsv` shows only a few images changed, just those (2026-10-29: 4 mobs, 6 skill books, 4 items,
map 10001021 and its scene's `town`, the Housing UI and `build_craft_recipes.py`):

```bash
python reconvert_assets.py "C:/MapleStory/classic-world/Data"
```

`--no-ui` after the client folder leaves the UI images alone (2026-11-18: the redrawn windows wait for their layout
rules). The script passes its list to the converter in a file (`python -m wz_converter @list.args`, one argument per
line), since the full list is longer than a Windows command line. The 2026-11-18 switch was a full reconvert without
the UI, then the build notes' new content (`backups/new-content-2026-11-18.args`), `build_craft_recipes.py`,
`build_shop_table.py`, and `importer/import_map_scene.gd` for the new maps and `--force` for the changed ones.
The 2026-11-24 switch was targeted (38 maps, mobs 36 and 44, items 2100010-2100015; pass
`--balloon-font-quality nonantialiased` even then, as the converter rewrites the chat balloons), with the map scenes
edited by hand for the same changes.

A first conversion (or adding content) names what to convert:

```bash
python -m wz_converter --client "C:/MapleStory/classic-world/Data" --asset-root assets_cw --maps 10001000 10001010 --balloon-font-quality nonantialiased --avatar default Weapon:1302000 Weapon:1452002 Weapon:1462001 Weapon:1472000 Weapon:1332000 Weapon:1372000 --bullets 2060000 2061000 2070000 --skill-books 0 100 110 120 130 200 210 220 230 300 310 320 400 410 420 --items 2000000 2000003 2010007 2040402 2040510 2040602 2040702 2041012 2043102 2048000 4000002 4000003 4000004 4000005 4000006 4000007 4000009 4000013 4010000 4010001 4010002 4010003 4010004 4010005 4020001 4020002 4020003 4020004 4020005 4020007 9000000 9000001 9000002 9000003 9000004 9000005 9000006 9000007
```

| option | meaning |
|---|---|
| `--client` | client folder with `Data.wz`, split `*.wz` archives, or a 64-bit `Data` folder |
| `--physics-client` | client to take `Map/Physics.img` from (pre-v55 clients have none) |
| `--maps` | map ids; their tile/object/background sets and mobs/NPCs are converted too (each map with its BGM and its `miniMap` as `minimap`), with the chat balloon styles `npc` and `0` (a new character's) and `Map/MapHelper.img`'s `minimap` markers and `mark` icons as `ui/MapHelper.tres` |
| `--mobs` | extra mob ids to convert (besides the ones the maps place) |
| `--npcs` | extra NPC ids to convert (besides the ones the maps place); NPCs keep their name and `func` role, mobs their name, maps their map and street names |
| `--bullets` | arrow / throwing star item ids (their flight sprites) |
| `--skills` | skill ids (levels, effects, hit animations, balls) |
| `--skill-books` | job skill books (name, icon, skill list) and every skill they list (with names, icons, `req`) |
| `--equips` | equipment ids: the worn look (avatar part, and the weapon's afterimage) and the inventory item (name and description from `String/Eqp.img`, `info` with requirements and stats, icons) |
| `--items` | non-equip item ids (name, info, consumable `spec`, icon and the `iconRaw` drawn on the ground; mesos are 9000000-9000007) |
| `--ui` | declarative UI window images by name (e.g. `StatusBar` for `UI/StatusBar.img`, `Basic`): canvases, animations, fonts, buttons and `vector:` points; also bakes the UI's GDI Arial 9 / 10 / 11 / 11 bold / 12 / 12 bold / 13 / 13 bold / 14 / 14 bold and Tahoma 11 as BMFont files (aliased with `--balloon-font-quality nonantialiased`) |
| `--include-unreleased` | also convert what a `.ms` pack's `pack_ignore.txt` lists (Classic World's 3rd job, unreleased mobs) |
| `--avatar` | `default` (beginner look) and/or `Category:id` items, e.g. `Hair:30030`, `:2000` for the body |
| `--encoding` | 8-bit string encoding: `cp1252` (GMS, default) or `cp949` (KMS) |
| `--sounds` | sounds by name (`Bgm00/FloralLife` = `Sound/Bgm00.img/FloralLife`) as .mp3 / .wav; `--maps` also converts each map's `info/bgm` |
| `--quests` | every quest (`Quest/QuestData`) plus `quest/index.tres` (each NPC's quests, QuestCategory) |
| `--project` | Godot project folder (default `../src`) |
| `--asset-root` | folder inside the project to write to (default `assets`; `assets_v83` for the sync test, `assets_cw` for Classic World) |
| `--balloon-font-quality` | GDI quality chat balloon text is drawn with: `default` (the system setting, as the client), `nonantialiased`, `antialiased`, `cleartype`. Glyphs are taken from Windows GDI like the client's Canvas.dll, so convert on Windows |
| `--texture-map` | write a JSON file mapping each texture's former per-frame PNG path to its atlas page and region (input for `migrate_scene_textures.py`) |

Output layout (`res://assets/…`):

* `physics/physics_constants.tres`
* `map/map/<id>.tres`, plus `map/tile|obj|back/<set>.tres`
* `mob/<id>.tres`, `npc/<id>.tres`
* `character/<category>/<id>.tres`, plus `character/avatar_layers.tres` (zmap/smap)

Textures are packed into sprite sheets: each `.tres` that has images gets one atlas PNG next to it with the same
name (`mob/0100100.tres` → `mob/0100100.png`; a big resource spills over into `_1.png`, `_2.png`…, pages are at
most 4096 px), and each frame is an `AtlasTexture` sub-resource (a region of that page) inside the `.tres`. Frames
keep their exact pixels, with a 1-pixel border repeating each frame's edge so filtered or scaled drawing never
samples a neighbor. This keeps the asset roots at a few thousand files instead of one PNG (plus its `.import`) per
frame, which made the Godot editor slow. Other files: sounds (`sound/`), the UI fonts (`ui/fonts/*.fnt` + `.png`)
and the chat balloon glyphs (`ui/chat_balloon/<style>/glyphs.png`).

Code that needs a frame as a standalone image calls `texture.get_image()` (an `AtlasTexture` returns its region).
A `TextureRect` can't tile an `AtlasTexture`; use `TiledTextureRect` (`UiSceneBuilder.make_tiled_canvas`).

Saved scenes made from the per-frame PNGs (before 2026-10-22) are moved over with
`python migrate_scene_textures.py <texture map json>`, the map written by a converter run with `--texture-map`.

The resource classes are the scripts under `src/*/data/` and `src/core/`. Re-run the converter
after changing them.

### Data index (the editor's Data screen)

Every converter run ends by rebuilding `<asset root>/index/<category>.json` from the `.tres` files already in the asset
root (so it covers everything converted, whatever a run touched) and the server's tables: equips, items, mobs (with
their spawn maps and sounds), NPCs (their maps and quests), reactors, skills, maps (their BGM), music, quests, drops
(`server/data/drop_table_cw.tres`), crafting (`server/data/craft_recipes.json`), hair and faces (with the beauty
coupons of `server/data/beauty_lists.json`) and skins. Rebuild it on its own (a few seconds, no client needed):

```bash
python -m wz_converter.index --asset-root assets_cw
```

The editor's **Data** screen (`src/addons/data_browser`, enabled under Project Settings → Plugins) is a
main-screen tab beside 2D / 3D / Script. It shows each category in YARD's table (vendored in
`addons/data_browser/yard`, MIT), which has a grid, frozen columns, and columns you can resize, sort, filter
(double-click a title) and hide or freeze (right-click a title, or the Columns menu). Above the table, filter buttons
narrow the category by type, job, level, area, color and so on. The search box matches names fuzzily or ids by digits,
and takes `column<op>value` filters (`lv>=30`, `job:archer`, `type=hat`). Selecting a row inspects its resource,
double-clicking opens its scene, and clicking a sound plays it. A drop's right-click menu removes it from the
drop table and lists it in `docs/roadmap/data/drops/removed_drops.tsv`, which `build_drop_table.py` skips. A drop's
chance, counts, `observed` flag or meso values edited in the Inspector are saved and listed in `edited_drops.tsv`,
which the builder applies over the built values. Hidden columns, widths, frozen columns and pressed
filters are kept per project.

`wz_converter/index.py` (`CATEGORIES`) defines the columns, their types (`int`, `float`, `text`, `audio`) and the
filter buttons (`Facet`); the screen shows whatever the files list.

## sync_test

Checks that the Godot movement, camera and mobs match the v83 client exactly. It plays an input script into
the running client while reading the local user's movement state (every 30 ms update) and the screen center
(every frame) from the client's memory. Godot then replays the recording tick for tick with v83's rules
(`ClientRules.Client.V83`) and v83's own map data, and reports the first point where they differ.

Windows only, standard library only. The client runs elevated, so run these from an **administrator**
terminal (reading its memory and sending it keys both need the same elevation).

```bash
python -m wz_converter --client "C:/MapleStory/v83" --asset-root assets_v83 --maps 104040000 --avatar default
python -m sync_test --jump-key shift probe
python -m sync_test record sync_test/scripts/walk_jump.txt recordings/walk_jump.json
python -m sync_test compare recordings/walk_jump.json
```

* `probe` prints every address the recorder uses; check that the positions look right before recording.
* `record` needs the character standing still on the ground in map 100000000 (`--map` for others), with the
  client window in front. It sends the keys with `SendInput`, so don't touch the keyboard meanwhile.
* `compare` runs `res://debug/sync_replay.gd` headless and writes `<recording>.report.txt`.

Scripts are lines of `<ms> press|release <key>`, `<ms> tap <key> [hold ms]` and `<ms> end`, with keys
`left right up down jump`. Ticks the recorder misses (two updates in one client frame) are filled in by trying
every timing for an input change or jump in the gap and keeping the one that reproduces the client.

## convert_all_content.py

```bash
python -I convert_all_content.py "<client folder>" [--dry-run]
```

Converts every item, equip, hair and face the client names and the asset root doesn't have yet, in batches
of 400, retrying a failed batch entry by entry. What to convert comes out of the client itself, so it needs
no inventory files: the character parts are the `Character/<slot>/<id>.img` images and the items are the
numbered children of the `Item/` images, both filtered to the ones `String/Eqp.img` and the `String` item
images name (no name, or "(null)", means it is not content). Pets are left out; `--pets` converts them.

## Server data

**Two of these tables are required after converting the assets**, because they are a straight read of the
client's own data and so are not in the repository (like the assets themselves):

```bash
python -I build_craft_recipes.py <client folder>      # src/server/data/craft_recipes.json
python -I build_recurring_groups.py <client folder>   # src/server/data/recurring_quest_groups.json
```

Without them crafting and the citizenship / crafting recurring quests have no data. The other tables below are
in the repository: they are built from community reference data or kept by hand, not read out of the client.

`python -I build_drop_table.py` rebuilds `src/server/data/drop_table_cw.tres` from the roadmap's drop data
(`docs/roadmap/data/drops/drops.tsv`, `mesos.tsv`), keeping each row's source flags. Rerun it when that data changes.
That drop data is part of the project's unpublished notes, so this script cannot run from a clone: the built
table is in the repository, which is why you do not need to.

`python -I build_shop_table.py <client folder>` rebuilds `src/server/data/shop_table_cw.tres` (the NPC shops'
goods) from the roadmap's NiaMeowDB shop lists (also unpublished; the built table ships), resolving item names to the client's ids, and writes
`shop_item_ids.txt` (every item the shops sell) for converting them with `--items` / `--equips`.

## UI scenes

Converted UI images become editable scenes (like mobs and maps): run

```bash
godot --headless --path ../src --script res://importer/import_ui_scene.gd -- res://assets_cw StatusBar
```

to save `res://ui/cw/StatusBar.tscn` (kept if it exists; `--force` rebuilds it). A window script's `build_extras()`
then adds the nodes the image doesn't have (the inventory's tabs, `ItemSlot`s, scroll bar, mesos text and close
button), saved in the scene too. A name with no converted image, like `NumberDialog`, is built by its script alone.

## export_game.ps1

Exports the client (`build/client/Maple.GD.exe` + `.pck`) and the dedicated server
(`build/server/maplegd_server.x86_64` + `.pck`), then rebuilds and restarts the server's Docker container
(`src/docker`). Run it from PowerShell:

```powershell
.\tools\export_game.ps1                         # client, server and container
.\tools\export_game.ps1 -ClientOnly             # only the client
.\tools\export_game.ps1 -ServerOnly -NoDocker   # only the server export
```

`-Godot <path>` picks another Godot console executable (default: Godot 4.8-beta2 under `%APPDATA%\Godot`).

## extract_dialog_frames.py

Pulls one image per NPC dialog page out of live CW screen recordings, for transcribing NPC scripts
(`docs/dialogue/<npc>.md`, tracked in `docs/todo-dialogue.xlsx`). Record one clip per path through the
conversation, named `<npc>_<path>` (e.g. `606_vip_no.mkv`), into a folder per NPC, then:

```bash
python tools/extract_dialog_frames.py "D:/recordings/cw/606"
```

It writes `pages/<clip>/NN.png` and an `index.txt` of page times next to the clips. It finds the dialog by its
#F3F3F3 text panel, waits for the typed-out text to settle, and ignores the mouse cursor and the game behind the
dialog. Requirements: `ffmpeg` on PATH, `numpy`, `Pillow`. Video compression darkens thin colored text (pure #b blue
reads about (9, 8, 136)), so judge colors from a lossless screenshot when they matter.
