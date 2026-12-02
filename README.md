# Maple.GD

A from-scratch reimplementation of **MapleStory Classic World** in Godot 4 - client and server,
multiplayer, with worlds and channels - built to behave like the real thing down to the pixel wherever that
can be checked.

> **Maple.GD ships no MapleStory content.** No sprites, no sounds, no fonts, no game data. You must convert those
> from your own Classic World installation before you can play. This repository is source code only.

[**Screenshots**](SCREENSHOTS.md)

---

## What works today

| Area | Where it stands |
|---|---|
| Maps | All 310 live maps, with portals, field types, reactors, minimaps and BGM |
| Movement, combat, mobs | Done, matched against client recordings tick for tick; all 117 live mobs |
| Character | Stats, AP/SP, 2nd job advancement, death, emotes, chairs, morphs |
| Skills | All 15 live skill books; most skills complete |
| Items | Every obtainable item, inventory, equipment, drops |
| NPCs and quests | Every live scripted NPC and quest runs - many with stand-in text (see below) |
| Party and PQs | Parties, Kerning City PQ |
| Social and economy | Chat, whispers, buddies, MapleChat, trade, Free Market, player shops, Mailbox, mini-games, fame |
| Classic World systems | Citizenship, crafting, housing, breakables, Beauty Album, Cash Shop (Maple Points) |
| UI | Status bar and every main window, screenshot-diffed against the live client |
| Server | Headless dedicated server, Postgres or SQLite, worlds and channels, GM accounts |

Two honest caveats:

- **NPC dialogue is often a stand-in.** Classic World runs its scripts server-side, so their text is not in
  the client files and cannot be converted. 174 lines across 54 scripts currently show a red
  **[TODO_DIALOG]** tag. [Replacing them](docs/todo-dialogue.md) is the easiest way to contribute.
- **Deliberate differences** from Classic World are listed in [docs/intentional-differences.md](docs/intentional-differences.md);
  places where Maple.GD tries to match and doesn't yet are in [docs/known-differences.md](docs/known-differences.md).
  Anything else that differs is a bug worth reporting.

## Running it

You need:

- **Godot 4.8** (the engine version the project is built against)
- **Python 3.11+** with `pycryptodome`, `numpy` and `Pillow`, for the asset converter
- **godot-sqlite 4.9** - download the release into `src/addons/godot-sqlite/` ([releases](https://github.com/2shady4u/godot-sqlite/releases)); about 300 MB, which is why it is not in the repository
- **Your own Classic World installation** - as of writing v2.1.0, as the source of every asset

Then follow **[docs/getting-started.md](docs/getting-started.md)**: convert the assets, rebuild the two
client-derived server tables, open `src/` in Godot and play. Run from the editor in a detached window and the game starts its own
server in-process, so there is nothing else to set up.

If anything is missing, the game says so on its first screen instead of failing silently.

## Hosting a server

**[docs/running-a-server.md](docs/running-a-server.md)** covers the three ways to run one, from the
in-process server to PostgreSQL and the headless server in Docker, with worlds and channels, `client.cfg`,
GM accounts and backups. [docs/building.md](docs/building.md) covers the exports.

It is a hobby server, and the trade-offs are stated rather than hidden: the protocol is plaintext UDP,
passwords are stored as a single salted SHA-256, there is no anti-cheat or security of any kind, and an unknown account name creates
an account when `--auto-register` is on. Read
[docs/intentional-differences.md](docs/intentional-differences.md) §4 before putting one on the internet.

## Documentation

| | |
|---|---|
| [SCREENSHOTS.md](SCREENSHOTS.md) | What it looks like |
| [getting-started.md](docs/getting-started.md) | Clone to playing |
| [converting-assets.md](docs/converting-assets.md) | Turning your Classic World installation into game data |
| [running-a-server.md](docs/running-a-server.md) | Hosting, settings, and what to know before going public |
| [building.md](docs/building.md) | The client and server exports |
| [architecture.md](docs/architecture.md) | How the code fits together |
| [intentional-differences.md](docs/intentional-differences.md) | Where Maple.GD departs from Classic World on purpose |
| [known-differences.md](docs/known-differences.md) | Where it does not match yet |
| [todo-dialogue.md](docs/todo-dialogue.md) | The missing NPC lines, and how to fill them in |

## Contributing

[CONTRIBUTING.md](CONTRIBUTING.md) covers the house style, the test suite and what makes a change easy to
accept. The two things most wanted: **Classic World's real NPC dialogue**, and **accuracy reports** - a
(pixel perfect, not anti-aliased) screenshot or recording of the live client next to Maple.GD doing it differently.

## Licenses

Maple.GD's own code is [MIT](LICENSE). Bundled third-party code, the community data behind some server
tables, and the stand-in dialogue sources are credited in [THIRD_PARTY.md](THIRD_PARTY.md).

## Disclaimer

Maple.GD is an unaffiliated fan project. It is not endorsed by, sponsored by or associated with Nexon.
MapleStory and MapleStory Classic World are Nexon's trademarks, and all game content belongs to Nexon. This
project distributes none of it: it is an independent reimplementation of the game's behavior, and you supply
your own legitimate copy of the game for the content it needs.
