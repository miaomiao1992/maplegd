# Tests

A GUT 9.7.1 suite (`res://addons/gut/`) that pins how the clone behaves and looks today, so the
code-quality refactor (`../docs/code-quality.md`, beside the project folder) can't change either by
accident. About 1,540 tests in 119 scripts, plus about 390 snapshot files; a full run takes about 70 s.

## Running

From the project folder, in Git Bash:

    test/run_tests.sh                                          # everything
    test/run_tests.sh -gdir=res://test/unit/life -ginclude_subdirs
    test/run_tests.sh -gdir=res://test/unit/net,res://test/ui -ginclude_subdirs
    test/run_tests.sh -gselect=test_roll_attack               # scripts whose name has this
    LOG=/tmp/gut.log test/run_tests.sh                         # keep the full log

It prints GUT's run summary (every failing test with its reason, then the totals).

| Exit code | Meaning |
|---|---|
| 0 | all green |
| 1 | failing tests |
| 3 | stuck in the debugger (only with `DEBUG=1`) |
| 4 | a test script didn't parse, GUT reported an error, or nothing ran |
| 124 | timed out (`TIMEOUT`, default 900 s) |

Environment variables: `GODOT` (the executable; defaults to the Godot 4.8-beta1 console build under
`%APPDATA%\Godot\app_userdata\Godots`), `LOG`, `TIMEOUT`, `DEBUG`, `UPDATE_SNAPSHOTS`.

The runner calls GUT's command-line entry point directly:

    Godot_v4.8-beta1_win64_console.exe --headless --path . -s res://addons/gut/gut_cmdln.gd
        -gconfig=res://.gutconfig.json -gexit

You can run that command yourself too. Autoloads (`GameClock`, `ScreenScaler`, ...) work under
GUT's CLI runner, because it loads the tests after the main loop has started, so no runner scene
is needed. In the editor, the GUT panel runs the same `.gutconfig.json`.

### Why it runs without -d

With `-d`, any script error, even a runtime error inside one test, stops at Godot's command-line
`debug>` prompt. That prompt ignores piped commands and breaks again at end of input, so an
unattended run never ends. Without `-d`, GUT fails the test that raised the error and goes on.
`DEBUG=1` adds `-d` back so GDScript warnings show in the log. The runner then stops after 300
debugger breaks and exits with 3.

GUT only warns about a test script that fails to parse: it skips the script and exits 0. The
runner turns that, and an empty run, into exit code 4.

A parse error in any project script that has a `class_name` breaks every test, because all
global classes load together. That happens, for example, when a formatter pass leaves a script
half-edited.

## Layout

| Path | What |
|---|---|
| `fixtures/cw_test.gd` | Base class. Every test script `extends "res://test/fixtures/cw_test.gd"`. It sets `Assets.root = "res://assets_cw"` and the CW client rules, and gives `assert_snapshot()`, `Snapshot` and `ServerHarness`. |
| `fixtures/server_harness.gd` | An in-memory world: channels with no database, seeded `GameServer.random`, server rules pinned, `join()`, `send()`, `step()`, `with_op()` / `first_op()` / `ops()`. |
| `fixtures/snapshot.gd`, `fixtures/snapshots/` | Golden files (see below). |
| `fixtures/user_files_guard.gd`, `pre_run.gd`, `post_run.gd` | GUT hooks that back up the player's settings files before a run and restore them after (see below). |
| `unit/` | Pure logic, no scene tree: `life`, `net`, `core`, `server` (pure modules), `item`, `quest`, `skill`, `physics`, `input`, `avatar`. |
| `integration/field/`, `integration/social/` | Server rules driven through `ServerHarness` by sending client messages. |
| `integration/client/` | The client-side Field (field/field.gd and its client parts) on a real CW map, connected to `ServerHarness` (see below). |
| `ui/` | UI scene smoke tests and visual summaries. |
| `run_tests.sh` | The runner. |

Each area folder may have its own helper script (`life_helpers.gd`, `physics_helpers.gd`,
`packet_cases.gd`, `field_helpers.gd`, `social_helpers.gd`, `ui_helpers.gd`, `ui_fixtures.gd`).

## Conventions

