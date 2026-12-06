# Known differences and open imperfections

Where the clone is known to differ from the v83 client (or Classic World), or only approximates it. Each entry
says what differs, what is known, and where the research is. Fixed items move out of this list.

Entries cite `decomp/spec/*`, `decomp/notes/*` and `research/notes/*`. Those are the project's private
reverse-engineering notes and are not published, so you cannot open them; read such a citation as "this was
taken from the client itself, not guessed". Nothing here needs them to be understood, and a difference you can
see in the game is worth reporting whether or not you can read the note behind it.

Differences that are **deliberate** are in `intentional-differences.md` instead.

## Rendering

* **Balloon text, red channel** (v83 assets; Classic World's text is aliased). Colored balloon text (the NPC style's 0x800000 on 0xEEEEEE) is one 4-bit step
  darker than the client on about a quarter of the red channel's edge pixels (client: coverage k 2 → 238,
  4 → 221, 7 → 204, 9 → 187, 12 → 153, 15 → 136; the clone blends linearly). Black text and the green / blue
  channels match (749 / 750 and 4464 / 4536 pixels). No single blend formula fitted both channels; the
  Canvas.dll copy (vtable +132, called from 0x50005036) that blends a glyph onto the canvas was not decompiled.
  `research/notes/chat_balloons_v83.md`.
* **Balloon text depends on the converting machine** (v83 assets, baked with the default quality). Glyphs come
  from Windows GDI with the system's ClearType setting, as the client gets them on the machine it runs on; converting needs Windows, and another machine's
  ClearType tuning gives other coverage. A glyph with a negative A width starts at its pen and advances that much
  further (as in every client text); glyph overhangs are clipped to the client's cell (pen to advance + 2),
  but glyphs are drawn separately: where two glyphs' pixels would overlap, the client's later glyph is blended
  over the earlier one; the clone does the same, but this was not checked against the client.
* **Frame pacing.** The v83 client renders uncapped without vsync (~285 fps here) and samples real time each
  frame. The clone presents on vsync and advances its frame clock one refresh per frame (pulled slowly toward
  real time) so whole-pixel steps stay even; positions differ from the client's by up to a fraction of a pixel
  per frame. Classic World uses vsync, so it may pace frames the way the clone does; not measured.
* **Animated chat balloon styles** only draw their first frame.
* **How far stacked notices sit apart** (`ui/quest_complete_notice.gd`, `ui/request_notice.gd`): each fading
  notice above the last one is raised `STACK_STEP` = 49 px, the art's 44 px plus the 5 px the spec gives
  (ui.md 31d). The spec's 5 px is the only measured part; that it is added to a full notice height is an
  assumption, and the notice's downward tail makes the space between two of them read as larger than 5 px.
  Two stacked notices in a live screenshot would settle it.
