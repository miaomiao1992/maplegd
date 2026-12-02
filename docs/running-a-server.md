# Running a server

Maple.GD's server is a headless build of the same project the client runs. It is authoritative: movement,
combat, inventory and quests are all decided server-side, and the client is a view onto it.

Three ways to run one, in order of effort:

| | What it is | For |
|---|---|---|
| **In-process** | Run the project from the editor and it starts a server inside the game | Playing alone, developing |
| **Exported server** | The "Linux Server" export, run directly | A LAN game, a small box |
| **Docker** | PostgreSQL plus the server, in containers | Anything you want to keep |

The in-process one needs nothing: open `src/` in Godot and play. The rest of this page is the other two.

## What a server needs

- The **converted assets** ([converting-assets.md](converting-assets.md)). A server with no maps, mobs or
  items cannot run, and says so and stops.
- A **database**: a SQLite file (the default) or PostgreSQL.
- **UDP 8484** reachable by the players.

## Docker

`src/docker/` holds a compose file that runs PostgreSQL 18 and the server together. `src/docker/README.md`
is the operational detail; the shape of it:

1. Copy `src/docker/.env.example` to `.env` and set a password.
2. Export the "Linux Server" preset into `build/server/` ([building.md](building.md)).
3. `docker compose up -d --build` from `src/docker/`.

The database listens on `127.0.0.1:5432` only, so nothing but that machine can reach it. The game server
publishes UDP 8484.

## Settings

`src/server_rules.cfg` is read once when a server starts, so a change needs a restart:

- `[worlds] enabled` - which worlds run, in the order the world select shows them (80 Windia, 81 Zenith).
  Each world has its own characters, parties, buddy lists and houses; accounts and Maple Points are shared.
  Removing a world hides it; its characters stay in the database.
- `[worlds] channels` - channels per world, when not the defaults (Windia 40, Zenith 10).
- `[hp_mp] randomize` - whether HP/MP gains roll their ranges, as Classic World does, or always take the
  maximum.

Command-line options are documented at the top of `src/net/server_main.gd`: `--port`, `--db`,
`--channels`, `--auto-register`, `--rules`, `--stop-file`. The `MAPLE_DATABASE_URL` environment variable
beats `--db`, so a container's password stays out of its command line.

## Players connecting

An exported client reads `client.cfg` beside the executable:

```ini
[server]
address="your.host.or.ip:8484"
```

It is written with `127.0.0.1:8484` on the first run. `--server=host:port` on the command line wins over
the file. For another machine on your network, put this machine's address there and let UDP 8484 through
the firewall.

## Accounts and admins

- With `--auto-register`, logging in with an unknown name creates the account. Without it, accounts have to
  exist already.
- `gm` and `beta` are columns on the `accounts` table; set them in the database. A GM account gets the dev
  tools and 15 character slots per world.
- Characters live in `characters` plus the tables keyed by `character_id`. Edit a character only while it
  is offline, or the next save overwrites you. `src/server/storage/store_schema.gd` is the full schema.

## Before you publish your own server

This is a hobby server, and it is built like one. None of this is hidden, but none of it is fixed either:

- **The protocol is plaintext UDP.** Account names and passwords cross the network unencrypted. Anyone on
  the path can read them.
- **Passwords are stored as a single salted SHA-256.** Fast to brute-force by modern standards. Tell your
  players not to reuse a password they care about.
- **There is no anti-cheat or security of any kind.** The server is authoritative, which stops the obvious things, but a modified
  client is not detected.
- **`--auto-register` means anyone who can reach the port can make an account.** Fine for friends, not a
  moderation system.
- **Back up the database.** `pg_dump` on a schedule; nothing in the clone does it for you.

For a small friends server on a LAN or behind a VPN, this is all fine. For a public one, know what you are
signing up for and apply your own changes.
