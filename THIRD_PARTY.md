# Third-party code and data

Maple.GD's own code is MIT (`LICENSE`). This page covers everything else it is built on or built from.

## Bundled in this repository

| What | Where | License |
|---|---|---|
| GUT (Godot Unit Testing) 9.7.1, with its bundled Anonymous Pro, Courier Prime and Lobster Two fonts | `src/addons/gut/` | MIT, Butch Wesley |
| GDQuest GDScript Formatter 0.28.0 | `src/addons/GDQuest_GDScript_formatter/` | MIT, GDQuest |
| Discord Rich Presence for Godot | `src/addons/discord_rich_presence/` | MIT, SlayHorizon (Ekonia Online) |
| Compressed Export, Data Browser | `src/addons/compressed_export/`, `src/addons/data_browser/` | Maple.GD's own, MIT |

## Downloaded separately

| What | Where it goes | License |
|---|---|---|
| godot-sqlite 4.9 | `src/addons/godot-sqlite/` (about 300 MB, not in the repository - see the README) | MIT, Piet Bronders & Jeroen De Geeter |
| Godot Engine 4.8 | - | MIT, Juan Linietsky, Ariel Manzur and contributors |

## Reference data the repository contains

Maple.GD ships no MapleStory content, but a few server-side tables are built from community research rather
than from the client, so they are in the repository. They are facts about a game, gathered by other people,
and they deserve the credit:

| Table | Source |
|---|---|
| `src/server/data/drop_table_cw.tres` | Drop lists from NiaMeowDB, rates from OSMLib, with Cosmic's v83 rates for the breakables |
| `src/server/data/shop_table_cw.tres` | NPC shop lists from NiaMeowDB |
| `src/server/data/crates.json` | Nexon's own published crate-rate posts, plus MeowDB's crate simulator |
| `src/server/data/beauty_lists.json` | MeowDB's coupon and Mystery lists |
| `src/server/data/exp_table_cw.tres` | The published Classic World EXP curve |

## Stand-in NPC dialogue

Classic World runs its NPC, quest and portal scripts on its server, so their text is not in the client files.
Where the real lines are unknown, Maple.GD shows a stand-in behind a **[TODO_DIALOG]** tag, taken from older
open-source MapleStory servers:

- **OpenMG v12** - Nexon's own early scripts, translated; the closest match
- **v40b** - Development v40 Beta Edition, OdinMS-based
- **KiniroMS / argonms** - the Kerning City party quest

These are placeholders, not a claim to the text, and every one of them is meant to be replaced by Classic
World's actual lines. `docs/todo-dialogue.md` tracks what is left and how to help.

## What is *not* here

No MapleStory assets of any kind: no sprites, sounds, fonts, map art, `.wz` or `.ms` data, and no converted
output. MapleStory and MapleStory Classic World are Nexon's; this project is not affiliated with Nexon, and
you convert your own copy of the game to play it. See the README.