- **Pin today's behavior, not an ideal one.** Where the code looks wrong, the test pins what it
  does and says so in a comment; the bug goes to `../docs/code-quality.md`. When a fix lands, the
  test is flipped in the same change (e.g. pets braking at ledges, B15).
- **Public API only.** The linter rejects private access (`_name`), and the refactor renames
  private functions freely. Renaming or removing a public function, signal or `class_name`
  breaks tests.
- **Deterministic.**
  - Every generator is seeded (`CRand32`, `RandomNumberGenerator`, `ClientRandom.*`), and statics
    a test changes are restored afterwards.
  - Code that still uses the global `randi()` / `randf()` gets `seed()` in `before_each`.
  - Wall-clock fields (the time-of-day clock, `server_time`) are left out of snapshots.
- **No real user data.**
  - Nothing opens `user://local.db`: `LocalConnection.open_login()` and `GameServer.get_local()`
    are never called, and `ServerHarness` runs with no store.
  - Temporary databases and files go under `user://gut_tmp/<area>/` and are deleted afterwards.
  - `GameOptions.config_path` is redirected before any options code runs.
- **The player's settings files are guarded.** `ui/window_placement.gd` (`user://ui_windows.cfg`)
  and `login/title_window.gd` (`user://login.cfg`) write fixed paths when their windows enter the
  tree, and tests can't redirect a constant. `QuestHelper.save_path` can be redirected (B25):
  `UiFixtures.redirect_options()` points it at `user://gut_tmp/ui/quest_helper.cfg`.
  - GUT's pre-run hook backs those files (and `user://options.cfg`) up; the post-run hook restores
    them byte for byte.
  - A run that crashed (or didn't compile) leaves its backup under
    `user://gut_tmp/user_files_backup`. The next run restores it first if the backup is less than
    10 minutes old; otherwise it drops the backup with a warning, since the player may have
    changed their settings since then.
  - Don't play the game while the suite runs: its own saves to those files would be undone.
- **Style.** The GDQuest formatter and linter, tabs, up to 100 columns, US spelling:

      gdscript-formatter.exe test
      gdscript-formatter.exe lint test

## The client Field layer

`integration/client/client_helpers.gd` builds a real `Field` (asset root `res://assets_cw`) on a CW map, connected
through a `LocalConnection` joined to a `ServerHarness` (no database). The `GameClock` autoload is paused and
`step(n)` emits its `ticked` signal, so the client and the server advance in exact 30 ms ticks; map-change fades and
deferred repaints still need `await wait_process_frames(n)`. The connection records every message the client sends
(`sent`, `sent_with_op`), `own_session()` is the client's server session, and Auto Screenshot is off (a level up asks
for one). Area helpers: `people_helpers.gd`, `world_helpers.gd`, `hud_helpers.gd`.

These tests use only what the Field had before its split (its lists, the HUD's windows, the sent messages, the chat
log), and they pass both on HEAD and on the pre-split commit 4719f06. To compare again: `git archive 4719f06` into a
folder, junction `assets_cw` and `addons/godot-sqlite` into it, copy `.godot` (never link it), run
`godot --headless --editor --quit` there once to rebuild its class cache, copy `test/` and `.gutconfig.json` in, and
run `test/run_tests.sh -gdir=res://test/integration/client` in both folders.

Known limits: the client's `ExclusiveGate` (500 ms between requests) and some fades use wall-clock time, so a few
tests wait real time (`ExclusiveGate.clock` can be swapped since B26, but the client tests still use the wall clock);
a remote's drawn position is blended per frame, so tests check its playback position.

## Text inputs (ASCII 32-126, digits for numbers)

