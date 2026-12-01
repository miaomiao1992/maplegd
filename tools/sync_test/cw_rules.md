# Recording with Classic World rules (Kaentake `cw_rules`)

Live Classic World can't be recorded, so the replay tests keep recording the v83 client. Kaentake
(`C:\Users\user\Development\Programs\kaentake`, `src/cwrules.cpp`) has an optional mode that patches the v83
rules CW changed. Recordings made with it are tagged `"client": "gms-v83-cw"` and `debug/sync_replay.gd` replays
them under `ClientRules.Client.CLASSIC_WORLD`, so they test the clone's CW code paths. They test the clone against
**our reading of the CW decomp** (`decomp/spec/`), not against CW itself: where the spec is wrong, the patch and
the clone are wrong together.

A v83 branch in the clone can go once a CW-rules recording that exercises it passes. None has been removed yet.

## Setup

`config.ini` in the client folder (`C:\Users\user\Games\MapleStory\v83`), `[config]` section:

| Key | Default | Effect |
|---|---|---|
| `cw_rules` | 0 | 1 applies the patches below at startup. A patch whose original bytes aren't found is skipped with a message box. |
| `fast_climb` | 1 | the climb-speed patch in `addies.cpp` (3 → 8 px a tick). Always off with `cw_rules=1`; set 0 for plain v83 recordings too. |
| `dpi_aware` | 1 | the client declares itself DPI-aware at startup, so Windows draws it at its real pixel size instead of stretching it by the display scale (a DPI override on Kaentake.exe's properties doesn't reach MapleStory.exe, a separate process). 0 restores the stretching. |
| `run_as_admin` | 1 | 0 starts the client unelevated (`__COMPAT_LAYER=RunAsInvoker` overrides MapleStory.exe's requireAdministrator manifest), so the recorder needs no admin either. Kaentake.exe itself no longer demands elevation; with 1 it asks for it as before. Untested: whether the v83 client runs fully without admin. |

Kaentake.exe and Kaentake.dll built with the mode: `kaentake\build-cw\Release\` (copy both into the client folder).
Kaentake titles the client window "Kaentake", which is now the recorder's `--window` default (it was
"MapleStory").

Checked 2026-10-27: `probe` against the installed build lists all nine rules and reads walk speed 1.2 at Speed 100.

The recorder (`python -m sync_test probe`) prints which CW rules the running client has. It reads them from the
patched code bytes (`v83.py` `CW_RULES`) and refuses to record when only some are on. Recordings now also hold the
shoe walk speed per tick (`walk_speed`: 1.0 at Speed 100 in v83, 1.2 with the CW rules); the replay uses it, and
older recordings without it keep the default 1.0. No memory offset the recorder reads moved.

## Rules

Confidence: **high** = a byte-level change whose CW value the spec states plainly; **medium** = a code cave
reproducing the clone's CW logic, checked only by reading the compiled code (the client was not run).

| Rule (clone branch) | v83 site | Patch | Confidence |
|---|---|---|---|
| Walk speed +20: walkSpeed = (speed + 20) / 100 (`movement_attributes.gd`; the replay used v83's 1.0) | `0x94D3D9` (all shoe branches; shoe at CUser +0x2B64, walkSpeed +0x24, the CVecCtrl's +0x1A8 points at it) | Detours hook: after the original, walkSpeed = (round(shoe +0x6C × 100) + 20) × 0.01. v83 still clamps the speed to 80–140 (CW 30–140), so speeds below 80 (Slow) differ. | high |
| Ladder reach ±20 (`physical_space.gd:255`) | `0xA45B28`: `sub [ebp+8],0Ah` / `add [ebp+10h],0Ah` | both immediates 10 → 20 | high |
| Climb step × walkSpeed (`player_movement_controller.gd:274`) | `0x9CC6F9`: `fmul [3.0]` | call to a cave: × 3.0, then × shoe walkSpeed (getter 0x6724FC) | medium |
| Down-jump floor test (`player_movement_controller.gd:296-311`) | `0x94C67F`, `0x94C690`, `0x94C6B0`, `0x94C62C` | cave: refuse with a knockback pending (+0x188); the first floor counts only if it isn't the current foothold and is ≥ 5 px from the feet, otherwise the second search; second window feet+300..900 (was 600) with no 5 px test; cantThrough ignored (`je` → `jmp`). Not added: CW's forbidFallDown refusal (v83 doesn't load the flag). | medium |
| Fall-start foothold (`movement_controller.gd:804`, `:884`) | `0x9B36BC` (candidate loop), `0x9B3B6E` | cave: skip the fall-start foothold (+0x118) and its prev/next neighbors unless the neighbor is a vertical wall; v83's after-the-pick check `je` → `jmp` | medium |
| Milliseconds → seconds by ÷1000.0 (`movement_controller.gd:305`) | `0x9B1A75`, `0x9B1BBF` (Update), `0x9B2808` (CalcWalk), `0x9B2CB9` (CalcFloat), `0x9B3CBA` (CollisionDetectFloat), `0x68B149` (CMovePath blend) | `fmul [0.001]` → `fdiv [1000.0]` (same length, constant 0xAF0E18). Left multiplying, as the clone does: the mob knockback (0x9BC2D8, 0x9BC5F5), the NPC push (0x9C1E66) and 0x9B2D21 (not an elapsed time). | high (for the sites matched to the clone's `to_seconds` calls) |
| Projectile slope cap in floating point (`mob_attacks.gd:477`) | `0x66DD55`–`0x66DDFF` | jump to a cave calling `BulletAim` (C, SSE2 doubles): slope rise/run in floats, capped drop = sign × 0.6 × run kept fractional, length and end point as the clone | medium |
| Touch knockback while climbing up (`body_attack.gd:150`) | `0x94B567` | `je` → `jmp` (the ladder test that passes 0x7FFFFFFF, "no knockback") | high |
| Attack speed floor 0 (`weapon_attack.gd:272`) | `0x765066` | replaced: clamp to 0..10. CW clamps 0..12 but frames use at most 10, so the frame lengths match; untested by the current character (needs speed < 2). | high |

### Not patched

| Rule (clone branch) | Why |
|---|---|
| Idle jumper decisions and jumper edge stop (`mob_movement_controller.gd:273`, `:541`) | needs CW's CanJumpToward / CanDropDown probes, the mob's home position and a mob drop-through ported into v83's jumper AI (0x9BCF48); a larger job. Until then CW-rules recordings should use walking or flying mobs only (in the existing recordings: 100100, 2300100, 3000000, 5130101, 6130100, 7130100, 7130101), never jumpers (1210102, 4230102, 9300003, 9400203). |
| "No floor below" landing rule (`movement_controller.gd:798`) | only matters once an object is below every foothold; needs a space query inside the candidate loop. |
| Down-jump with Down held on a ladder (`player_movement_controller.gd:90`) | no patch needed: v83's key handler (0x94F2ED) already sends Jump with Down held only to the down-jump (0x94C4F8), which refuses off a foothold, as CW does. The clone's v83 branch there (a ladder jump) doesn't match that reading; a rope recording with Down + Jump would settle it, after which the branch can go. |
| Mob damage spread 1.2 + 0.2u (`damage_formulas.gd:320`) | `sync_replay.gd` doesn't replay damage, so the branch isn't replay-tested and can go now without a recording. |
| Weapon action tables (`weapon_attack.gd` CLIENT_ACTIONS, PRONE_ACTIONS, choices) | client data and action numbering, not rules: the patched client still uses v83's. CW-rules replays look actions up in the v83 tables (`_replay_character_attacks`). |

The `ClientRules` class comment still lists afterDelay / per-attack cooltime / hit-timer rules, but no
`ClientRules` branch is left for them (they run CW's logic unconditionally).

## Getting to the start

Every script starts with `start_floor <floor>`, and `record` refuses to start (saying where the character is and
how to get to the right floor) when it's elsewhere; `python -m sync_test where` names the current floor. All the
scripts below start anywhere on **the ground** (drop down to the bottom of Perion) except `perion_v83.txt`, which
starts on the upper wavy floor: from the ground, `python -m sync_test play sync_test/scripts/go_upper_floor.txt`
climbs there without recording. Floors are listed in `floors.py`. `--map` now defaults to Perion (102000000).

## Coverage (2026-10-27)

**Removed 2026-10-27** (the CW logic now runs unconditionally), each covered by a passing CW-rules recording:
`movement_controller.gd` `to_seconds` (÷1000, every recording), the fall-start foothold checks (`perion_cw_downjumps`),
`physical_space.gd` ladder reach (`ladder_reach_cw`), `player_movement_controller.gd` climb step and `_can_down_jump`
(`perion_cw_ropes`, `perion_cw_downjumps`), `body_attack.gd` `get_knockback` (lost its `climbing` parameter;
`touch_climbing_cw`), `mob_attacks.gd` projectile slope (`attack_drake_rope_cw`). The unit tests for them now test
the CW rule only. Effect on the v83 replays: only `knockback2_v83` changed (`mobs` DIVERGED: a Wraith's AI path
depends on v83's ×0.001 rounding; with it put back it matches again). The walk speed has no clone branch (the replay
takes the recorded value).

Not covered: `movement_controller.gd:798` (no floor below, not patched), `player_movement_controller.gd:90` (Down +
Jump on a ladder; v83 already behaves like CW, no recording of it yet), `mob_movement_controller.gd:273` / `:541`
(jumper AI, not patched), `weapon_attack.gd:272` (patched, but needs attack speed below 2), `damage_formulas.gd:320`
(not replayed), the action tables (data).

## Recordings so far

| Recording | Result |
|---|---|
| `perion_cw_ropes1.json` (2026-10-27) | IDENTICAL (1922 ticks, camera). Made while the recorder still pressed Alt, which no longer jumps: no jumps, the first rope grabbed from the ground, the second leg missed. Kept as a walking/climbing test. |
| `perion_cw_ropes.json` (2026-10-27) | IDENTICAL (617 ticks, 7842 frames): three jump grabs, climbing, a ladder jump, two down-jumps (upper floor → platform → ground). |
| `perion_cw_downjumps.json` (2026-10-27) | IDENTICAL (3934 ticks, 49480 frames): 20 down-jumps from the platform at y 1665, pressed across the whole 510 ms movement-packet cycle. One take-off fell on a movement-path snap tick (hop speed rounded to −136), which the replay's down-jump detection missed; fixed in `_find_down_jump_presses` (v83 reports unchanged). |
| `ladder_reach_cw1.json` (2026-10-27) | IDENTICAL (12160 ticks): a first try whose `walk_to` overshot (the slide is ~17 px at 150 px/s) and left the character hanging on the rope; kept as data. |
| `ladder_reach_cw.json` (2026-10-27) | IDENTICAL (897 ticks, 11269 frames) with `step_to` (new: stops within 2 px). The 15 px grabs (ground both sides, in the air) happen and 25 px ones don't; replayed under the v83 rules it diverges at the first 15 px grab, so it covers `physical_space.gd:255`. |
| `touch_climbing_cw1.json` (2026-10-27) | positions and speeds IDENTICAL for all 9167 ticks; all 9 mob touches match (3 by extra body rects); the two knock-offs from the rope were the aggroed Tauromacis's attacks (the user saw them), not touches. The character died in round 3: from then on the move actions differ (the replay doesn't model death). No touch while moving up yet, so the climbing-knockback branch isn't covered. |
| `touch_climbing_cw2.json` (2026-10-27) | DIVERGED at tick 436: four unaggroed Tauromacis touched the character during the recorder's mob scan (318 missed ticks), and the replay can't place a knockback that starts inside such a gap (the v83 chase recordings fail the same way). Kept as data. |
| `touch_climbing_cw.json` (2026-10-27) | movement, camera, mobs, mob playback and chunks IDENTICAL (1461 ticks); 6 touches match (5 by extra body rects). Two touches while climbing up (shown y −4) knock the character off the rope on the next tick, the CW rule, so it covers `body_attack.gd:150`. Only 3 ticks of alert vs stand pose right after the 322-tick scan gap differ. The mobs are never attacked: an aggroed Tauromacis uses its attacks, which is what hit and killed the character in `touch_climbing_cw1`. |
| `attack_red_drake_cw.json` (2026-10-27) | movement, camera, mob playback, mob attacks (32 attacks, 2 projectile hits) and character attacks IDENTICAL. But no shot is steeper than 0.39, below the 0.6 cap, so the projectile-aim branch isn't covered (the v83 rules give the same result). Mob AI and one of 43 chunks DIVERGED, also under the v83 rules: the drake was aggroed by stabs that showed no hit reaction (misses) and chased at once, where the clone's drake stands 720 ms first; a clone mob-AI gap, not a patched rule. |
| `attack_drake_rope_cw.json` (2026-10-27) | movement, camera, mobs, mob playback and chunks IDENTICAL (3604 ticks). One of 58 shots was steep enough for the cap (slope −0.602, tick 913413): under the CW rules the clone aims it like the client, under the v83 rules it misses (2421, 1729 vs 2448, 1766), so it covers `mob_attacks.gd:477`. `mob attacks` is still DIVERGED under both rule sets from other causes: the first aggro (stabs without a hit reaction, see the mob-AI task) and the drake dying (action 9) with shots in flight at the end. |

The test character jumps with **Shift**, now the recorder's `--jump-key` default (it was Alt).

## Recordings to take

From `tools`, with the CW-rules client logged in on Perion (102000000), in front, the test character as for the v83
recordings (memory "Client recording setup": keep the window focused, elixir on Page Down):

| Recording | Script | Covers |
|---|---|---|
| `recordings/perion_cw.json` | `perion_v83.txt` (upper floor: run `go_upper_floor.txt` first) | walk speed, ÷1000, walking and jumping collision |
| `recordings/perion_cw_ropes.json` | `perion_cw_ropes.txt` (ground; the v83 script, jumping for the x 853 rope from x 798) | climb step, ladder reach, ladder jumps |
| `recordings/perion_cw_downjumps.json` | `perion_v83_downjumps.txt` (ground) | down-jump test, fall-start foothold |
| `recordings/ladder_reach_cw.json` | `ladder_reach.txt` (ground) | ±20 px grabs (the 15 px ones only grab under CW), full climb |
| `recordings/touch_climbing_cw.json` | `mobs_touch_climbing.txt` (ground), `--mob-template 7130100` | knockback while climbing up |
| `recordings/attack_red_drake_cw.json` | `mobs_attack_red_drake.txt` (ground), `--mob-template 6130100` | projectile aim on flat ground (never steep enough for the cap) |
| `recordings/attack_drake_rope_cw.json` | `mobs_attack_drake_rope.txt` (ground), `--mob-template 6130100` | projectile aim at slopes 0.6–1 (character on the x 2185 rope) |

```
python -m sync_test record sync_test/scripts/perion_v83.txt recordings/perion_cw.json --map 102000000
python -m sync_test compare recordings/perion_cw.json
```

`ladder_reach.txt` and `mobs_touch_climbing.txt` are new and untried: positions come from Perion's map data (rope
10 at x 2185, bottom 1922, ground at 1935), so a first run may need adjusting.
