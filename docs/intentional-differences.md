# Intentional differences from MapleStory Classic

The clone's goal is to be indistinguishable from Classic World (CW). This page lists the places where it
deliberately is not, and why. Everything here is a decision, not a gap.

Two companion pages:

- `known-differences.md` — where the clone *tries* to match CW and does not yet, or only approximates it.
  Those are bugs and open work, and they move out of that list when they are fixed.
- `roadmap/features.md` — the per-feature status of everything CW has.

**If a difference is not on this page and not in `known-differences.md`, treat it as a bug** and report it.

---

## 1. Content left out on purpose

| What CW has | What the clone does | Why |
|---|---|---|
| English, Spanish and Korean, with a language picker | English only, no picker | The UI fonts are baked per language from the client's own GDI text; one language keeps the conversion and the pixel-matching tractable |
| Seasonal and GM events (Physical Fitness Challenge, Up and Up, Coconut Harvest, Monster Invasion, check-ins) | Skipped. The handful of **permanent event quests** stay as ordinary content, with their 2026 date windows ignored | Events come and go on the live service; a clone that chases them is never finished |
| NX and Leaf Points as separate currencies, gifting | **Maple Points** only (Leaf Points renamed), no NX, no gifting | One currency is the whole of what a private server needs; gifting exists only to move NX around |
| Trade unlocked by account level and play hours | Trading is always available | A live-service anti-fraud measure, not a game rule. Its consequences (the locked-account drop rules, the SP 6251-6254 notice) therefore never apply either |
| Meso debt (CW v1.1.0: a player in debt cannot loot others' drops) | Not modeled | Server-side bookkeeping with no visible client behavior to match |
| Equipment drop tables | Mob drops cover mesos and items; equipment drops are not filled in | The live rates are not published; the tables in the repo are reference rates |

## 2. CW behavior the clone deliberately does not copy

| CW | The clone | Why |
|---|---|---|
| Display bugs (for example the in-game clock showing "PM 13") | Fixed | Copying a bug makes the clone look broken, and nobody is nostalgic for a wrong clock. Each one is listed here rather than silently corrected |
| Chat and chat-log lines break mid-word at the wrap point | Wraps at whole words | Readability beat fidelity on a cosmetic detail |
| A chat word filter | None | Out of scope: a private server's operators moderate their own players |
| Channel locks and similar load-management limits (the KPQ channel lock, for instance) | Not applied | These protect a live service running at commercial scale. A self-hosted server with a handful of players gets no benefit and loses features |
| Repeatable quests already done still show their light bulb, their minimap mark and an Available-tab row | Hidden once done; the NPC's own menu still offers them | The markers are meant to point at something new |
| A kill's quest progress is deferred ~1000 ms outside towns | Applied at once, everywhere | Matches what the live client actually shows |

## 3. Additions that are not in CW at all

All of these are off by default, admin-only, or invisible unless looked for.

| Addition | Where | Notes |
|---|---|---|
| Discord Rich Presence | Options → Social, **off by default** | Shows the login step or character, map, world, channel and party size. It reports to the project's own Discord application, so the art is there out of the box; a server that wants its own name and art sets `[discord] app_id=` in `client.cfg` (an empty value there turns presence off for that client) |
| Mute while the window is not focused | Options → Sound, on by default | — |
| GM accounts get 15 character slots per world (CW gives everyone 3) | Character select pages 3 at a time | A normal account never sees a second page |
| Dev tools: the map viewer (Shift+F8) and the admin dev messages | Admin accounts only | Development aids |
| Controller support, with the quick slot's trigger labels named from the pad's family | Input | CW is keyboard and mouse |
| A map-entry handshake: the server ends a map entry with a `FIELD_READY` message and the client's fade-in waits for it (up to 1 s) | Net | So mobs, drops and other players are there on the first visible frame instead of popping in |
| `server_rules.cfg` | Server | Which worlds and channels run, and whether HP/MP gains roll their ranges or always take the maximum |

## 4. Multiplayer and hosting

The clone is built to be hosted by anyone, which is itself a departure: CW is one operator's service.

- **The protocol is the clone's own**, not MapleStory's wire format. Nothing speaks to a real MapleStory
  client or server, in either direction, and the packet numbering deliberately does not follow CW's.
- **Worlds and channels are configuration**, not deployment: one server process runs the worlds listed in
  `server_rules.cfg`, with characters, parties, buddy lists and houses per world and accounts shared.
- **No launcher.** Players sign in on the client's own login screen; the launcher flow, PIC and PIN are out
  of scope.
- **No anti-cheat.** The server is authoritative over movement, combat and inventory, which keeps honest
  clients honest, but there is no detection of modified clients.

## 5. Things an operator has to supply

Not differences so much as blanks the published source leaves for you:

- **Assets.** No Nexon content ships with the clone; you convert from your own Classic World installation.
- **A Discord application id**, only if you want presence to show *your* server's name and art instead of
  the project's. Register an app, upload the art that `importer/export_discord_assets.gd` exports, and put
  its id in `client.cfg` under `[discord] app_id=`. Presence works without this; it is off by default either
  way, and each player turns it on in Options → Social.
- **An icon.** The window and executable icon that ships is a placeholder.

---

## Adding to this page

A difference belongs here when it is a *decision*: someone weighed CW's behavior and chose something else.
Say what CW does, what the clone does, and why — the reason is the part that stops the decision being
re-litigated or "fixed" by a later contributor. A difference that is merely not finished belongs in
`known-differences.md` instead.