* **Status bar** (`ui/status_bar.gd`): matches live CW screenshots pixel for pixel in the lower bar (compared at
  4K against the user's 2× UI captures; the rest differs by at most 5 levels on a few semi-transparent pixels).
  Measured there rather than in the spec: the level digits 1 px apart, their top at `vector:posNumberLv` and
  centered where one digit stands; name and job in #EFEFEF with a solid #383E45 outline on the four sides;
  `gaugeBack` stretched over the gauge's own rect; the gauge shading and HP / MP warnings over the gauges;
  `backgrnd` at 800 × 600 and `backgrnd2` otherwise. The 2026-10-20 audit fixes: the gauge backs are 14 rows (a
  scene-generation bug had made them 16, a gray line under each gauge), the EXP number is comma-grouped and
  clamped to next − 1 (ui.md 33), and the gauge fill rounds at device pixels (live readings; the rounding itself
  wasn't traced). Still assumed: the low HP / MP warning at 20 %, one pixel
  between the gauge digits, the EXP text's width limit and the AP / SP alert's place. Not there yet: the job
  tooltip and EXP hover text. The buttons and submenu entries open their windows.
* **Menu / Shortcut submenus** (`ui/status_submenu.gd`): built from the spec (81 × 25 entries on a 26 px pitch,
  26n + 37 tall, centered over the bar button and above it, 250 ms fade-in, Up / Down wrap, Left / Right switch,
  Enter / Esc; decomp/spec/ui-drawing.md: the selection resets to the first entry on every open and Up / Down
  don't move onto a disabled entry). Live screenshots (2026-10-20) match the placement and the entry looks
  pixel for pixel: the bottom arrow's tip on the button's top, the first entry selected at first, the selection in
  its mouseOver look, and a hovered entry lit separately (mouseOver / pressed) without moving the selection.
  While a submenu is open, clicking Menu or Shortcut (or pressing either hotkey) only closes it (ui.md 38), and the
  popups draw on their own layer above every window. Assumed: a click elsewhere closes it. The background's three pieces convert as an animation (their names are
  digits); the script stacks them instead.
* **Inventory window** (`ui/item_window.gd` on the generated `ui/cw/Item.tscn`): the frame, tabs, close button,
  disabled scroll bar and mesos match live CW screenshots pixel for pixel (Equip tab), and so do the icons and
  counts. Measured: the tabs at (5 + 33i, 24), the current one 1 px higher; icons at the slot + (0, 32) − origin
  over `canvas:shadow` at the slot + (3, 26), drawn for equipment only (the code, decomp/spec/ui-drawing.md, and
  the Use-tab screenshot agree: other icons carry their own shadow); counts in Basic's `ItemNo` digits at the slot
  + (0, 20), for every item but pets and non-stackable cash items (the code and a live Equip-tab screenshot agree:
  equips show "1"); a cash item counts as stackable when its slotMax is over 1 (the cash type list isn't converted); mesos in GDI **Tahoma** 11, comma-grouped, ending at `vector:Meso`; Basic's
  `BtClose` at (190, 6).  Assumed: the title bar drag region, one row per wheel notch, a held item's slot showing only its
  shadow and count. Missing: the new-item mark.
* **Number dialog** (`ui/number_dialog.gd`, for drop counts and meso drops): both live CW screenshots match pixel
  for pixel: PopupWindow's `Notice2` (its center piece stretched to 2 + 18 px per prompt line), the prompt in Arial
  12 white, the number in Arial 12 black (every prompt starts selected, white on #00007F, so typing
  replaces it; a non-digit empties it; the caret blinks 300 ms), the caret at the pen, Basic's
  BtOK2 / BtCancel2 (PopupWindow's BtOK / BtCancel, the same pixels). From decomp/spec/ui-drawing.md: a broken
  prompt line is at most 222 px and the last at most 232; OK checks digits, range and length and shows a notice
  (`ui/notice_dialog.gd`, CUtilDlg style 1000: PopupWindow `Notice1`, Arial 11 white centered, PopupWindow BtOK)
  and stays open (no clamping; an empty box is 0); the meso drop defaults to 10. Assumed: the caret blink and the
  notice's 200 px wrap (M) and rounding (no screenshot of a notice yet). The same notice asks yes / no (CUtilDlg
  style 1001: PopupWindow BtOK / BtCancel at (w − 104, h − 30) / (w − 55, h − 30)); assumed: Enter answers Yes.
* **UI glyphs are clipped to their cell:** ink right of a glyph's advance isn't drawn (Arial 12's "f" hook, on a
  live screenshot); the font exporter crops it.
* **Using items** (double-click in the Use tab; server `GameServer._use_item`): HP / MP items work with the
  client's checks (alive, level, cooldown with "You cannot use that item yet." at most once a second, one request
  pending until an exclusive stat change or inventory operation or a map change, 200 ms after that) and CW's
  cooldowns (the elixirs' shared 30 s, started and ended by the server) with the "cooltime" shade over the icon
  and count on the Use / Cash tabs. All per decomp/notes/research_passes/items_use_followup.md: the double-click
  is a second press within 500 ms and 4 px that puts the first press's pick-up back (no move) and uses it;
  refusals are error lines in the chat log. The server's recovery (the client never computes it) is flat + max ×
  R / 100, raised by Improved HP / MP Recovery's y % on the total (whether it raises only the flat part isn't
  known), capped. The dead notice ("You can't do it once you're dead.") is the double-click's first check, reached
  only by dying between the two presses, as in CW. Buff items, return scrolls, morph items, the use sound and the
  quick slot are covered in their own entries; scrolls are dropped on a worn item in the equipment window (see
  Scrolling). Missing: mount limits (no riding yet).
* **Death and revive** (`life/tombstone.gd`, `ui/revive_window.gd`, `GameServer._on_death` / `_revive_in_town`):
  per decomp/spec/field.md "Death and revive" and death.md. At 0 HP the move action turns dead at once (physics
  goes on, so a character killed mid-air falls to the floor; input, portals, regen and pickups stop, the pick-up
  key silently, as live), the body shows its ghost "dead" frame with
  only the head, face, hair, cap, face and eye accessories and earrings, from their jump frames on the ghost's
  neck (avatar.md "dead look"), chat uses the "dead" balloon, and Effect/Tomb.img falls
  600 px in 880 ms onto the foothold below, behind the character. The server takes the EXP (cw-systems.md §7,
  nothing in towns or on field-limit bit 19 maps, where no Safety Charm is used either; elsewhere a Safety Charm
  is used up instead) and prints the client's
  lines, then opens the revive window (UI/Revive.img, built from the spec: Arial 13 bold message, Arial 10
  labels; no screenshot yet); REVIVE IN TOWN goes through the exclusive gate, blocks a new dialog for 2000 ms and
  the server sends HP before moving the character to the return map. Assumed: 50 HP after a town revive (full
  after a Safety Charm; CW's amount is the server's), the labels centered on the button faces (M). Missing:
  reviving on the spot (needs the temporary-stat grant) and the server re-sending the dialog after a refusal (no
  refusals yet).
* **HP / MP regeneration** (`life/regen_requests.gd`, `GameServer._regenerate`): the client's two requests follow
  decomp/spec/characters.md "Regeneration" (HP every > 10 s of standing still in stand / sit, the warrior
  exception, MP every > 10 s below max; timers reset on a failing tick and a map change). The amounts are the
  server's and unknown, so classic ones are used: 10 HP, 3 MP (the MP base is a guess) plus Improved MP Recovery's
  1 % of max MP, times the map's `recovery`, plus the chair's `recoveryHP` / `recoveryMP` while sitting; requests
  under 9 s apart are ignored. No heal number is shown (CW's server may send one; unknown).
  - **The two pools regenerate independently**, each request answered on its own. characters.md "Not settled"
    reads otherwise — a 2026-10-23 observation that MP only moves once HP is full — but that gate left a mage who
    is hurt and out of MP with no way back, and nothing in CW's own text gates it: Improved MP Recovery says
    "Regenerates 1 % of Max MP every 10 seconds" at every level. The observation was most likely MP's silent
    +3 going unnoticed beside HP's blue numbers; that spec note wants correcting.
* **Stat window** (`ui/stat_window.gd` on the generated `ui/cw/CharacterStat.tscn`; S key, the bar's Stat button,
  the Shortcut menu's Stat): built from decomp/spec/ui-drawing.md "Stats" and the RE's answers of 2026-10-20 (texts
  in Arial 12 black, left-aligned at the image's vectors, the name cut to 112 px with "..."; Main centered on its
  first open, dragged by its top 25 rows with 10 px edge snapping; Detail's `backgrnd2` at Main + (181, 0), its
  layout 58 px lower, following Main and toggled by the detail button; the job images from `Main/Job`). The values
  match the RE's reference characters, the barehanded attack included (pseudo-weapon 1392000, +5 WATK, in the
  window only). AP buttons are enabled while AP > 0; + sends one point and "all" asks "How many AP would you like
  to use for %s?" (1..AP, selected as on a live screenshot), through the 500 ms exclusive gate. The server checks the AP and the caps
  and answers with an exclusive stat change. Assumed: the server's caps (999 per stat, max HP / MP 30000) and the
  classic max HP / MP per AP (v83 server ranges, e.g. warrior +20..24 HP). A job advancement refills HP and
  MP to the new maxima (the user's call; Nexon's v12 job scripts only raise the maxima). A warrior's 2nd job
  rolls +300..350 HP / +150..200 MP (one live Fighter: +348 / +153); the other advancement grants stay the
  fan-documented fixed 500-point splits until live data shows otherwise; an unusable weapon keeps its own formula with the bare-hands 5 WATK (the RE's pick; whether the client drops it
  from the equipment list wasn't traced).
  Buffed values show red (STAT-04). Tooltips
  (`ui/ui_tool_tip.gd`, UIToolTip.img's Skill/Frame 9-slice, Arial 12 white, 16 px lines) match a live screenshot
  pixel for pixel; lines wrap at 290 px (the live STR, LUK and ATTACK tooltips agree; the
  ATTACK one rules out the 285 px draw pass the code suggested). Missing: the cut name's own tooltip and the SP
  1295 ForcedStat refusal. Main and
  Detail match a live screenshot (a level-2 beginner) pixel for pixel; the attack text wasn't compared (the live
  character held a weapon).
* **Skill window** (`ui/skill_window.gd` on the generated `ui/cw/Skill.tscn`; K, the bar's Skill button, the
  Shortcut menu's Skill): per decomp/spec/ui-drawing.md "Skills" and the RE's answers of 2026-10-20, with the books
  converted by `--skill-books` (name, icon, skills with their names, icons and `req`). One tab per book the job
  has, opening on the job's own book; the book name centered in its 135 px box; the skills in the image's order,
  six rows drawn while the scroll bar pages five; an entry whose requirement is unmet gets `skill0` and
  `iconDisabled`, a hovered one `iconMouseOver`; SP+ and SP-all enabled while the book has SP and the skill can be
  raised (`req` against learned levels, below its max level; no level gate in live data); SP-all asks "How many SP
  would you like to use on the skill %s?". Beginner SP is computed from the level (min(level, 10) − 1 less the
  three beginner skills' levels), as the client does; the job books' SP comes from the SP list. The server checks
  the same (and that the book is the job's) and answers with the SP as a stat change and the level as an
  exclusive skill change. Matches a live screenshot (a beginner) pixel for pixel. Assumed: the drag strip (top 25
  rows, M). The skill tooltip (`ui/skill_tool_tip.gd` on
  the generated `ui/cw/SkillToolTip.tscn`, per ui-drawing.md "Skill tooltip") shows at once at the cursor +
  (0, 20): the 9-slice frame, the bullet and name (Arial 14 bold, antialiased in grayscale as on live
  screenshots, unlike the rest of the UI), the doubled icon in its box, the description and level lines with
  `#c` highlights, wrapped when the pen passes W − 13 (a character starting inside may reach past it); it
  matches a live screenshot (Sword Mastery Lv 5) pixel for pixel inside the frame. Skills drag onto keys, and the
  window opens on the new book after a job advance. Missing: the cut book name's tooltip.
* **Mouse cursor** (`ui/game_cursor.gd`, held by the ScreenScaler autoload): per decomp/spec/ui.md 29, UI/Cursor.img's
  states drawn on the top layer (above the held item's icon) at the mouse − the frame's origin, at the HUD's UI
  scale, the hotspot kept 5 px inside the right edge, the system cursor hidden over the window: 12 while the left
  button is held, 11 while an item is held, 4 over an enabled button, 5 over a filled item slot, 1 over an NPC
  (nothing of the UI in the way), 0 otherwise; a change restarts the looping animation, and 60 s without mouse
  input hides it. CW sets the states on events, the clone every frame, so leaving a button inside a window goes
  back to 0 at once (CW keeps 4 until the next control; M). Missing: the reactor state (1) and mini-room balloons
  (3).
* **Key map** (`input/key_map_data.gd`, `input/key_router.gd`): each character's key map (scan code → [type, id],
  per decomp/spec/ui-windows.md 27-32; the classic defaults for a new character) is kept by the server and sent on
  entering a map. Action keys rebuild the input map's move / jump / attack / pick-up actions; menu keys open their
  windows and the Menu / Shortcut popups; skill keys cast while held; item keys use the first stack in their tab
  (Use, Set-up for chairs, Cash; `7c8b931`). Assumed: the right-hand Ctrl and Alt share the left-hand keys' bindings (the live default
  window shows them bound alike). The debug scene's `player_skill_keys` are bound on top the first time, so in the
  debug scene Z and X cast skills instead of picking up and sitting.
* **Key binding window** (`ui/key_binding_window.gd` on the generated `ui/cw/KeyBindings.tscn`; the Set Key
  function, `\`): per decomp/spec/ui-windows.md "Binding by drag" and ui-drawing.md "Key bindings", the keyboard
  view with its key slots ([KeySlot]: function faces, skill and item icons with counts), key labels, the palette
  (`pid`), the three preset buttons, CONFIRM / CANCEL / CLEAR ALL with CW's questions, click-to-pick drags at 50 %
  alpha, right-click / double-click unbinding. The classic defaults match a live screenshot pixel for pixel but for
  4 corner pixels of the keyboard panel (fully transparent in the art; live shows other colors there). The
  controller view is in (ui.md "Controller" 7; a layer slot repeating Jump draws grayed, a Final Attack skill's slot
  shows the outline / red tint as in the quick slot). Skills (learned, thousands digit not
  0 / 9) are dragged in from the skill window's icons and items from the inventory (Use items but scrolls, ammo,
  skill books and crafting kits; chairs; 513 / 516 / 501 / 568 cash items). DEFAULT opens the Default dialog
  (`ui/default_key_dialog.gd`: the SID_DEFAULTKEYSETTING texts, Basic's CheckBox radios; no live screenshot to check
  it against): the chosen set replaces the shown preset, and the quick-slot keys when it is active, sent on
  CONFIRM. QUICK SLOTS KEYS opens the Quick Slot Keys dialog (`ui/quick_slot_keys_dialog.gd`), pixel-identical to a
  live screenshot: "Set Key" until a key is pressed, the swap question, "Enable 3 Rows" as a per-character client
  option (not sent; kept in options.cfg's character section, like CW's coQuickslot3Rows). Its close button acts like
  Cancel; it takes only CW's 69 named keys (the RE's table; arrows, Tab, Enter and the rest keep "Set Key"). "F1"
  and "`" are confirmed live; the other names follow the RE's table.
* **Esc** (`Hud.close_top_window`, `KeyRouter.escape_handler`): per decomp/spec/ui.md "Esc", the physical Esc (or a
  key bound to function 401) closes one window per press, the most recently opened one still open (clicking a
  window doesn't reorder it), the same way its X does (the key binding window's save question, the Quick Slot Keys
  dialog's revert question). The stack holds the game windows (stat, skill, inventory, equipment, key bindings,
  quests, the user list and the rest); the status bar, quick slot, minimap and chat never join it. Modal dialogs, the Menu / Shortcut
  popups, the chat edit and Set Key mode take Esc first. A held inventory item also takes it in the clone (put
  back, nothing closes); CW closes the top window as usual, and closing the source window cancels the drag
  (ui.md "Dragging"). With
  nothing to close, Esc runs its binding only when it is a menu function (Menu by default). Whether Esc itself plays
  MenuUp / MenuDown isn't traced (the menus play them). A carried key binding or skill goes back where it came from and
  Esc then goes on as usual (live: the key binding window closes; from the quick slot, Esc's binding runs).
* **Quick slot** (`ui/quick_slot_window.gd` on the generated `ui/cw/QuickSlot.tscn`): per ui-drawing.md "Quick
  slot", behind the status bar at its origin + `vector:offset` (live 4K: the frame 654 px right of the bar's left
  edge), 2-row by default (3-row with the dialog's option), the active preset's bindings of the quick-slot keys
  with their labels; items grayed at count 0, unlearned skills with their disabled icon. Shown by default; `]`,
  the bar's QuickSlot / QuickSlotD buttons slide it (200 ms; assumed: down behind the bar). A skill or item dropped
  on a slot binds that key in the active preset and is sent at once. A press on a filled slot picks its binding
  up (it stays on its key until dropped): dropped on another slot it moves there and that slot's old binding is
  picked up, on Key Bindings' keyboard view (its preset is always the active one: a preset button selects it at once, live 16-37-27), anywhere else it unbinds; right-click (button
  up) unbinds at once. The hidden state is kept per character (CW's coQuickslotHide). A Final Attack skill's slot
  shows triggerEffect while the proc holds it, else the Disable/1 red tint. Missing: the cooldown-ending effect.
* **Held keys** (ui-windows.md "Keys in play"): the clone repeats keys itself, as CW does, and ignores the OS's
  repeats: only the last pressed key, after 500 ms then every 33 ms (CW reads Windows' keyboard delay and speed;
  the clone uses their defaults). A repeat runs like a press, so a held attack or skill key retries and a held jump
  key jumps again on landing; letting go of the repeating key stops it, so tapping an arrow while holding Ctrl ends
  the attacks, as in CW. The moves are polled. Ctrl / Alt aren't queued a frame (CW's combo buffer for a combo
  skill CW doesn't have). The dead pick-up message shows once per press (CW's repeats would print it every 33 ms,
  M). Pad buttons repeat on their own timers.
* **Menu keys:** To All / To Party / To Buddy act on key-up (target set, chat opened, no checks); Whisper asks for
  the name; Chat+ toggles the chat log; Cash Shop takes the bar button's path; Mute toggles the Options master mute (the same setting, live)
  (SP 5325 when un-muting with every channel muted). Picture Mode (F11) hides all
  UI and the cursor, ignores the mouse, item keys and NPC Chat, and ends on Esc (consumed), its own key (M), the
  Menu / Shortcut popups, any notice or Yes / No, the revive window, a portal or a map change. Starting it shows SP
  4917 then 4918 as screen messages (bold #00FF00 Arial 20, 1 px black outline, top center, glyph tops at y 92;
  matched to live 16-35-04 / 07 within 2 px of width; Arial 17 on screens under 1024 wide), each held 2000 ms then
  faded out over 500 ms, the second 3000 ms after the first (RE); they end with Picture Mode (M). The field's world overlay (your level-up) stays. Other menu keys do nothing during it (M: CW's handler is
  virtualized). The 516 emotion items aren't handled (none is sold or given). The 501 effect items work from their keys (see Effect items).
* **Equipment** (`item/equip_slots.gd`, `server/server_equipment.gd`, `ui/equipment_window.gd`,
  `ui/item_tool_tip.gd`; items.md "Equipment", "Equipping and unequipping"; ui-drawing.md "Equipment", "Item
  tooltips"): equips are server items with their own stats ([item id, 1, stats]); worn ones sit at −slot in the
  Equip tab (−100 − slot in Deco for cash). A new character's look becomes worn items. Equipping checks the
  requirements (gender, level, stats, fame, job; SP 1254 / 1288) on the stats without the item and what it would
  push out, then moves: the worn item swaps into the source slot, a two-handed weapon (types 40-59, bows and claws
  included) pushes out the shield, an overall the bottom, each needing a free slot (SP 1283). Look and totals
  rebuild from the worn items (a worn cash item hides the normal one of its slot; invisibleFace hides the face).
  The equipment window matches live screenshots (Equip, Deco, Beauty; wearDisabled on an empty shield under a
  two-hander and the pants under an overall; the pet potion slots red with no pet); double-click and drag put on
  and take off. Item tooltips follow the measured layout (equip and non-equip; the inventory compares with the
  worn item; stat variance shows as "+31 (32 -1)"). Mob drops make new equips with ±10 % variance (capped 5 / 10;
  L). Missing: the drop sounds, taking a worn item off onto an occupied inventory slot (swap), the map / swimming
  refusals (SP 1278 / 1290 / 5289), the right-press second tooltip and the ring comparison wheel, the trade-once
  flag lines.
* **Gather / Sort** (the inventory's two title-bar buttons; server `Inventory.arrange`): per
  decomp/notes/research_passes/items_gather_sort.md, sent for the current tab through the exclusive gate (a held
  item goes back first), disabled only in the dead action, answered by one exclusive inventory operation; the
  client predicts nothing. The client says nothing about the server's ordering, so the classic rules are used: both
  merge stacks of the same item up to the stack size and move everything to the lowest slots, Gather in slot order
  and Sort by item id. Missing: their tooltips ("Consolidate Items", "Sort Items").
* **The exclusive request gate** (`ItemWindow._can_request`, CanSendExclRequest): moves, drops, meso drops, uses,
  Gather and Sort share one pending flag, freed by the server's exclusive stat change or inventory operation (the
  server now answers every such request, even refused ones) or a map change; the next request needs 500 ms (200 for
  a use) from that answer, and the character alive.
* **Item moves** (server `Inventory.move` / `take`, `ServerField.handle_item_move`): a move swaps, or merges up
  to the slot maximum (a full destination stack leaves both as they are); a drop (destination 0) lands free for
  anyone below the character. The client predicts nothing and keeps 500 ms between requests. The clone sends the
  character's position with a drop (CW's drop request has none; the server knows where the user is). Drops follow
  decomp/spec/items.md 9: refused while dead (a notice) and on field-limit bit 22 maps ("You cannot drop the item
  here." in the log); cash, noDrop and four hard-coded items show "You can't drop this item."; quest, Set-up
  (301xxxx) and tradeBlock items ask yes / no first (the account-sharable and medal prompts have no converted
  items); a star stack drops whole (the server takes the stack). The meso drop checks, on OK: 200 ms, bit 22, the
  mesos carried (a notice), a foothold below (the log line). A double-click uses only stat-change items (200, 201,
  202, 205 xxxx).
* **New-mail alert:** the blinking `alertNewMail` and its count (`StatusBar.set_unread_mail`) match a live
  screenshot: the gauges' digit font (`gauge/number`, 1 px apart, per decomp/spec/ui-drawing.md), centered on
  `posRemainMailCount`, glyph tops at its y.
* **Chat strip and log** (`ui/status_bar.gd`, `ui/chat_log_view.gd`, `ui/chat_log.gd`): both states match live CW
  screenshots pixel for pixel (collapsed: gray line with the newest line in its type's color; expanded: white
  strip with the "All" target, a 4-row log window with "[HH:MM]" times, type backgrounds and ChatLog.img's
  `scroll`, the same pixels as Basic's `VScr4`). Measured, and confirmed by decomp/spec/ui-drawing.md: GDI Arial
  14, rows 16 px, the window's place (x 4-570, bottom at y 4, 65 px tall), the text 3 px after the time;
  continuation rows lose their leading spaces and start with five (none for types 6-11, 23, 24, 26, 28, 32); the
  type colors follow the spec's full table. The wrap limit is x 534 (ui-drawing.md "Chat"; three live wrapped
  rows agree), and a short log sits at the bottom (drawn upward from the newest row). Assumed: the collapsed
  line's cut at `chatlog_rb`, one row per wheel
  notch, the scroll bar's paging, drag and disabled look, Prev / Next disabled at the ends, and collapsed as the
  starting mode. Missing: the 7 user tabs, the saved position / size / mode and the chat palette option. System
  lines go to the side messages, CW's default.
* **Chat input** (`ui/chat_input.gd`; map chat through the server's `handle_chat`): the typed text and caret match
  a live CW screenshot pixel for pixel (GDI Arial 11 from `chatedit_lt`, clipped at `chatedit_rb`; a glyph with a
  negative left bearing, like "t", is drawn from the pen and advances that much further, unlike the log; the
  caret is 1 px wide, ascent-tall, at the pen). From the spec: 70 characters, Enter in the client's order (the box
  empties, trailing spaces go, a slash line skips the checks, the throttle remembers only passed lines, the 200 ms
  gap alone puts the text back), the throttle (4th identical line, 4th line within 2000 ms, 2800 ms lockout, the
  identical-line list reset every 30 s; its refusal is a two-line notice popup), an 8-line history with Up / Down,
  "name : text" log lines and the 5 s balloon over the speaker (style 0, a new character's). Assumed: Enter opens
  the box and Enter sends and closes it, Esc closes it keeping the text, typing in the collapsed state shows the
  box over the gray line, the caret blinks every 500 ms, the box scrolls to keep the caret in view, a line sent
  during the lockout is dropped silently (CW's order), a new line replaces the speaker's balloon, and the balloon sits on the avatar's
  frame top (the NPC rule). Missing: the Group target (no groups), the 4000 ms window on maps with more than 80
  users, pets saying the line, clicking the box to type, the chat ban and admin accounts (256 characters).
* **Texture import:** `fix_alpha_border` is off project-wide (`project.godot` importer defaults): it recolors
  nearly transparent pixels with their opaque neighbors, which with nearest filtering only changes colors (the
  gauges' faint black shading came out white). Every converted image was reimported without it.
* **UI text** uses Arial baked from Windows GDI (aliased) into BMFont files (`--ui` writes `ui/fonts/arial_11`,
  `arial_12`, `arial_12_bold`, `arial_14`, `arial_9`, and `tahoma_11` for the inventory's mesos), like the chat balloons; converting needs Windows.
* **Side messages** (`ui/side_messages.gd`): per decomp/spec/ui.md 61, 6 strips of 340 × 14 anchored to the
  screen's bottom-right corner, the newest always in the bottom strip (strip 0 at (W − 346, H − 235)), text right-aligned and cut on the left, an opaque
  black shadow, a linear fade over the whole 6 s life (no hold), the oldest evicted at once; EXP lines are yellow
  (#FFFF20) unless white. The font (Arial 12) matches live screenshots but isn't in the spec.
* **Redirect body frames** (`action`/`frame`, Classic World's skill poses such as alert2, savage, rushO, windStep)
  draw the frame they name for every part, for the redirecting frame's delay, offset by `move` and turned by
  `rotate` about the feet (`Avatar._rebuild`). Assumed: 22 such frames have negative delays, taken as their
  magnitude (what the sign means isn't traced); `rotate` turns clockwise, and both apply to the whole character
  before the facing mirror. Not compared with the client.
* **Objects of equal z** draw in map order (the order v83 creates them, 0x63AD16); that Gr2D keeps creation
  order between equal z wasn't checked. v83 gives objects the layer z `30000 * page + z` (0x63C212) and tiles
  `30000 * page + 17990 + tile z - 10 * zM` (0x63A5C4), in one z space: objects with z above a tile's value
  would draw over that tile, which the clone (objects, then tiles, per layer) doesn't do. Henesys's objects
  (z 1-10) never reach it. By that formula a higher zM draws a tile *behind*; the clone sorts zM ascending
  (in front), which wasn't checked against the client either.
* **Windows above 1366x768** scale a logical screen of at most 1366x768 (bilinear) up by one factor on both axes
  and letterbox the rest, as Classic World does (ui.md 13, `CWvsApp__SetResolutionAndUIScale_q`). The default is
  Classic World's 1366x768; the v83 comparisons (`debug/sync_replay.gd`, `debug/render_view.gd`) switch to v83's
  800x600. A window taller-shaped than 16:9 narrows the logical screen's width alone (1920x1200 shows 1229x768),
  so only a wider-shaped window gets bars; that the width is the only axis that narrows is the RE's, the exact
  rounding isn't. Whether Classic World really caps the world view at the window's own size below 1366x768
  (the clone's min(window, 1366x768), from ui.md 14) wasn't re-checked against the RE. **UI Size** rescales the UI
  alone and leaves the camera where it is, so the world view is the same in every mode (user, 2026-12-03); ui.md 14
  reads as Ideal Ratio showing more of the world, which the clone does not do. The smooth filter is chosen by eye,
  not compared.

* **Options window** (ui-windows.md 72–73d): the graphic-quality rows (Graphic Quality, Background / Effect
  Quality) and the memory rows (Memory-mapped i/o, Max Memory Limit) are left out by the user's choice, and their
  rows are cut out of the tab art (the rows below move up). The Tab order
  inside a tab is the scene's creation order (CW's exact order isn't pinned). Screenshots use the local clock (the
  cursor and UI are in the shot, as live), and "MapleStory Folder" saves to user://screenshots. Auto screenshots
  fire on a level up (1740 ms later) and a job change (1050 ms), delays fitted to live shots. Ideal Ratio below
  1440 px tall shows a larger world view (window / 1), as CW does (the RE, 73d).

## NPCs

* **Walking speed** is the character's (125 px/s); assumed universal for NPCs, not found in the client.
* **Gesture details left out** (CNpc 0x6D2C8C / 0x6D2E07): the `a1[6]` condition that blocks picks; quest
  speech overrides (`this+79`); the effect "special" gestures show; triggering special gestures by name
  (0x6D590D). Classic World adds `condition*` entries to `info/speak`; only the numbered lines are kept.
* Rina (NPC 201) has an `image` node that counts as a gesture under v83's rule, so she sometimes shows it.
* **NPC scripts** are the clone's own GDScript files (`server/scripts/npc/<7-digit id>.gd`, one per NPC,
  extending `NpcScript`); Nexon's server scripts are unknown, so a line whose live text isn't transcribed yet is a
  red `[TODO_DIALOG]` tag before a stand-in (`NpcScript.todo()`): an older server's line (the v40b scripts for the 1st-job instructors; AGPL-3.0)
  where one exists, else a description; search TODO_DIALOG to find them. The dialog protocol is the clone's own (type, text and fields as a dictionary; a closed dialog
  answers null). The NPC dialog's position is kept only for the session (P2-23).
* **Stand-in scripts (2026-10-25)** for every live NPC that has a CW script name:
  - **Nexon's scripts, translated:** Rain, Mr. Goldstein, the Pet-Walking Road
    trainers, Casey, Mar, Purin, Mike, the Sleepywood Hotel, the Deep Forest of Patience statues and flowers, Paul
    and Chun Ji. They come from OpenMG v12's Portuguese `.s` files, with v83 ids changed to CW's.
  - **The NPC's own String line** (`NpcStringTalk`: "d1" once its quest is done, else "d0") for NPCs whose CW
    script only talks. That covers the crafting masters, the Job Instructors, Peter, Robin, Bari, Pio, Jane, Anne,
    Estelle, Ronnie and Mr. Pickall.
  - **Assumptions:**
    - Joel and Cherry say the ship to Orbis isn't sailing, since Orbis isn't released. Purin still lets players
      leave the waiting room.
    - Fade notices (quest complete, requests) stack a notice height + 5 px apart. The spec has a 5 px step (ui.md
      31d), but live stacks them above each other; the exact gap is a guess.
    - Mar points to the Water of Life, because CW revives pets with that item alone.
  - **Skipped:** the Bluebell 321 (Forgotten Hollow content). The Bluebell Bud 616 says its live line
    (2026-10-30).
  - **Left out of Nexon's versions:** the v83 crafting menus and the Life Scroll revival. CW replaced them with
    professions, quests and the Water of Life. Arwen's rock trades and Eurek's Magic / Summoning Rocks are live
    in CW and in the clone (2026-10-30, docs/dialogue/304.md, 605.md); who may use Arwen's (a job, level 40) is
    still Nexon's rule.
  - **Eurek's last Summoning Rock recipe** (Bain's Spiky Collars) shows a Glowspore Lamp as the mesos icon live
    (the old meso-bag item 4031138, renamed in CW); the clone shows the meso bag like his other recipes.
* **Quest progress notices (2026-10-25)**: the over-the-field lines follow quests.md "Quest progress notice", but
  the one-shot screen messages (Picture Mode's, the decoration scroll tip) are a separate helper in CW too. The text
  is bold to match live 16-38-17 (the RE had it as not bold, M).
* **Permanent event quests (2026-10-25)**: their scripts are server-side and CW-only, so the stand-ins follow each
  quest's own text and reward summary.
  - Their 2026 date windows are ignored.
  - The Marks We Leave Behind (600004-600010) is open only to accounts whose `beta` column is set, and to one
    character per account (the first to start it); CW ran it for everyone during its window (the user, 2026-10-27).
  - Arwen's chain (500000-500002) is dropped, by choice: its quests are skipped like the other events CW ran, and
    A New Adventure Awaits (500008) is held back until Ossyria is in the clone.
  - **Forgotten Hollow is open to everyone** (by choice): the cave entrance at the bottom of the Tree Tunnel leads
    to Forgotten Entrance III and the way down in Sleepy Dungeon V to Forgotten Dungeon Tunnel, each to the portal
    that leads back. CW's portal scripts are server-side; what opens them live (Arwen's event quests, a level)
    isn't known.
  - **The Hollow's drops are assumed:** NiaMeowDB's community item lists (2026-11-19) with the typical rate of each
    item kind, and mesos from the level where nobody reported them (docs/roadmap/data/drops/README.md). Its NPCs
    have no scripts yet, and its quests (10607 on) run from QuestData only.
  - Each journal page starts the next mark wherever it's read, and keeps the page.
  - Each hidden journal portal completes its mark on use and gives the next page.
  - The nameless thief (NPC 404) sells the fifth page for 10 mesos.

## Portals and map changes

* Pressing up follows CW (`decomp/spec/field.md` Portals 1-6): no foothold is needed (not on a ladder or rope),
  nothing happens for 750 ms after entering a map or within 500 ms of the last transfer request, a transfer is
  reserved and sent at the next movement flush (every 500 ms of path time, in CW and v83) if the character still stands on the portal and
  200 ms passed since the last request, and in-map teleports lock for 120 ms. Collision portals transfer at once.
* Portal types (MOV-22; routing fixed `0a7b878`): hidden animated portals (10, 11: ph / psh) aren't drawn (CW shows
  them within x ± 100, y ± 50; only an event quest's pt 11 would need it), pt 3 in-map teleports don't take the
  collision flag, and reasons 6-9 (party / expedition) have no refusal text.
* An unknown target portal falls back to "sp"; the client picks a random portal (0x949513).
* The fast-transfer context flag (+12464: no fade out, half fade in) isn't modeled.

## Combat

* Damage follows Classic World's formulas (`life/damage_formulas.gd`, from `decomp/notes/combat-cw.md`) for basic
  attacks and for mob attacks and touches: stats, accuracy and avoid rolls, criticals, guards, defense and
  level scaling. Not modeled yet:
  - character element resistances (no classic source) and the unreleased 3rd-job buffs (Shadow Partner, Power
    Guard); the classic buffs, passives, mob stats and elements are in (see their entries);
  - fall damage's ×100 on flight maps (field move type 2), which the clone doesn't read yet; fall damage
    itself (the fast-fall ticks counted when each update is prepared, the landing one included), and maps
    turning it off (`fieldLimit` bit 20), follow CW (`Player._on_landed_hard`);
  - v83's own formulas (Classic World's apply under v83 rules too).
- Assumed rather than traced:
  - which client generator rolls the character's damage (`ClientRandom.damage`) and the hits it takes
    (`ClientRandom.damage_taken`);
  - base weapon mastery 0 (CW's per-weapon-type table is a modern passive system, empty for classic
    characters);
  - equipment adds its `inc` stats (crit rate and damage included) to the stat totals. Equipment whose requirements the character doesn't meet adds nothing and an unusable weapon counts as none
    (`CharacterStats.meets_requirements`: level, STR/DEX/INT/LUK against the totals without that item, the
    `reqJob` bits; gender, fame and `reqSpecJob` aren't modeled). That every slot, not only the weapon, is left
    out, and that all of the item's stats go, is assumed (the decomp is sure only of the weapon and its attack).
* Nothing refuses a player's basic attack (`decomp/spec/combat.md` 1.6): without a weapon the character attacks
  with the barehands pseudo-weapon 1392000 (type 39, stabO1 / stabO2, no hit effect), and a weapon below its
  requirements still swings but adds no weapon attack; with no weapon attack at all every hit deals 1. Skills
  pass when their weapon list is empty (bare hands and unusable weapons included); a failing list shows SP 2947 /
  2946 through the shared 1000 ms notice throttle (skills.md 5.5).
* Classic World's **same-spot limiter** (`Player.SpotCounter`, `decomp/notes/research_passes/combat_packets_samepos.md`):
  91 attacks per spot (more than 5 px across or 149 px up or down moves the anchor and restarts the count),
  50 for skills with a `cooltimeMS`, 20 for 1311005/2101000/2201000; refused attacks fail silently. Assumed:
  the anchor starts at (0, 0); a ranged weapon's melee try and its shot each count (both Try functions call the
  check, so a shot that follows a failed melee try counts twice); every live skill passes the counted-skill
  filter (its predicates `sub_140841C50` and process 18 weren't read); the counter is checked after the 200 ms
  request gap and the "attack still playing" test. The 300 s report (op 493) isn't sent.
* Basic attacks number their actions per client (`WeaponAttack.CLIENT_ACTIONS`): Classic World drops v83's
  claw and bow copies (v83 24-30), so its shootF is 24 and proneStab 25 (v83 27 and 32), and its type-9
  choices are {9, 10} (v83 {9, 10, 10}). Action lengths and hit times come from the body frames, as both
  clients compute them on load. The "F" hit effect goes to swingTF, swingPF, stabOF, stabTF and shootF
  (is_final_attack_action's mask; not swingOF).
* Ranged basic attacks follow Classic World (`decomp/notes/combat-cw.md`): the melee try capped at 65 px, then
  the shot from 65 px out at feet − 28, the 20 px target bands, the terrain check, ranges (bow / crossbow 300,
  claw 200) and 1.5 ms per pixel of flight. Shots take the first fitting Use-tab stack (`bulletConsume`, the
  item's `reqLevel`), the server takes the ammunition, and a skill shot without it shows SP 2021 / 2022 and makes a
  melee attack. Under Soul Arrow a bow or crossbow sends no ammo and flies the skill's ball, else Soul Arrow's
  (items.md "Ammo" 5-6). Not modeled yet: the weapons' shot sounds (`sfx`) and guns (no pirates in CW).
* A melee hit pushes the mob harder (knockback type 2: 300 px/s, deceleration 20000, instead of 130 / 40000)
  when the weapon's `knockback` chance passes; the roll is skipped for bosses and mobs with `defenseMob`,
  `ignoreMoveImpact` or `invincible`. Assumed: the character's own knockback bonus (CW character data +5317) is 0 without skills or
  potentials, and shots never push harder (CW's shot tail runs in the Themida VM).
* Melee skills only roll the weapon's knockback chance with process type 1 (Power Strike, Slash Blast,
  Double Stab), and Power Knockback rolls its `prop` once per attack: when it passes, every non-boss mob it hits
  gets knockback type 2 (QueueDamage step 0x142A00F30). CW also passes a push destination 200 px (`x`) along the
  facing; how the mob moves to it isn't traced, so the clone pushes with plain type 2 (a short slide). Which
  generator rolls `prop` (`rand_percent_q`) isn't known; the clone uses `ClientRandom.attacks`.
* Mob hit actions, the hit flash and the knockback are exact against recordings, but the `hit_silver_slime_v83`
  replay still has 2 re-simulated chunks that differ (the second hit as a move element ends, a 1 ms crossing
  split, beyond the wall) and 10 move-action differences.
* Mob pushes (CW v2.1.0; combat.md 18, mobs.md 11a / 11b): the attacker simulates every push itself, also on a mob
  another client controls, and the server hands a mob Rush hits to the Rusher (inferred, not seen live). By
  choice, the Rusher's client takes the mob over as its Rush lands instead of waiting for the control message, so
  high latency doesn't delay the slide for the others. The remote control state (−1 / −2 / −3) isn't tracked, so a
  type 1 / 2 / 4 push on a mob someone else controls is always simulated, never dropped at −3. CW's 1.5 s push lock isn't coded: the clone's controller never takes relayed moves
  and the server drops moves from a client that lost control. The Rush slide's slow-down uses an assumed stop
  distance of 10 px (a 110 px zone) and an assumed 30 ms step (`MovementController.PUSH_STOP_MARGIN`,
  `PUSH_SLOW_STEP_MS`).
* Classic World mob attacks (`decomp/notes/combat-cw.md`): the afterDelay gate, cooltimes, the record keys,
  the slope cap and counted hits are ported. Not ported: CW numbers attack actions from 13 and skills from 30
  (v83: 12 and 21; the clone keeps v83's numbering internally, which only matters for packets); the skill
  afterDelay is assumed to be `info/skill/<n>/afterDelay` (inferred in the decomp); projectile (bullet)
  hits land once and only with the hit timer at exactly 0 (`decomp/spec/combat.md` 42), as the clone does.

## Skills

* **Rush** ends where its last dash step leaves the character. Live CW settles about 2 px back toward the start
  ~100 ms after the dash (probably a foothold resync; skills.md 25, [S]); the clone doesn't mirror it.
* All 95 beginner, 1st-job and 2nd-job skills are ported (live CW stops at 2nd job), with the buffs below. Levels come from `CharacterStats.skills` (the skill window), keys from the key map.
* **Buffs** (`life/temporary_stats.gd`, `server/server_buffs.gd`; decomp/spec/buffs.md, skills.md 50): temporary
  stats kept alike by the server, which sets and resets them, and the client, which only reads them. Indie stats
  (reason → value, summed, a recast replaces its own entry) and regular stats (one n / r / end each); the skill →
  stat table covers every classic buff, and each has its effect. The client plays the pose
  (the skill's action, `ladder2` / `rope2` on a ladder / rope; Recovery and Nimble Feet keep the pose) and the
  effect, sends the request, spends the cost locally and blocks another buff request for 500 ms from sending (CW's
  default no-wait mode); the server checks the level, cost and cooldown and answers with an exclusive stat change.
  Iron Body and Magic Armor draw a growing, fading afterimage instead of an effect (300 ms, growing from the feet to
  300 % and fading as one picture over the character, as a live v83 recording shows; Magic Armor's length is
  assumed to be Iron Body's). Combat totals follow (base + n) × (1 + Σ %)
  + Σ flat; speed and jump add Speed / Jump n and the indie sums. Magic Guard moves trunc(damage × x / 100) to MP
  (client and server). Dark Sight: the character draws at alpha 128 (the whole avatar, through a CanvasGroup),
  touch and non-magic attacks do nothing, the attack key only sends the cancel, the level's speed penalty comes off
  after the 30-140 clamp. Toggles (Magic Guard, Dark Sight) cancel on a second use, free, and never expire. The
  server resets every stat on time; the client still asks ("a buff has expired", every 200 ms while one is within
  100 ms of its end). Recovery heals x HP every 5 s (inferred from its text) with a heal number. Server cooldowns
  (Recovery 120 s, Nimble Feet 180 s) refuse with "You cannot use that skill yet." (at most once a second) and show
  on the quick slot; their end also ends the reuse delay. A map change clears the client's set and the server sends
  what is left. Others see the buffs, item buffs work and party buffs reach the members with their `affected`
  effect (`f4b78e6`, `b0875bc`, `5cf6238`). Missing: the "Failed to use the skill" refusal (SP 2528).
* **Passives** (`life/passives.gd`, `server/server_passives.gd`; decomp/spec/skills.md 15-18): learned `psd`
  skills with their `req` met and the weapon in their list (barehanded fails any list) add padX, madX, pddX, mddX,
  accX, evaX, crtX, crdX and mhpR / mmpR / mhpX; the job and weapon pick one mastery skill whose `mastery` is the
  weapon mastery (damage M, the afterimage set, the stat window's range) and whose plain x / y go to ACC, crit,
  speed or attack power. Max HP / MP = (base + equipment) × (1 + rate / 100), HP within 50-500000; the server sends
  the base and caps at the totals it works out from the worn equipment too (`f52d043`). Spear Mastery ignores a mob's
  defense on its slot-0 draw (shifting the lines to slot 1); Dagger Mastery (bandits with a dagger) and Iron Will
  (spearmen) cancel knockback on CRand32 % 100 < prop, without the stance effect (no art found) or the attacks'
  `ignoreStance` roll. Critical / Nimble Recovery heal x % HP and y % MP on a reported critical line / avoided hit,
  then lock for 30 s (server). Improved HP Recovery's regen exception was already in. Server-side props not done:
  Claw Mastery's star retrieve, Axe Mastery's bleed.
* **Mob stats** (`TemporaryStats.for_mob()`, `ServerField._debuff`, `MobDebuffs`; buffs.md "Mob buffs and
  debuffs"): the server sets a skill's mob stats on mobs it hit with a non-miss line, or every mob a no-damage
  (marker 48) skill reached (Disorder: Disorder with the caster's id, IndiePAD −x, IndiePDD −y for 30 s; the
  2nd-job slows, stat cuts, stuns and DoTs, none on a mob resisting the skill's element), expires them and tells
  the field; slowed mobs walk slower (down to 10 %), a stun stops every mob action, Cold Beam tints the mob; the client stores them, the damage
  formulas read the indie lists (mob PDD / MDD, EVA, PAD), each reason with skill `mob` art loops it on the mob by
  its `pos`, and a mob this client controls that the local character Disordered (not a boss) stops chasing it, so
  it wanders and picks no attacks (touch still hurts). The wire's 500 ms units aren't used (the clone sends ms).
* **Skill costs** (skills.md 8): HP, MP and item costs refuse with SP 1999 / 2000 / 2010 (error lines, one per 2 s
  across them) for buffs and attacks; Three Snails' shell is counted by the client and taken by the server.
* **Buff icons** (`ui/buff_tray.gd`; ui.md 51-54, ui-drawing.md "Buff icon tray"): the top-right tray with the
  measured layout (newest leftmost, 32 px steps, per-row count by width), the skill icon at alpha 210, the CoolTime
  shade, minutes / style-2 seconds, the blink from 3 s, the skill tooltip at the raw cursor and right-click cancel.
  After a map change an icon's shade restarts from the time left (the server sends what is left, not the full
  length). Not compared pixel by pixel with a live screenshot yet.
* Ported from the decomp (`decomp/notes/skills-cw.md`, `combat-cw.md`): `level/N` data with CW's `common`
  fallback and out-of-range levels reading level 1; the weapon list; HP/MP costs (`hpCon` refused unless HP
  is higher, `mpCon` unless MP is enough); the skill's action list, else the weapon's; the skill's box, else
  the afterimage range, nearest mobs first and hit nearest first (basic attacks: farthest along the facing
  first), 90 ms apart; 120 ms between a mob's lines; PDamage with the skill's damage %, Lucky Seven's LUK × 3.0
  and z / 1000 mastery, Power Knockback's sure critical; MDamage (the spell's `mad`, its mastery, `fixdamage`);
  single-target spells from 50 px out to `range` (300 by default), a magic ball (116, Energy Bolt) stopped by
  the terrain; Eye of Amazon / Keen Eyes shot range; Three Snails' prone melee. The
  attack kind comes from the process type, as in CW's skill process engine (108 melee, 115 shoot, 116 magic
  ball, 2 magic; `decomp/notes/research_passes/skills_use_engine.md`); skills fail in the air unless their
  process set has 22 or 52 (Three Snails only on a foothold); attacks and skills start at least 200 ms apart;
  levels above a skill's highest read as the highest (CSkillInfo::GetSkillLevel). Three Snails, on the old magic
  path, plays at the base speed 6 whatever the weapon.
* The CW client reuse delay (`SkillData.get_reuse_delay`; `cooltimeMS` − 300 but at least 120, else 1000 / 600 /
  120 / 300 by skill and process type, 0 for Heal) refuses a skill silently. Engine skills count it from the start
  of the action, so a skill without a cooltime is only gated by its own action; Three Snails (a legacy path)
  counts it from the end of its action at base speed (≈ 1100 ms between casts). Server cooltimes (`cooltimeMS`)
  run on the server, refusing with SP 2525 at most once a second, and show on the quick slot.
* Boxless melee skills with `additional_process` 118 (Slash Blast, Power Knockback) stretch the swing's front
  edge to the level's `range` from the character, but only when a mob is inside the swing itself
  (0x1429FE520). Skill data comes from CW's live `.ms` packs (Slash Blast: range 130/150, mobCount 6).
* Shooting skills follow CW's skill engine (`decomp/notes/research_passes/skills_projectiles.md`;
  `CharacterAttack.shoot_skill`): no melee try; up to `mobCount` targets from 20 px bands starting 65 px out
  (process 119), re-sorted nearest first, each needing a clear line (a blocked one is dropped, not replaced);
  balls from the character at feet − 28 (+30 px forward with 134), the `ballDelay` list (else 120 ms for
  stars) between them, 7 px apart (5 for more than two), the end x jittered by a few pixels; with 117 ball i
  goes to target i % targets and each target takes its balls × attackCount lines, each landing when its ball
  arrives (+120 ms × line without 134); without 117 the balls fly at the farthest target and pierce the rest.
  Basic shots keep the legacy path (first mob in the bands, from 65 px out).
* Magic Claw (process 2, "skill box") targets like Energy Bolt (confirmed). A magic ball (116, Energy Bolt) is a
  projectile like a shot: it leaves when the action's hit lands and its lines land when it arrives.
* Assumed or approximate:
  - the 30 px forward ball start goes to Double Shot and Lucky Seven in CW; the clone keys it on process type
    134, which isn't the same rule; the end-x jitter uses Godot's generator, not the client's;
  - a ball follows its target's position in flight in CW (M); here it flies to where the mob was hit;
  - a skill without process 119 searches a 20 px tall box (its own lt/rb aren't used; no live skill needs it);
  - other spells' projectiles arrive as the hit lands; a skill shows one of its `hit/N` animations at the hit
    point;
  - the skill effect plays on the character, mirrored by the facing.
* **Server-side skill effects** with no client reader, built from CW's skill text (`server/server_passives.gd`,
  `server/mob_debuffs.gd`; skills.md 18, "Not settled"). The amounts are the live data; how often they roll and
  what they show are assumptions:
  - **Drain**: one `prop` roll per mob hit, healing `x` % of the damage that mob took (capped at a quarter of max
    HP and the mob's max HP), shown as a heal number;
  - **Final Attack: Spear / Polearm**: the same absorb on every hit the armed skill lands, with no roll of its
    own (their `prop` is the proc that arms the skill), capped at 15 % of max HP and the mob's max HP;
  - **MP Eater**: one `prop` roll per mob a magic attack hits until one lands, then 5 s of nothing; it takes `x` %
    of the mob's max MP (no more than it has) and plays the skill's `effect` art on the mage, for the others too;
  - **Axe Mastery's bleed**: one `prop` roll per weapon hit with an axe that leaves the mob alive; bosses take no
    bleed, as with the other DoTs;
  - **Claw Mastery's retrieve**: one `prop` roll per claw shot with throwing stars; a success takes none;
  - **Steal's item**: on the successful steal, one item row of the mob's drop table, picked by the rows' chances
    (quest items only while needed), drops for the thief with a count of 1; never mesos (Cosmic's rule).
* Not modeled yet: Element Amplification (3rd job, unreleased) and Power Knockback's push destination (its x is
  passed but unused in CW too, M). Area spells, elements, buffs, passives, item costs, the mob debuffs, server
  cooltimes, the failure messages and the skill-use request are in (see the Buffs and Mob stats entries).

## Character

* SetEmotion's guards (0x451CF6: `this+296`, morphs, expression 8 rules) aren't modeled.
* Face animations run on the 30 ms logic tick; the client's Gr2D face layer animates in real time.
* Classic World heads carry several ear sprites; only `humanEar` is drawn (ear shapes aren't selectable).
* Standing and walking use `stand<n>` / `walk<n>` from the weapon's `stand` / `walk` info (two-handed weapons:
  stand2 / walk2), as the clients do; the rest of the body actions (alert, jump, prone …) don't depend on the
  weapon.

* **Weather items** (field.md "Weather"; `ui/weather_view.gd`, `ui/float_notice.gd`, `server/server_weather.gd`):
  the use checks, the 35-character message, the server's 30 s map weather and the particles follow the spec. M: the
  sway is drawn as a flattened circle, particles don't dim, the notice's middle is as wide as the text with the text
  top at the node's y − 7, and the item is used up on the server. The Atmospheric Effect Box gives one of the 10
  normal weather items (CW's pool isn't in the client).
* **AP / SP Reset Scrolls** (`server/server_stat_reset.gd`): the client's checks, questions and result notices are
  CW's. The server rule is the clone's: stats back to 4 and job skills back to 0 with their points returned; AP
  spent on max HP / MP is tracked from 2026-10-25 and given back with exactly what it added (CW resets max HP / MP to
  a job-and-level base; characters made before then only get their stat AP back).
* **Effect items** (cash 501xxxx, the founder effects; `life/effect_item_layer.gd`, `server/server_effect_items.gd`):
  the toggle, gates, persistence (QuestEx 27038), the enter data and the remote view follow ui-windows.md; the layer
  sits at the head's brow point in every action, origin (+4, -53) from a standing character's feet (the RE's
  template match on live 17-33-38). It doesn't flip with the character (the user, live; CW's code would mirror it).
  Missing: the Cash Shop preview's display and toggle, hiding on mounts, turning off on the item's expiry message;
  it hides for any morph (CW: those with morphEffect).
* **Portable Storage** (5450000; `ServerStorage.open_portable`): the live use and close questions (SP 6262 / 6263,
  live 17-50-00 / 17-50-23), the gates after Yes (SP 246, SP 3999, SP 2207, SP 132 in chat), the storage window
  from NPC 9090000 (no fee), the 1-hour cooldown (the darkened icon, live 17-50-28). M: the cooldown starts when the
  window closes (per SP 6263) and is kept in real time on the character; SP 3999's time reads "N min" / "N sec".
* **Premium Pet Food** (5249000): the cash-use gate (500 ms, SP 246), the UseShopItem sound, the first pet fed up to
  full with its spec (+100 fullness, +100 closeness), the pet-food result and SP 4126. M: the result is pet food's;
  CW's special-field refusal (SP 4761) isn't modeled.
* **Item megaphones** (`ui/item_megaphone_dialog.gd`, `server/server_megaphones.gd`; social.md "Item megaphone
  details"): the dialogs match the user's captures 2026-10-25/megaphone (the guide's 8 px wrap margin and ellipsis are
  fitted to them). M: the linked item is read when the server gets the request (CW sends the stale tab / slot too);
  the server refuses nothing about which item is linked; the row's tooltip closes after 20 px of movement, a right
  press or the chat log hiding. Right-click (on release) on a chat line with a sender opens the user menu's mode 1
  (no Trade; Info for a sender outside the map fails, as in CW); a megaphone's whisper badge puts the sender first and
  opens the whisper name prompt (M: the prompt starts with the name).
* **Icon badges** (ui-drawing.md "Icon badges"): cash items show Item.img's "C" at the icon's bottom-right (the item
  windows' slots and the key slots), the inventory the expiry clock at the top-left for items with an end date
  (M: only the inventory shows the clock).
* **Script items** (`server/data/script_item_table.gd`, `server/script_item_script.gd`): CW's scripts are
  server-side, so the contents come from the item descriptions and the RE's outfit-set table. Chosen by the clone
  (M): the Companion's Magic Box (a random jewel ore), Natalie's Fashion Boxes (a random avatar set), the
  Compensation / Gift Boxes (potions and a Safety Charm or Megaphones), the Avatar Gift Box (one of three overalls,
  10 days), the To My Dear Hero Package (a Safety Charm), the Fest hat ids (1007081 / 1007082 / 1007084), and the
  dialog lines (TODO_DIALOG). The journal pages and the Thief's Note show stand-in text and are kept. The Hired
  Merchants Box isn't given (hired merchants aren't live). Untradable / transferable flags on gifts aren't set; expiring gifts
  carry their end like Cash Shop items.
- **Stat window STR–LUK:** a value cut to "total (+...)" (wider than 86 px) has no hover box with the full
  "(base+n)" yet.
- **Citizenship contribution cap:** contribution stops at the next grade's requirement, per the user's live test; the
  client/server rule itself isn't traced (M).
- **Cash Shop preview attack key:** the swing shows no weapon afterimage, and its sound plays as the swing starts, not
  with the afterimage at hit time (login-and-channels.md Preview pane "Attack key").
- **Shortcut menu's Guild entry (v2.0.0):** hidden, guilds being disabled in CW's client. How live lays the popup out
  around it isn't known: the clone closes the gap (the entries after Party move up 26 px, the popup is 323 px tall
  instead of the data's 349; `StatusSubmenu.CLOSE_HIDDEN_ENTRY_GAPS`, assumed).
- **Character Info house name (v2.0.0):** every character of the account that owns a house shows its name in the
  home town's record (assumed; the clone's houses belong to accounts).
- **Effects Settings (v2.0.0; avatar.md 33a):** the five flags are stored (QuestEx 90013), sent in every look and
  set from the window, but only a cash weapon skin's `effect*` pieces follow them (Default Effects / Jump Effects):
  the clone draws no `Effect/ItemEff.img` effects, no `info/effect` trails and no weapon `particle` effects yet, so
  Special Effects, Hat and Cape hide nothing. The look only carries the flags when one is off. Previews of your own
  character (trade, Beauty Album …) draw every effect. Assumed: the EFFECTS button is hidden off the Deco tab
  (`EquipmentWindow.EFFECTS_BUTTON_HIDDEN_OFF_DECO`), the window closes with the Equipment window, the record's
  keys are written sorted, and the Equipment window's close button stays at (w − 19, 6) in the 174 px wide window.

## Clone-only extras

* **Repeatable quests done before** (Arwen's Glass Shoe and the like) show no bulb over their NPC or mark on the
  minimap and stay out of the quest window's Available tab, by the user's choice; their NPC's menu still offers them.
  The citizenship daily pools keep showing.
* **Discord Rich Presence** (not in the client). The `DiscordPresence` autoload (`core/discord_presence.gd`, over
  the vendored `addons/discord_rich_presence`) shows the login step, or the character ("Axis • Lv. 33 Fighter"),
  the map's mark and name, the world and channel, the party size out of 6, and "Cash Shop" while in it. **Off
  by default** (the user, 2026-10-25): the player turns it on with a clone-only "Discord / Show Rich Presence" row
  added to the Options Social tab (saved with the other options as `discord_presence`), and it connects or
  disconnects within a second of the change. The art assets come from `importer/export_discord_assets.gd`
  (`discord/README.md`); the Windia and Cash Shop icons are hand-made replacements in `discord/source`.

* **Mute while not focused** (the user, 2026-10-27): a clone-only "Background / Mute while not focused" row in
  the Options Sound tab, on by default (`mute_unfocused`), mutes the Master bus while the window is in the background.
* **GM accounts get 15 character slots per world** (CW: 3 for everyone). The character select shows 3 per page;
  the mouse wheel, or Left / Right past the page's first or last character, flips to the adjacent page. A normal
  account (3 slots) never sees a second page.
* **Map entry handshake:** the server ends a map entry with a clone-only FIELD_READY message and the client's fade-in
  waits for it (at most 1 s), so mobs, drops and the others show from its first frame. A V-Sync cap at the monitor's
  refresh rate backs V-Sync up (a driver ignored it).

## Assumed details from the 2026-10-27 build test

* Falling below the map: the server teleports the character to the nearest spawn point (sp) once it is reported more
  than 200 px past the map's bottom (MBR.bottom), resending at most once a second while it stays down (field.md 12;
  which sp CW's server picks and its margin aren't known).
* Quest records apply at once everywhere: live, a kill's progress notice shows as the last hit is queued, so the
  1000 ms deferral quests.md 6 reads outside towns isn't kept (the user's observation wins).
* World select opens the most recently selected world's channel list by itself (the user's choice); live keeps
  the list rolled up until a world is clicked.
* Closing the game fades the frozen frame to black over 500 ms (the user: 1000 ms felt too long; 500 ms is a try).
* Emotes (a one-pass expression) last 5 s: CW's face data has no frame delays (live, the user).
* Ideal Ratio rescales only the UI; the world view is the same for every UI Size (live; ui.md 14 read otherwise).
* A random quest reward shows only the "?" box (`QuestIcon 5/0`), none of its items (live, Lucas's Reply).
* A held pick-up key picks up at the key repeat (500 ms, then every 33 ms), as live (the user, 2026-10-28); a pet
  sends at most one pickup per update.
* BGM fades move the gain linearly in amplitude; CW moves the level L linearly and applies the output curve at
  each step (audio.md "Output gain"). A sound effect already playing keeps its volume when a slider moves.
* The cross-style quick slot names the triggers as printed on the pad (LT / RT, L2 / R2, ZL / ZR), from the
  controller's name. CW always shows LT / RT.
* In-map portals: after an Up-key teleport within the map, a held Up uses no portal for 500 ms (the user saw a
  wait live; assumed to be the client's key repeat delay, since the client's own teleport lock is only 120 ms).
* A miss on a mob shows no HP bar or name until the attacker has hit it (the user, live 2026-10-30); a miss after an earlier hit is assumed to refresh the bar like a hit.
* The login welcome line "[Welcome] Welcome to MapleStory!!" uses chat type 7 (its yellow; the live type isn't
  known), once per channel entry from login.
* A logout back to character select preselects the character just played (the user, live; login-screens.md says
  none).
* Quest drops with no known rate (2026-10-29 sweep) use assumed ones: 40 % for etc collections (Very Dry Branch
  from Stump / Dark Stump / Dark Axe Stump, Fairy's Tentacle, the Forgotten Hollow tails, boughs and charms), 10 %
  for the Omok tables and pieces, Monster Cards and the one-off quest items (Mushmom's Torn Note 100 %), 5 % for
  Fragment of Magic, 15 % for Torn Ledger Pages. Star Rock (Reawakening the Gladius) and Black Feather (Luke the
  Security Guy's Wish to Travel) have no source yet.

## Server (M1, in-process)

* **Admin dev tools and GM commands are the clone's own** (the user's design, 2026-10-26). Ctrl+Shift+D in the
  game opens the dev tools for admins (an account whose gm column is set in the database or by /setgm, or the
  offline debug scene): rates, drop-everything, godmode, sure scrolls, frozen pet fullness, mob respawn override,
  teleport, NPC talk, mob spawner, item maker, player pickup, the mob vacuum, the character's stats,
  overrides, look, buffs, quests, slots and pet, and the debug views. The grab and the vacuum can also go on a
  mouse button, picked in the Control tab and unbound until then (most mice have no 4th or 5th button); the pick
  is kept in user://dev_tools.cfg for the next session. The keys
  keep off the bare F keys: the Godot editor binds F5 to F10 and still takes them while it embeds a running
  game, so a bare F key stops the client instead of reaching it. GM slash commands (/help lists them) run
  on the server; /notice uses CW's scrolling server notice (social.md "Server notices" 4a). **/find works for
  everyone** (CW keeps it for GMs) and /trade <name> offers a trade to a player on the map.
* **KPQ runs on every channel.** Live CW limits it to channels 3-12 to spread the load; the clone doesn't copy that server limit (the user's call).
* **Moon Bunny's Rice Cake** (CW v2.0.0, quest 500015 and its party quest) is left out, by choice: it is a
  timed event live. Tory isn't in Henesys Park, and Tory, Timmy and Growlie have no scripts on the event's maps.
  The client's friendly-mob and reactor mechanics it uses are in (tested on Primrose Hill's data).
* **Community Board quests at the highest grade** (by choice): a citizen of grade 10 no longer sees the board's
  dailies and weeklies it has completed before in the Available tab or as a bulb over the board; the board's menu
  still offers them.
* **A refused world click shows "cannotProcessRequest".** CW closes the connecting dialog and shows the server's own
  result notice; the clone's server answers an unenterable world with an empty channel list and no result code,
  so the client shows the generic notice. The connecting dialog itself is as live (login-screens.md "Server select" 4).
The server rules CW doesn't show its client are models or guesses:

* **Drop tables are reference values, not CW's** (`server/data/drop_table_cw.tres`, built by
  `tools/build_drop_table.py` from `docs/roadmap/data/drops/`): 85 mobs with OSMLib's old-GMS rates and quantities
  mapped to CW ids. Every row keeps its source flags (OSMLib, NiaMeowDB community votes, the MSEA list). Items only
  the community reports have no rate and never drop. Meso amounts are the CW players' reported range where reports
  exist, else OSMLib's single amount; CW-only mobs with reports drop mesos 65 % of the time (assumed). Every
  non-cash item and equip a row names is converted, so all rows drop; KPQ coupons and passes drop as plain items. Drops last 180 s and
  fall 25 px apart, alternating sides (Cosmic's values), with the "DropItem" sound at most every 300 ms. There's no
  explosive arc, and a
  picked-up drop flies to the character as CW does (700 ms, x linear, y linear plus a 40 px arc peaking
  in the middle (confirmed), opaque until 420 ms then fading to 63/255).
* **Respawn** follows the fan model in `cw-systems.md` §18 (7.56 s wave, 5 s point cooldown, capacity from the
  map's foothold span and mobRate, +0.75 a character past five, a point waits while a mob is within 100 px); the
  first fill when a character enters is at capacity. Assumed: "players" counts everyone in the map (the model says
  "in combat"), and the span is measured over the footholds that aren't walls (it matches the model's six maps).
* **EXP** is shared by the share of damage dealt (Cosmic); a level up refills HP and MP and carries the surplus
  EXP over; HP/MP growth uses the fan per-job rates without a random range.
* **Damage** is applied when the attack packet arrives, so the server's kill (977) always comes before the hits
  land on the client; the drops wait for the last hit's delay. The server also charges the skill's HP/MP cost from
  the attack packet.
* **Inventory** has six tabs (CW adds Decoration for cash equipment) of 30 slots each, as a new character starts,
  expanded by the Selective 5-slot Coupon. The pickup, inventory-change and
  enter-field messages are the clone's own (CW's pickup request is virtualized).
* The item pickup text is abbreviated.

## Classic World (target later)

* Mob chasing is the same as v83 (settled 2026-10-19, `decomp/spec/mobs.md` "Chasing onto higher footholds"):
  a jumper chase-jumps (one in three) only toward a target on a different WZ foothold group above it, with its x
  inside that group's range; walkers never jump. Mobs seem to follow players up floating platforms only because
  each platform is its own group (Swampy Land in a Deep Forest has 31), and a character on a rope or ladder counts
  as group 0, the ground group, which usually spans the map; the clone already does both. CW's path-finding chase
  AI (move types 7/11) is server-enabled only and isn't used. Ported from CW: walkers stop 20 px before walkway ends like v83; a jumper with no chase target
  stops there too when it has nowhere to jump; idle jumpers only jump with somewhere to land and drop through
  footholds near home with the down-jump's hop. Ladders and ropes are grabbed from 20 px to the side (v83: 10).
  The down-jump follows CW's gates: not with a pending impact or on `forbidFallDown` footholds, a second
  search window to 900 px below the feet, also used when the first floor is within 5 px; after it, the
  starting foothold and its non-vertical neighbors can't be landed on (server feature flag 635 off). CW's foothold searches
  also skip footholds the server disabled, and check a second runtime flag that is always set
  (`decomp/spec/movement.md`); no map data disables one, so the clone has neither.
* **Characters walk 20 % faster than in v83** (`decomp/spec/movement.md` "The walk-speed +20", confirmed on live
  footage): the shoe's walk speed is (clamp(speed, 30, 140) + 20) / 100, 1.2 (150 px/s) at speed 100 where v83 gives
  clamp(speed, 100, 140) / 100. Climbing moves 3 × that per tick (3.6 px), and walking frames last
  100 × delay / max(speed + 20, 70). Maps with `limitSpeedAndJump` 1 use the default shoe (2+: 1.5 / 1.2). The speed
  and jump stats come from equipment, buffs (Haste) and debuffs (Slow), capped at 140 / 120 (mounts aren't modeled). On
  level-1 maps the walk animation is assumed to follow the default shoe rather than the stat.
* Basic attacks hit the nearest mob first (adopted); v83 hits in spawn order.
* `fieldLimit` bit 0 (Limit Jump) stops the jump key's jumps and paddles, bit 17 (Limit FallDown) the down-jump
  (`PlayerMovementController.press_jump`); bit 0 doesn't stop down-jumps (`decomp/spec/movement.md`).
* Under CW, mob touch rects aren't swept (the character's still is), a touch knocks the character off a ladder or
  rope even when climbing up, mobs with `notAttack` don't hurt on touch, attacks also test the mobs' extra body
  rects (`rect/<n>`, unswept), and a mob uses a skill the server offered only while chasing.
* Map ids are renumbered (Henesys 10001000, Hunting Ground I 10001010).
* **Live data is the `.wz` files plus the `.ms` packs** (`Data/Packs/Skill_00000.ms`, `Mob_00000.ms`); v83
  has no packs. The converter (`tools/wz_converter/wz/pack.py`) lets a pack image replace the whole `.wz`
  image of the same path, as WzComparerR2 does. Assumed: the client's loader (0x140439600) wasn't traced, so
  whole-image replacement (rather than a node-level merge) isn't confirmed. The images a pack's
  `pack_ignore.txt` lists are hidden as unreleased (`--include-unreleased` shows them): the ten 3rd-job
  skill books and 106 mobs (0001000–0001096, 0710000, 0800018–0800025). `decomp/notes/data/ms-packs.md`.
* **Final Attack** is a separate attack skill in CW's pack data (1101000/1101001, 1201000/1, 1301000/1,
  3101000, 3201000: process 108 or 115 with its own damage, `mobCount` and `prop` 25); v83's Final Attack
  is a passive proc (process 113). The clone follows CW as the user's live recording shows it: an attack skill
  that reaches a mob (never a basic attack) may proc it on `prop`; the server then sets FinalAttack (CTS 101) for
  the skill's 60 s, which shows its tray icon and plays its `Use2` and effect, a later proc restarts it, and the
  player casts the Final Attack skill by hand while it runs, which ends it. Assumed: one roll per attack on the
  first fitting skill.
* **Teleport with two arrow keys** (intentional, the user's choice 2026-10-23): with a horizontal and a vertical key
  held, the clone teleports up or down when that direction has a landing, else sideways. CW always goes sideways
  and ignores the vertical key (skills.md 45).
* Walking and general look weren't compared side by side with Classic World (vsync, its own frame pacing).
* Classic World's balloon text uses the same layout and 12 px Arial as v83 but draws glyphs aliased (no
  antialiasing, seen on a CW screenshot); the CW glyphs are baked aliased (`--balloon-font-quality
  nonantialiased`). They are spaced by each character's plain text width, as in v83 and CW (`decomp/spec/ui.md`,
  corrected 2026-10-19 from the live "Axis : wow" screenshot, which it matches within 1 px).
* Classic World damage numbers (`decomp/spec/animation-and-effects.md`, read in the code): the tallest digit's top
  (before the jitter) is 57 px above the anchor, the digits are bottom-aligned and the run is centered with
  round(−width / 2); a crit's backdrop has its top-left 31 px left of the leading digit and 12 px above the tallest
  top, outside the centered width. v83 keeps its 57 px image 47 px above the anchor with the backdrop in the corner.
  Not ported yet: the user's numbers starting 200 ms × index late. (A multi-hit attack's mob lines already show
  120 ms apart, as each line lands.)
* Classic World hit effects on mobs: a skill shows one of its `hit/N` animations, picked at random per target (v83
  plays them all together), drawn just in front of its mob (v83: below the character). `hitAfter`, `onlyOnce`, a
  weapon's own `hitEffectPath` and Heal's head-following `pos` 2 aren't modeled yet. The "F" hit effect goes to
  swingTF, swingPF, stabOF, stabTF and shootF; CW's swingOF picks 1 or 2 like a normal swing (v83 counts it as F).
* Citizenship: CW tags single shop items for the citizen discount server-side; the clone discounts whole shops
  (the general stores 232 / 428 and Dr. Faymus 410, assumed). The clerks' menu and refusal lines are stand-ins
  (TODO_DIALOG). Moving to a new town is free and coming back to a left one costs 100,000 mesos (the contract's
  "Reactivation Fee"; the wiki says every switch costs it). A town cab's citizen discount applies on top of the
  Beginner fare (assumed). Citizenship is per character (CW: account-wide); only the Character Info button looks at the whole account. The
  CITIZENSHIP window doesn't refresh while open, and HOUSE always shows "-" even with a house (P6-01).
* The Character Info window's Item List order (equip slot order) and one-row wheel step are assumed, and the
  close button's (300, 7) and the list's x 317 are measured from live screenshots.
* Crafting: crafts never fail (CW's chance isn't known). The craft action isn't shown to other players, and no chat
  line reports
  the crafted item or its EXP. The clone keeps a profession's EXP beside its skill level (CW packs both into the
  skill record).
* Beauty: the salon coupons' style pools are meowdb's launch lists (CW keeps them server-side), and the salon menu
  lines are stand-ins. Each Beauty Album film opens one slot. The style choice's style name place is assumed.
* Housing: the house NPCs' lines are stand-ins, and the expansions past the first step (and their prices) are
  guesses. Visit Neighbors' search matches home or resident names. All furniture draws behind the characters in the
  map's first layer. A house chest opens your normal storage. The home-name edit's white field has no border (M), and
  the Return Scroll to My Home's cooldown refusal is the server's message (the client doesn't check it first, M).
* MapleChat has no "Chat Invites" option to turn invites off. Assumed: the room survives a channel change, Esc asks to leave, a map's close-all-windows leaves the
  MapleChat window open, and its input holds 70 characters like the chat bar.
* Chat text wraps at whole words in the chat log, MapleChat and the trade chat, by the user's choice. CW breaks a
  line mid-word ("will not b / e compensated"). NPC dialogs likewise break a word split across color runs whole
  ("Glass..." after an item name, "Island," after a blue name), where CW breaks at the run's start or its last period.
* Trade: no item-expiry warnings at the Trade press (timed items aren't modeled), no "Allow trade requests" option,
  The user right-click menu's Save copies the name to the system clipboard.
* **Report** (social.md "Report"; the window is pixel-exact against the live captures 2026-10-25 17-46-44 /
  17-47-16): the server's side is the clone's own. The daily limit is 15 per account and server day (live shows
  "0/15"); reporting is always open (no capture shows set hours, so "You may only report from %d to %d" never
  comes); the count and the open byte come on every field entry (when live sends them is M); a reported name
  must be online on your channel (else "re-check the name" / "not on the same channel"); the report is only
  stored (a `reports` table); the reported player gets no "You have been reported" notice (not seen live).
  The daily count line stays blank until the server sent a limit (live would show the raw format, M). The
  details box takes at most its 4 rows; the recently-left list is cleared on a map change (M). The character list
  shows 9 rows and scrolls past them (the user's call: CW's list runs off the screen on a full map); the daily count
  resets on the UTC date, like the other daily things.
* Mini games: the points rule (+10 for a win, −10 for a loss, from 2000) and the owner moving first in a room's first
  game are the clone's own; CW keeps both on its server. Omok counts six in a row as a win and refuses double-3s for
  both colors (classic rules, assumed).
* Palettes: the Mystery Palette always picks the All range (as every live sample shows; CW's server may pick
  others); item-effect layers aren't dyed; the use mode dims ineligible items with the inventory's disabled2 art.
  Using a palette shows the Deco tab, which live does not (items.md 10 "Use mode"; by choice).
* The palette picker (`UI/ColoringPrism.img/ColoringPrism`, items.md 10 "The picker window"): the window is
  built and the Premium Coloring Prism (5782000, type 1), the Premium Palette (5782003, type 3) and the Weapon
  Effect Prism (5782004, type 4) all open it, with the sliders, the value boxes, the color range, the motion and
  backdrop choices, the zoom and the mode table as the spec has them. What differs:
  the picker sends the color once with its mode where CW sends the two finished dye dwords, so the server
  derives the pair rather than taking it (the color is still entirely the client's, and no server roll is
  involved); the confirm dialog's contents are untraced, so its header, the color-range bar and the three values
  are placed off the art; the preview's avatar stands where the forest backdrop's ground line is (untraced), and
  the `GuidePopup` help bubbles, the `FeatureFlags` 425 kill switch and `ColoringPrism/SystemMessage` are left
  out. The Weapon Effect Prism's own refusal names weapons "that include effects"; only "a weapon" is checked,
  since no live weapon carries an effect layer — and because the layers that are drawn aren't dyed (above), the
  prism's dye is stored and shown but changes nothing on screen.
* **Rechargeables emptied by firing** (`Inventory.take`, `items.md` "Ammo" 4): the stack keeps its slot at count 0
  so a shop can refill it, as live does. A slot the server clears is now sent as nothing at all rather than as a
  count of 0, which is what lets the client tell the two apart. An empty stack can be recharged, moved or sold,
  but the clone refuses to drop or trade it (live is untraced, and a floor drop of 0 stars has nowhere sensible to
  go).
* Aurora Stamps: the stamp shop's lines are the clone's (CW's are server script); the stamps don't expire at the
  season's end and stay with the character; an exchangeable item shows no trade flag, only SP 6260 after its
  description (both assumed).
* Mystery Fashion Crates: CW's server picks the items and their tier; the clone draws by Nexon's published rates and
  calls the crate's lowest-rate items advanced (the jackpot reveal and frame). The result window's effect anchor and
  the crate icon's place are assumed; the count badge uses Arial bold 10 for CW's GyeokdongRg.
* Player shops: opening a shop doesn't check the spacing from
  portals, NPCs and other shops. Unsold items that don't fit come back by Mailbox (from "Fredrick").
  The "attacked" leave reason (CW v2.0.0, reason 8) is sent when the character takes a hit (inferred: the client
  only prints the lines), for a shop still being set up as well as an open one; the shop's visitors hear the
  ordinary "The shop has been closed." A missed or guarded hit closes nothing.
* Trade restriction (CW v2.0.0, items.md "Dropping an item on the field"): the clone has only the per-account
  "restricted until" time (account data `trade_restricted_until`, unix seconds; nothing sets it yet), not the
  level + hours rule it overrides in CW. While it runs, item drops (but the Coupon and Pass) and starting or
  joining a trade are refused with the "has been extended" notice. Assumed: the time left shows as hh:mm:ss like
  the level + hours text; a refused trade shows the same notice box as a refused drop and the inviter of a
  restricted character hears "not accepting"; meso drops, player shops and storage aren't restricted; the client
  learns the time once, with its first stage.
* Pets: hunger, closeness, levels and the command / food odds follow the classic v83 server (CW keeps its own on the
  server). The pet skill items and the Water of Life work on the summoned pet / a menu of dolls instead of CW's pet
  picker; the Water of Life's lines are stand-ins. A summoned pet can still be traded or put in storage.
* Pet level-up sound (the user, 2026-10-28: noted, not fixed): the clone plays the pet's own Sound/Pet.img
  `<pet>/levelup`; live plays the character level-up sound, Sound/Game.img/LevelUp at volume 100, with the
  PetEff Basic/LevelUp effect (RE 2026-10-28, pets.md).
* House pets (CW v2.0.0; pets.md "House roaming" 10-15, "Pickup" 2, "Movement" 1): Roam Freely runs the converted
  behavior tree of Etc/HousingPetBehavior.img. Assumed or simplified: the tree's clock stands still while the roam is
  paused (decoration mode); a tree that ends starts over on the next tick, not in the same one; the Move leaf's
  outputs stay the earlier reading (pets.md 6.2, M); the map bounds used for the platform clamp, the follow target
  clamp and the stop at the map edge are the clone's movement bounds (the footholds' ends 30 px in), taken as
  CW's MBR; random numbers come from the clone's generator, not the client's `rand`. The quest amount a pet
  stops looting at comes from the first quest (lowest id) whose completion asks for the item, since the client's
  item-to-quests table wasn't traced; an item `max` value isn't read (no CW item has one). The rule runs on the
  client only, as in CW: the server doesn't refuse such a pet pickup.
* Party Pick-Up Rights (CW v2.0.0; social.md "Party" 8, drops.md 20a-20g): three modes stamped on each party drop,
  with the client's own test, dimming and priority timer as in CW. The server side is the clone's reading of the
  tooltips, all assumed: Contribution's priority goes to the party member in the map with the most damage on the
  mob (the killer on a tie, and for reactor drops the one who broke it) for 60 s from the drop's fall, and the
  server sends "priority over" at that time (the client's own timer runs 1 s later) or early, when the owner leaves
  the map or the party; boss drops have no priority and split their mesos as "All"; "All" splits a party drop's
  mesos evenly among the party members in the map, the picker keeping the remainder and a member at the meso cap
  getting none; "Party Leader" keeps CW's older rule on the drop's own mode (a non-leader is refused only while
  the leader is in the map, and only when the leader was there as the drop fell). "In combat" for the refused
  mode change is an attack, a hit taken or a skill use within 5 s (the client's battle lock time) by the leader or
  a member in its map; the refusal arrives as a party result and prints as a system line. The clone sends no
  member lists (the client handles them): a party drop belongs to the owning party as a whole, so a member who
  joins later may loot it. The request carries only the mode (party names and the public flag aren't live). The
  tooltip's 260 px is taken as the text's wrap width, and a dimmed drop appears at alpha 128 at once (CW fades it
  in over an unread time).
* **Worlds** (CW v2.0.0: Windia and Zenith). The server runs the worlds listed in `server_rules.cfg` (`[worlds]
  enabled`, Windia alone by default), each with its own characters, parties, buddy lists, MapleChat rooms and
  houses, and one shared account (login, Maple Points, Cash Shop locker, 3 character slots per world). Assumed, not
  checked live: a character name is taken in every world at once (the clone has one name table); storage stays
  with the character as before; the house-like limit of one a day and the report limit count per account, across
  worlds. Zenith's KPQ channel limit (channels 3-6) is a server load limit and is left out. Megaphones, the
  scrolling notice and `/online` reach one world.
* **Level 10 crafting recipes** (49 in the v2.0.0 data) are left out: the live level cap is 9, so the menu doesn't
  list them and the server crafts none.
* **NPC shop gesture** (CW bug, not copied): CW's code that keeps the `shop` action out of an NPC's random gestures
  compares the wrong slot, so the 24 Hr Mobile Store plays it at random and its truck blinks out for a frame. The
  clone never picks the shop gesture.
* **Five Forgotten Hollow quest items** drop from the monster their quest names at an assumed 40 % while the quest
  needs them (no source lists them; docs/roadmap/data/drops/README.md).
* **Map viewer** (the clone's own dev tool; Ctrl+Shift+M or the dev window's Warp tab, admins only): every map as its minimap
  picture on one canvas with a line per portal and per script teleport, the players, NPCs and mobs of the pointed
  map, and a click on a spot of a map to teleport there. Each map starts on its spot of the game's own world map,
  scaled up, and is then settled by its links, so the layout is close to the world map's but not it: maps the world
  map groups under one name ("Victoria Island Dungeon") hang off the maps their portals reach them from. A map's
  frame has the color of the town its "returnMap" leads to, the ten towns with the most maps taking the colors.
  A line nothing leads back along carries an arrow. A script's teleports are the destinations the script itself
  names ([method NpcScript.get_teleports]); the cabs between towns name none by choice, and a script whose
  destination depends on where the character came from (the Free Market's way out, the second job test's guide)
  names its default or nothing.
* **Forgotten Hollow NPCs** (CW v2.0.0). Shops: Luma, Torin and Nyroth sell NiaMeowDB's lists from live
  screenshots (2026-11-19). Nyroth's Mystery Deco Box gives one of its eight listed furniture items at even odds
  (assumed), and Zelya's Magic Box a jewel ore like the Magic Box (assumed). The Bluebell Bud and the Fully Bloomed
  Bluebell ask "It's a ... Take a closer look?" (as remembered from live, TODO_DIALOG) and lead to their twins in
  Sleepy Dungeon I and The Field Up North of Ellinia, landing at the flower. Not done: the way back (the outside
  bud still says its pre-v2.0.0 line and the outside bluebell has no script), Sylka the peddler (no list known),
  and the other Hollow NPCs' own scripts.
* **CW v2.1.0** (2026-11-24). In: Lorang / Clang defense 10, the Maple Island Portable Storage ban (its notice is
  assumed to be "You can't use that on this map."), Black Sack monsters leaving after 5 minutes, the Companion's
  Magic Box with its live rewards and the Black Sacks back at a lower chance (odds assumed: even, the sacks a fifth),
  the Hollow's Zombie Mushrooms with drops, the tunnel maps' raised mobRate (spawn capacity). Not built: the Tania Cloak's fire wings (item effects), and the Turkey and Moon Bunny
  event changes (events left out).