By design every text input accepts only printable ASCII (32-126, `TextFilter`), and number inputs only digits, for
typing and pasting (the user's rule, 2026-10-27). `ui/test_input_*.gd` has one test per input: it types real key
events (`ui/typing_helpers.gd`) and pastes (through the clipboard, or headless with the insertion a paste does).
Unlike the rest of the suite these pin the intended rule, not today's behavior: an input that doesn't filter yet
fails, and its failure message names the window, the field and where it's made. Run them with
`test/run_tests.sh -gdir=res://test/ui -gselect=test_input_`.

## Snapshots

`assert_snapshot("area/name", value)` writes `var_to_str(value)` to
`fixtures/snapshots/area/name.txt` on the first run and compares against it afterwards. A failure
shows the first line that differs.

- **A snapshot failure is a behavior or look change.** If it's intended, delete the file, or run
  with `UPDATE_SNAPSHOTS=1`, then run again, and review the diff in git before committing.
- **Line endings.** `fixtures/snapshots/.gitattributes` marks the files `-text`, because some hold
  CRLF from game text and git must not convert them.
- **UI snapshots pin what is visible, not how the tree is built.**
  - What's captured: each visible text, texture, button, edit and color rect, with its rect in
    the window's coordinates, sorted by position. Node names and nesting are left out.
  - Identical textures touching in a row are merged, so a loop of `TextureRect`s and a
    `TiledTextureRect` summarize the same.
  - So moving code-built UI into saved nodes stays green as long as the window looks the same.
  - Clock-driven parts are masked: the quest window's animated icons and the world map's ring.
    So is anything read from the player's own files: the saved login ID.

## Coverage

| Area | Tests | What it pins |
|---|---|---|
| `unit/life` | 231 | Every public `DamageFormulas` function with seeded `CRand32`; exact values were cross-checked against an independent CRand32: a basic swing, Energy Bolt, a touch hit and Invincible. Also `CharacterStats` totals, requirements and data round trip, passives, temporary stats, `CharacterGrowth` (level up, job advance, AP/SP, both HP/MP roll rules), the EXP table, weapon, body and mob attack rules, and the HP / MP regen request timers (`RegenRequests.tick_with`). |
| `unit/net` | 36 | All ~212 `Packet` builders: op, network round trip, no objects, snapshot. A guard test fails when a builder is added or renamed without a case. Also op-constant uniqueness, CW opcode numbers and `MessageCodec`. |
| `unit/core` | 80 | CRand32 sequences and `ClientRandom.reseed`; `TextFormat`; easing; text filter; screen resolutions; TextureCut; sprite and damage-number data; `GameOptions` with a redirected config; CW asset lookups; Sfx volume formulas; Discord art keys. |
| `unit/server` | 92 | `Inventory`, Omok and Match Cards rules, mob debuffs, `ServerRules`, the drop, shop, EXP and script-item tables, `SqliteStore` and `LoginServer` on a temporary database. |
| `unit/physics` | 110 | Player, mob, pet and NPC movement traces on real CW maps (Henesys, Hunting Ground I, steep and forbidFallDown floors): walking, jumping, falling, down-jump, ladders and ropes, slopes, knockback, mob wander, chase and fly, the pet following its owner, a seeded NPC stroll. Also `PhysicalSpace` queries, `Foothold` and `MovePath`. |
| `unit/item`, `quest`, `skill`, `input`, `avatar` | 113 | `EquipSlots`, `ItemData`, crafting, beauty and the cash shop listing; quest start/complete codes for every quest, records, recurring pools and citizenship; a skill table over all converted skills; key maps; ColorMix, Dye and FaceExpression. |
| `integration/field` | 256 | Map entry and transfers; channel change; combat, EXP split, level up and respawns; drops and pickup; damage, death, revive and regen; potions, buffs and cooldowns; inventory, equipment and scrolls; AP and SP; shops, storage, NPC scripts and quests; fame, reports and notices; GM commands; the Kerning party quest; the login server. |
| `integration/social` | 361 | Trades; Omok and Match Cards rooms; player shops; parties and the EXP split; buddies across channels; whispers; MapleChat; mail; housing; pets; the cash shop and crates; crafting starts; beauty; citizenship; megaphones; Aurora and palettes. |
| `integration/client` | 58 | The client Field: entering Henesys; other people entering, moving, chatting and leaving; whispers, own chat, party and trade invites, megaphones, the channel window and a channel change; mobs (lists, control, moves, kills, respawns, the HP gauge), drops (appear, picked up by the real pick-up action, leaving drops' flight), reactors, map changes by portal and `/goto`, clocks, weather and field effects; NPC dialogs through the NPC Chat key, shops, storage, quests from start to rewards, stat / meso / item / AP / SP changes in the HUD, the notice ticker, death and revive. |
| `ui` | 164 | All 81 `ui/cw` scenes load, enter the tree with no errors, free cleanly, and have their empty look pinned. About 20 key windows are filled with fixture data: item, equipment, stat, skill, status bar, tooltips, options, key bindings, NPC dialog, shop, storage, quests, minimap, info windows, dialogs, login windows. Also the fType table (`UiFontTypes`), `UiColors`, the client theme's 13 variations (built vs the saved `ui/cw/theme/theme.tres`) and `UiTheme.apply`, `UiNodeCanvas`'s pooled nodes, and the chat input's typing and Enter.. The text-input tests (45; see "Text inputs"). |

Note: `ServerHarness.join()` sessions are local with no account, so the server treats them as
admins. Tests of player-only behavior set `session.local = false`.

## Not covered, and the change it would need

| What | Why | Change needed |
|---|---|---|
| `life/player.gd`, `mob.gd`, `npc.gd`, `remote_character.gd`, views and gauges; most of `CharacterAttack` (`start`, `shoot`, `cast`, `rush` take Mob nodes) | Need a running `Field` with live nodes | Split the rules out of the nodes into functions that take plain values |
| `field/field.gd` and the `field/*_client.gd` scripts | Need a running `Field` and a connection | Same: a field that can run on a stub connection |
| Final Attack and disease rolls, `Dye.random()` | Global `randi()` / `randf()`; tests `seed()` the global generator where they can. Spawn shuffles, scroll rolls, crate picks, serials, beauty coupons, recurring quests and script-item pools use `server.random` (ac2dff2); `MobDebuffs.apply` takes a generator (d0e0758) and is tested with one | Pass `GameServer.random` (or another injected generator) through (B19) |
| Fame per day, report limit, shop buy-back day, cash shop cooldowns and expiry, pet and storage timers, Aurora, quest time windows (`server_quests.gd` context), Water of Life | Read `Time.get_unix_time_from_system()` directly. Crafting, house likes, mail dates and recurring quest periods use `GameServer.get_unix_time()` / `server.now_ms` since ac2dff2 and are tested | Read `GameServer.get_unix_time()` (B20) |
| `ServerRules.load_file()` | Reads once behind a private flag the harness has already set | A public reset, or a parse function that takes a path |
| `login/login_stage.tscn`, `ui/hud.gd` | `_ready()` calls `LocalConnection.open_login()` (the real `user://local.db`); the HUD restores and saves window placement | A connection that can be injected; configurable paths for `WindowPlacement.CONFIG_PATH` and `TitleWindow.SETTINGS_PATH` (like `GameOptions.config_path`) |
| Offline buddy requests, re-login with a saved character | Need a store; the harness has none | A `ServerHarness` variant with a temporary `SqliteStore` |
| Avatars' looks | Drawn with `_draw`; only their rect and class are pinned | None (pin with screenshots if needed) |
| Swimming and flying characters, conveyor footholds | No CW map has water or `force` footholds | None |
| `GameOptions.apply_display`, `Sfx.play`, `Bgm`, `ScreenScaler`, `GameClock` | Return early headless, or are audio and nodes | None |
| Trade, mailbox, MapleChat, player shop, minigame, beauty and housing windows | Only the generic load-and-look test, no filled state | Add filled-state tests |

## Suspected bugs pinned as they are

These are logged in `../docs/code-quality.md`. Each test pins today's behavior and must be flipped
when the fix lands.

- `server/inventory.gd`: Sort uses `sort_custom`, which isn't stable, so equal item ids come out in
  any order.
- `server/server_trades.gd`: a character with a pending invite isn't busy and can get more invites.
- `server/server_mini_rooms.gd`: the `room.in_game` check in `_enter` can't be reached.
- `GameServer._next_character_id` is static and shared across servers, so character ids depend
  on test order. Snapshots replace ids with `<P0>`, `<P1>`... or leave them out.
- Cash Shop commodities with `termEnd` 2026102808 expire on 2026-10-28, so tests use items with no
  sale window.

Already resolved, with the tests flipped to match: pets now stop at ledges while braking (B15,
4beaf04); the server ends buffs at their end time and ignores the client-run `/help`, `/find` and
`/trade` (20116d6); messages with objects are refused in every build and all-zero `CRand32`
seeds are refused (B8, B13; a0a0354). A mob that can't turn always attacking facing left is intended CW behavior
(only noFlip templates can't turn; B14).
