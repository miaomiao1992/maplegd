# Hosting the clone

PostgreSQL and the headless game server run in Docker; players run the exported Windows client.

| Piece | Where |
|---|---|
| Database | `db` service, `postgres:18-alpine`, data in the `maplegd_db-data` volume |
| Game server | `server` service, the "Linux Server" export in `../../build/server`, UDP 8484 |
| Client | the "Windows Client" export in `../../build/client` (`Maple.GD.exe`, `Maple.GD.pck`, the SQLite DLL) |

## First time

1. Copy `.env.example` to `.env` and pick a password (`.env` stays out of git).
2. Export both presets (below).
3. From this folder: `docker compose up -d --build`.

### A deployment made before the Maple.GD rename

The rename changed the compose project (`maplestory` -> `maplegd`), so compose no longer sees the old
containers or the old `maplestory_db-data` volume, and the database default changed to `maplegd`. Nothing is
deleted, but an existing deployment has to say which it means. The simplest way to keep the characters you
already have:

```
POSTGRES_DB=maplestory in .env, then: docker compose -p maplestory up -d --build
```

That keeps the old project name and database. To move to the new names instead, dump and restore:

```
docker compose -p maplestory exec db pg_dump -U maple maplestory > dump.sql
docker compose up -d db
docker compose exec -T db psql -U maple maplegd < dump.sql
```

Then `docker volume rm maplestory_db-data` once the new one is known good.

## After changing the game

Export again, then rebuild the server image (the client folder is ready as it is):

```
G=<the Godot 4.8-beta1 console exe>
"$G" --headless --path .. --export-release "Linux Server" ../../build/server/maplegd_server.x86_64
"$G" --headless --path .. --export-release "Windows Client" ../../build/client/Maple.GD.exe
docker compose up -d --build server
```

Each export takes about 4 minutes (the converted assets are about 420 MB).

## Day to day

| What | How |
|---|---|
| Start / stop | `docker compose up -d` / `docker compose stop` (the server saves everyone first) |
| Server log | `docker compose logs -f server` |
| Rules | `../server_rules.cfg` is read at start: `docker compose restart server` after editing it |
| Worlds | `[worlds] enabled=[80, 81]` in `../server_rules.cfg` adds Zenith (81) next to Windia (80); restart the server |
| Admin, beta | set `gm` / `beta` to true in the `accounts` table |
| Accounts | logging in with a new name makes the account (`--auto-register`) |
| `/shutdown` in game | saves and ends the server; Docker starts it again (stop it with `docker compose stop server`) |

## HeidiSQL

Host `127.0.0.1`, port `5432`, user, password and database from `.env`. Only this computer can reach the port.
A character is its `characters` row (stats, mesos, map, look, storage mesos and slots, key preset) plus its rows in
the tables keyed by `character_id`: `inventory_items` (tab, slot; negative slots are worn), `inventory_slots`,
`storage_items`, `character_skills`, `character_sp`, `character_profession_exp`, `quests` (progress and/or
`completed_at`), `quest_ex`, `key_bindings` (preset -1 is the controller), `quick_slots`, `saved_locations`,
`buddies`, `buddy_requests`, `buddy_groups`, `blacklist`, `mail` and `buy_back`. An account is its `accounts` row
(gm, beta, Maple Points) plus `account_last_selected`, `cash_locker` and `cash_bought`. The full list is
server/storage/store_schema.gd.

The jsonb columns (an item's own stats in `data`, houses, reports, and `extra` for keys no column holds yet) use
`@float`, `@array`, `@dict` and `@native` wrappers to keep the Godot types (server/storage/json_value.gd). Edit a
character only while it is offline, or the next save overwrites the change. An older database (one `data` column
per account and character) is moved into the tables when the server starts.

## The client

`client.cfg` beside `Maple.GD.exe` holds the server address (`127.0.0.1:8484` by default; written on the first
run). For another computer on the network, put this computer's address there and allow UDP 8484 through the
firewall. `--server=host:port` on the command line wins over the file. Run from the editor, the game keeps its
in-process server.

## Moving the old SQLite characters

```
"$G" --headless --path .. --script res://server/storage/copy_to_postgres.gd -- <file.db> postgres://user:password@127.0.0.1:5432/maplegd
```

The target must have no accounts or characters yet; ids are kept.

## Copying the Docker data to the editor's local server

```
"$G" --headless --path .. --script res://server/storage/copy_to_sqlite.gd -- postgres://user:password@127.0.0.1:5432/maplegd user://local_from_docker.db
```

It copies into a new SQLite file (it refuses one with accounts or characters); then replace `local.db` in the
project's user data folder (`%APPDATA%/Godot/app_userdata/Maple.GD`) with it while the game isn't running.

## Known issue

Godot 4.8-beta1's Linux export template aborts while shutting down, so after saving, the server ends itself at
once instead of running the engine's teardown (server_main.gd `_end_process`).
