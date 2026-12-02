# Architecture

One Godot project is both halves of the game. Which half runs depends on the scene that starts:
`login/login_stage.tscn` for the client, `net/server_main.tscn` for the dedicated server. Running from the
editor starts the client, which then runs a server inside itself.

That single-project shape is deliberate: the rules the two halves must agree on are written once, in
classes both of them load.

## The folders

| Folder | What lives there |
|---|---|
| `core/` | Shared rules and small services: the game clock, assets, chat types, options, client rules, Discord presence, the asset check |
| `net/` | The transport and the message catalogue — `packet.gd` for the operations, `net/packets/<Feature>Packets.gd` for each feature's codes and builders |
| `login/` | The login stage: title, world and channel select, character select and creation |
| `field/` | A running map on the client: the view, drops, portals, reactors, the Cash Shop client, the player's own field logic |
| `life/` | Characters, mobs and NPCs as they behave in a field — movement, attacks, damage, state |
| `physics/` | The client's movement model, rebuilt from the real one: footholds, ladders, slopes, environment modifiers |
| `item/`, `quest/`, `skill/` | Rules shared by both halves for inventory and items, quests, and skills |
| `avatar/` | Drawing a character from body, head, face, hair and equipment |
| `ui/` | Every window, as scenes plus their scripts; `ui/cw/` holds the generated scenes and the theme |
| `maps/` | The map scenes (`maps/cw/`) and tile sets, which win over the converted map data |
| `mobs/`, `npcs/` | Converted mob and NPC scenes |
| `server/` | The authoritative server: worlds, channels, fields, storage, and the NPC/quest/portal scripts |
| `importer/` | Editor-side tools that turn converted images into scenes |
| `input/` | Key bindings and controller support |
| `debug/` | Development tools: the replay harness, render diffs, the warnings check |
| `test/` | The GUT suite and its snapshot fixtures |

## The server is authoritative

The server owns the truth. The client sends intent — "I am moving here", "I am attacking with this skill"
— and the server decides what happened, then tells every client that can see it. Damage, drops, item
moves, quest progress and meso counts are all server-side.

The client still simulates: it moves your character immediately and plays the animation, because waiting a
round trip would feel wrong, and the real client does the same. Where the two disagree, the server wins.

A server process runs one or more **worlds**; each world runs its **channels**; each channel runs the
**fields** that have players in them. Characters, parties, buddy lists and houses belong to a world;
accounts and Maple Points are shared across them.

## Shared rules, not duplicated rules

Anything both halves must agree on — damage formulas, item stacking, quest checks, login result codes,
what an avatar looks like — lives in a class both load (`core/`, `item/`, `quest/`, `skill/`,
`physics/`). The client never reaches into the server's own classes. Two implementations of one rule is
the bug this layout exists to prevent.

## Assets and scenes

`Assets` (`core/assets.gd`) loads converted resources by path under an asset root, with a cache that is
evicted per field — Classic World streams per map the same way.

Maps are the exception to "data drives everything": every live map has a hand-checked **scene** in
`maps/cw/`, and the scene wins over the converted data. The importer builds those scenes from converted
images; after a reconversion they are re-imported with `--force`.

UI is nodes too: windows are scenes of Labels, TextureRects and LineEdits, styled through a generated
theme. Nothing is drawn with `_draw()`.

## Messages

`net/packet.gd` holds the operations; each feature's codes and builders live in
`net/packets/<Feature>Packets.gd`. The wire format is Maple.GD's own — it does not follow Classic World's
numbering and cannot talk to a real MapleStory client or server. What matters for accuracy is *what* is
sent and when, not the opcode it travels under.

## Storage

`server/storage/` abstracts the database behind one schema (`store_schema.gd`), with SQLite and PostgreSQL
backends and scripts to copy between them. A character is a `characters` row plus rows in the tables keyed
by `character_id`; an account is an `accounts` row plus its own tables.

## Where accuracy comes from

Behavior is reconstructed from the real client and checked against it, not guessed:

- **Recorded sessions** of the real client replayed through Maple.GD's movement and camera, tick for tick
  (`debug/sync_replay.gd`).
- **Screenshot diffs** of UI windows against captures of the live game, compared pixel by pixel.
- **The client's own data**, converted rather than re-entered.

Comments in the code cite where a rule came from. Some cite `decomp/spec/*.md`, which are private
reverse-engineering notes that are not published — read those as "taken from the client itself". You never
need them to work on the code; see [CONTRIBUTING.md](../CONTRIBUTING.md).

## Where to start reading

- A map and what happens on it: `field/field.gd`
- Your character: `life/` and `physics/`
- The server's side of a channel: `server/`
- What a window looks like: a scene in `ui/cw/` and its script in `ui/`
