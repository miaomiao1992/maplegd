## The inventory window (decomp/spec/ui-windows.md "Inventory", UI/Item.img), on its scene
## (res://ui/<client>/Item.tscn): the image's pieces plus the nodes [method build_extras] adds (the six tabs, a grid of
## [ItemSlot]s with the Basic "VScr4" scroll bar, the mesos and Basic's "BtClose"), all editable there. This script
## fills them in. The window is dragged by its title bar. Measured on live CW screenshots (2026-10-20, UI at 2×): the
## tabs at (5 + 33 × i, 24), the current one 1 px higher in its "enabled" look; the mesos in GDI Tahoma 11 black,
## comma-grouped, ending at "AutoBuild/vector:Meso" x with the cell top at its y; "BtClose" at (190, 6). Assumed: the
## title bar's drag region and the wheel scrolling one row. Moving items (decomp/spec/items.md 7-9): a left click picks
## an item up (its icon then follows the cursor, its base at the cursor + (−16, +16)), a click on another slot of the
## tab asks the server to move it there (the server swaps or merges; nothing is predicted), a click on the same slot
## puts it back and a click outside the window drops it on the field. Requests are 500 ms apart and refused while dead.
## A drop (decomp/spec/items.md 9, `d_drop.c`) is refused on maps with field-limit bit 22 ("You cannot drop the item
## here." in the chat log) and for cash, noDrop and a few hard-coded items ("You can't drop this item." in a notice);
## quest items, Set-up items (301xxxx) and tradeBlock items ask yes / no first, in that order. Equipment, cash items and
## stars drop as one; other stacks ask "How many will you drop?" (1 .. the stack, the whole stack offered). The Coin
## button (items.md 10) shows "You can't do it once you're dead." while dead, else asks how many mesos to drop (10 ..
## min(mesos, 10,000), 10 offered); OK checks, in order: the request gate with 200 ms (silent), bit 22 and the mesos
## carried ("You don't have enough Mesos." in a notice) and a foothold under the character (else the bit-22 line). A
## chair (301xxxx) double-clicked in the Set-up tab or used from a hotkey asks the field to sit on it
## ([signal chair_requested]). Using items (decomp/spec/items.md "Using items"): a double-click on a Use-tab item asks
## the server to use it, if the client's checks pass: alive, level ≥ "reqLevel" ("Your level is too low…"), the item (or
## its shared group) off cooldown ("You cannot use that item yet.", skipped when the last such line was under a second
## ago), no request pending and 200 ms since the server's last answer (HP > 0 is a silent check). Refusals are error
## lines in the chat log. A double-click whose character is in the dead action shows "You can't do it once you're dead."
## in a notice first (reachable only by dying between the two presses: the pick-up itself needs HP > 0). The request
## stays pending until an exclusive stat change or inventory operation, or a map change (no timeout). Running cooldowns
## shade the slot with "cooltime" (a bottom-anchored shade shrinking from the top) over the icon and count, Use and Cash
## tabs only. A double-click is a second press within 500 ms and 4 px of the first: the first press picked the item up,
## the second puts it back without a move and uses it (decomp/notes/research_passes/items_use_followup.md). Only
## stat-change items (200, 201, 202, 205 xxxx) are used that way; ammo does nothing, and return scrolls (their own
## request) and scrolls (a target pick) aren't converted yet.
class_name ItemWindow
extends MapleWindow

## The window wants to close (its close button).
signal close_requested
## A chair item should be sat on.
signal chair_requested(item_id: int)
## The window asks the server to move [param tab] slot [param source] to [param destination] (0 drops [param count]
## of it on the field; −1 moves the whole stack).
signal move_requested(tab: int, source: int, destination: int, count: int)
## The window asks the server to drop [param amount] mesos.
signal meso_drop_requested(amount: int)
## The window needs a number (the host shows a [NumberDialog]); [param on_value] gets the answer.
signal number_wanted(prompt: String, default: int, low: int, high: int, on_value: Callable)
## A yes / no question for the host to ask; [param on_yes] runs on Yes.
signal question_wanted(text: String, on_yes: Callable)
## The window asks the server to gather ([param sorted] false) or sort the current [param tab].
signal arrange_requested(tab: int, sorted: bool)
## The window asks the server to use the item in Use-tab [param slot].
signal use_requested(slot: int, item_id: int)
## A megaphone in Cash tab slot [param slot] was double-clicked (its level checked).
signal megaphone_requested(slot: int, item_id: int)
## The local character's tabs with more than 30 slots (tab → slots; set from the server's inventory slot counts).
static var slot_counts: Dictionary[int, int] = { }
## How far down each tab was scrolled (tab → first row shown), kept until the game is closed or the character logs
## out (live; [ChannelClient] clears it): a tab comes back where it was left, also in a window made anew.
static var scroll_rows: Dictionary[int, int] = { }

## A weather item (512xxxx) was double-clicked.
signal weather_requested(slot: int, item_id: int)
## A script item (a Use item with a "script", or a 568xxxx coupon) was double-clicked.
signal script_item_used(tab: int, slot: int, item_id: int)
## Portable Storage was double-clicked (off cooldown).
signal portable_storage_requested(slot: int)
## An Item Megaphone (507xxx6) was double-clicked.
signal item_megaphone_requested(slot: int, item_id: int)
## An effect item (501xxxx) was double-clicked or its key pressed.
signal effect_item_toggled(item_id: int, slot: int)
## An AP or SP Reset Scroll was double-clicked.
signal stat_reset_requested(slot: int, item_id: int)
## Scroll the Use-tab [param scroll_slot] holds onto the equip at [param tab] / [param equip_position].
signal scroll_requested(scroll_slot: int, tab: int, equip_position: int)
## An Omok set or the Match Cards deck in the Etc tab was double-clicked (social.md "Mini games" 2).
signal game_item_used(item_id: int)
## A Store Permit in Cash tab slot [param slot] was double-clicked (social.md "Player shops" 4).
signal store_permit_used(slot: int, item_id: int)
## A Beauty Album film from the Cash tab.
signal film_used(slot: int, item_id: int)
## A pet's item in the Cash tab double-clicked (the pet itself: summon or put away; the Name Tag, a skill item, the
## Water of Life), and pet food in the Use tab (pets.md).
signal pet_item_used(slot: int, item_id: int)
signal pet_food_used(slot: int, item_id: int)
## A Mystery Fashion Crate was double-clicked (its use dialog: items.md 6).
signal crate_used(slot: int, item_id: int)
## A Deco item was right-clicked: its Aurora Stamp exchange (items.md 10).
signal stamp_exchange_wanted(slot: int)
## The Aurora Stamps or an exchange coupon (Use-tab script items) was double-clicked.
signal stamp_item_used(slot: int, item_id: int)
## In a palette's use mode, a Deco item was clicked (items.md 10 "Use mode").
signal palette_target_chosen(palette_slot: int, palette_id: int, deco_slot: int)
## A direct cosmetic coupon (items.md "Beauty" 4): the host shows the before / after preview; [param use] sends it.
signal cosmetic_preview_wanted(item_id: int, use: Callable)
## An item offered to the open trade: double-clicked ([param at] infinite) or dropped at global [param at].
signal trade_put_requested(tab: int, slot: int, at: Vector2)
## A refusal to show the player in the chat log.
signal message_wanted(text: String)
## A refusal to show in a notice popup.
signal notice_wanted(text: String)

const UI_NAME: String = "Item"
## The only image pieces CW draws (the rest are leftovers or drawn by the added nodes).
const SHOWN: Array[String] = ["backgrnd", "AutoBuild"]
## The nodes [method build_extras] adds.
const TABS: NodePath = ^"Tabs"
const SLOTS: NodePath = ^"Slots"
## The summoned pet's slot fill: opaque #BBCCDD over the slot's 32 × 32, under the icon (RE 2026-10-28, checked
## against a live screenshot; activeIcon marks the bullet in use, not the pet).
const ACTIVE_PET_FILL: NodePath = ^"ActivePet"
const ACTIVE_PET_COLOR := Color8(0xBB, 0xCC, 0xDD)
const SCROLL_BAR: NodePath = ^"ScrollBar"
## The new item mark's art (UI/Item.img/New): the ring over the slot (its top-left 3 px up-left of the slot), the tab's
## flash on a tab not shown (Tab0, top-left (7 + 33 i, 25)) or the shown one (Tab1, y 24) (ui-windows.md inventory 6).
const NEW_MARK: NodePath = ^"New"
const NEW_SLOT_OFFSET := Vector2(-3, -3)
const NEW_TAB_AT := Vector2(7, 25)
const NEW_TAB_PITCH: float = 33.0
const NEW_SHOWN_TAB_Y: float = 24.0
const MESO: NodePath = ^"Meso"
const CLOSE: NodePath = ^"Close"
const HELD: NodePath = ^"Held"
const COIN_BUTTON: String = "AutoBuild/button:Coin"
## Gather and Sort act on the current tab (decomp/spec/items.md 11): disabled only in the dead action, sent through
## the exclusive gate, then waiting for the server's exclusive inventory operation. Their tooltips ("Consolidate
## Items", "Sort Items") wait for tooltips.
const GATHER_BUTTON: String = "AutoBuild/button:Gather"
const SORT_BUTTON: String = "AutoBuild/button:Sort"
const TABS_ENABLED: String = "Tab/enabled"
const TABS_DISABLED: String = "Tab/disabled"
const TAB_POSITION := Vector2(5, 24)
const TAB_SIZE := Vector2(33, 18)
const TAB_RAISE: int = 1
## The grid (decomp/spec/ui-windows.md 2): slot (col, row) at (8 + 36·col, 50 + 34·row).
const COLUMNS: int = 5
const ROWS: int = 6
const SLOT_ORIGIN := Vector2(8, 50)
const SLOT_PITCH := Vector2(36, 34)
const SHADOW: String = "canvas:shadow"
const SCROLL_AT: String = "AutoBuild/scroll:slot/lt"
const SCROLL_LENGTH: int = 202
const SCROLL_PIECES: String = "VScr4"
const MESO_AT: String = "AutoBuild/vector:Meso"
const MESO_FONT_SIZE: int = 11
const MESO_FONT_FACE: String = "tahoma"
const BASIC_UI: String = "Basic"
const CLOSE_BUTTON: String = "BtClose"
const CLOSE_POSITION := Vector2(190, 6)
## The title bar, where a press drags the window (assumed).
const DRAG_REGION := Rect2(0, 0, 209, 20)
## The default place (decomp/spec/ui.md 11: window id 0, k = 2 → (15k, 15k)).
const DEFAULT_POSITION := Vector2(30, 30)
## A held item's icon base sits here from the cursor.
const HELD_OFFSET := Vector2(-16, 16)
## Move and drop requests are at least this far apart (decomp/spec/items.md 8).
const REQUEST_GAP_MS: int = 500
## Rechargeable items (stars) drop as one unit (decomp/spec/items.md "Rechargeables" 4).
const RECHARGEABLE_PREFIX: int = 207
## StringPool 1315 and 1102.
const DROP_COUNT_PROMPT: String = "How many will you drop?"
const MESO_DROP_PROMPT: String = (
	"How many will you drop? (A portion of the amount may be lost if picked up by another user.)"
)
## Item use (decomp/spec/items.md "Using items"): the request gap, the refusal texts (StringPool 2207, 6041) and how
## often the cooldown one repeats.
const USE_GAP_MS: int = 200
const LEVEL_TOO_LOW: String = "Your level is too low to use the selected item."
const NOT_YET: String = "You cannot use that item yet."
## SP 2813 (chat type 11): a potion on a map whose field limit bans them.
const NOT_USABLE_HERE: String = "This item cannot be used here."
## Special consumables (items.md "Special consumables"): SP 182, 187, 4738 and 5889.
const NOT_ON_THIS_MAP: String = "You can't use that on this map."
## SP 166: a morph item during an attack or skill.
const BUSY: String = "You can't do that right now.\nPlease try again later."
## Morph item checks (items.md "Using items" 2.3): usable; an attack or skill playing (SP 166); silently refused
## (already transformed, or on a rope or ladder: every live morph has climbing frames).
enum {
	MORPH_OK,
	MORPH_BUSY,
	MORPH_SILENT,
}
const SUMMON_QUESTION: String = (
	"Opening this item may hinder \r\nyour process of gaining EXP. \r\n\r\nWill you summon the monster?"
)
const EXP_COUPON_QUESTION: String = (
	"Want to use the new EXP Buff Coupon?\r\nIt will not stack with the EXP buff \r\nyou are currently using."
)
const LEVEL_TOO_HIGH: String = "Your level is too high to use the selected item."
## Return scroll refusals, in a notice box (SP 2119; SP 182 is [constant NOT_ON_THIS_MAP]).
const CANNOT_GO_THERE: String = "You cannot go to that place."
## Return Scroll to My Home without a citizenship town (SP 6163, chat; housing.md 3).
const NO_HOUSE: String = "You do not own a house."
const HOME_SCROLL: int = 2030010
## A profession kit while its stat runs (SP 4845; items.md).
const INVALID_REQUEST: String = "Invalid request."
const NOT_YET_REPEAT_MS: int = 1000
## StringPool 93.
const DEAD: String = "You can't do it once you're dead."
## Equipping refused (StringPool 1254 and 1288 as notices, 1283 as an error chat line).
const EQUIP_STATS_FAILED: String = (
	"Your stats are too low to equip this item \r\nor you do not meet the job " + "requirement."
)
const EQUIP_JOB_FAILED: String = "Your current job\r\n cannot equip the selected item."
const EQUIP_TAB_FULL: String = "The equipped item cannot be removed, as your Equip tab is full."
## Refusals of an item dropped on a worn slot (items.md "Scrolling" 2): not a scroll for it (SP 3960), the
## equip's level outside the scroll's range (SP 4142).
const SCROLL_REFUSED: String = "You cannot use %s on equipped equipment."
const SCROLL_LEVEL_REFUSED: String = "Equipment level does not meet scroll requirements."
## Drop refusals and questions (StringPool 3099, 1294, 155, 1305, 1306, 1307).
const CANNOT_DROP_HERE: String = "You cannot drop the item here."
const CANNOT_DROP_ITEM: String = "You can't drop this item."
const NOT_ENOUGH_MESOS: String = "You don't have enough Mesos."
const QUEST_ITEM_QUESTION: String = (
	"This item can't be taken back once thrown away, \r\nand the quest cannot be completed. \r\n"
	+ "Will you still drop it?"
)
const SETUP_ITEM_QUESTION: String = (
	"You might not get this item again\r\nafter you throw it away.\r\nAre you sure you want to throw it away?"
)
const TRADE_BLOCK_QUESTION: String = "This item can't be taken back once thrown away. \r\nWill you still drop it?"
## Items the client never lets drop, whatever their data says.
const UNDROPPABLE_ITEMS: Array[int] = [4032832, 4032833, 4032834, 2430559]
## Set-up items asking SETUP_ITEM_QUESTION: item id / 10000.
const SETUP_ITEM_PREFIX: int = 301
## Picking an item up and equipping or dropping it (items.md "Equipping": DragStart / DragEnd).
const DRAG_START_SOUND: String = "UI/DragStart"
const DRAG_END_SOUND: String = "UI/DragEnd"
## Families a double-click uses: item id / 10000. The stat-change items (200-202, 205), return scrolls (203),
## summoning sacks (210), morph potions (221), the EXP book (237) and EXP coupons (245) (Phase 3 audit SHP-01; the
## RE is checking the full dispatch list).
## SP 6261: equipping an item that can still be traded for Aurora Stamps.
const EQUIP_EXCHANGEABLE: String = (
	"If you equip this item, you will not be able to trade this item with other "
	+ "players or exchange it for an Aurora Stamp.\r\nDo you really want to equip this item?"
)
## The palettes' use-mode cursors (UI/Cursor.img; items.md 10). Only the Mystery Palette's 28 and the Cleanser's
## 22 are pinned; the three palettes whose color the player picks take the dyeing one.
const DYE_PALETTE_CURSOR: int = 28
const CLEANSER_CURSOR: int = 22
const STAT_CHANGE_PREFIXES: Array[int] = [200, 201, 202, 203, 205, 210, 221, 237, 245]
## The meso drop's request gap, checked on OK.
const MESO_GAP_MS: int = 200
const COOLDOWN_FRAMES: String = "cooltime"
const COOLDOWN_TABS: Array[int] = [ItemData.Tab.USE, ItemData.Tab.CASH]
## Meso drops (decomp/spec/items.md 10).
const MESO_DROP_MIN: int = 10
const MESO_DROP_MAX: int = 10000

@export var layout: UiLayoutData
## Tab → slot (1-based) → [item id, count], shared with the field; and the stats holding the mesos.
var inventory: Dictionary[int, Dictionary] = { }
var stats: CharacterStats
var current_tab: int = ItemData.Tab.EQUIP
## Whether a trade window is open (set by the field): a double-click or a drop offers the item to it.
var is_trading: Callable = func() -> bool:
	return false
## Whether the character is in the dead action (set by the field; the double-click checks it first).
var is_dead: Callable = func() -> bool:
	return false
## Whether a foothold lies under the character (a meso drop needs it; set by the field).
var has_floor_below: Callable = func() -> bool:
	return true
## The map's field limit ([member MapInfoData.field_limit]; set by the field).
var get_field_limit: Callable = func() -> int:
	return 0
## Why the account's trade restriction refuses dropping an item id (the notice's text), or "" (set by the field;
## items.md "Dropping an item on the field").
var get_drop_refusal: Callable = func(_item_id: int) -> String:
	return ""
## The summoned pet's Cash slot (0 for none): its slot shows the blue fill ([constant ACTIVE_PET_COLOR]).
var active_pet_slot: int = 0
## The current map's id and info, for return scrolls.
var get_map_id: Callable = func() -> int:
	return 0
var get_map_info: Callable = func() -> MapInfoData:
	return null
## Whether a direct cosmetic coupon fits the character: the hair's gender and not the worn style (set by the field).
var can_use_cosmetic: Callable = func(_item: ItemData) -> bool:
	return true
## The character's active citizenship town ([constant Citizenship.HENESYS] …), 0 for none (set by the field).
var get_citizenship_town: Callable = func() -> int:
	return 0
## Whether the character stands in a house (set by the field).
var is_in_house: Callable = func() -> bool:
	return false
## The character's refusal of a morph item (set by the field): [constant MORPH_OK], [constant MORPH_BUSY] or
## [constant MORPH_SILENT].
var get_morph_refusal: Callable = func() -> int:
	return MORPH_OK
## Where the item tooltips go (set by the HUD), the ones shown and what they show.
var tool_tip_layer: Control
var _tool_tips: Array[ItemToolTip] = []
var _tool_tip_key: String = ""
## The battle lock (a recent attack or hit): equipment can't be put on or taken off meanwhile; it tells the player
## how long (the field's; live: changing equipment in the 5 s after an attack).
var is_battle_locked: Callable = func() -> bool:
	return false
## The equipment window's held worn item as [tab, position] (empty for none) and how to let it go (set by the HUD).
var equipment_held: Callable = func() -> Array:
	return []
var release_equipment_held: Callable = func() -> void:
	pass
## The client's exclusive request gate, shared with the rest of the HUD (moves, drops, uses, gather / sort need
## 500 ms from the server's last answer, uses 200).
var gate := ExclusiveGate.new()
## The one new item mark (set by the inventory changes the client takes).
var new_mark := NewItemMark.new()

## The slot whose item is held (0 for none), in [member current_tab].
var _held_slot: int = 0
## The palette in use mode (its Cash slot and id; 0 for none).
var _palette_slot: int = 0
var _palette_id: int = 0
var _last_not_yet_ms: int = -NOT_YET_REPEAT_MS
## Running cooldowns: item or group id → [end (Time ms), duration ms].
var cooldowns: Dictionary[int, Array] = { }
## The last press that could start a double-click (its time and place), cleared after one.
## Double-clicks (CW's 500 ms, same spot).
var _clicks := DoubleClick.new()
## Whether Gather and Sort were last shown disabled.
var _tools_disabled: bool = false


## An inventory window for the current client: its saved scene, else one built from the converted image.
static func create() -> ItemWindow:
	var window := UiSceneBuilder.instantiate(UI_NAME) as ItemWindow
	if window != null:
		return window
	window = ItemWindow.new()
	window.layout = Assets.ui_layout(UI_NAME)
	if window.layout != null:
		UiSceneBuilder.build(window.layout, window)
		window.build_extras()
	return window


## Adds the nodes the image doesn't have, so the scene holds them: the tabs (each its "enabled" and "disabled"
## look), the slot grid, the scroll bar, the mesos, the close button and the held-item layer. The image's leftover
## pieces are hidden.
func build_extras() -> void:
	for child: Node in get_children():
		var piece := child as CanvasItem
		if piece != null:
			piece.visible = SHOWN.has(String(child.name))
	var background: SpriteData = layout.get_canvas("backgrnd")
	if background != null:
		size = background.texture.get_size()
	var pet_fill := ColorRect.new()
	pet_fill.name = String(ACTIVE_PET_FILL)
	pet_fill.color = ACTIVE_PET_COLOR
	pet_fill.size = ItemSlot.SLOT_SIZE
	pet_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pet_fill.visible = false
	add_child(pet_fill)
	var slots := _add_group(SLOTS)
	var shadow: SpriteData = layout.get_canvas(SHADOW)
	for index: int in COLUMNS * ROWS:
		var slot := ItemSlot.new()
		slot.name = "Slot%d" % (index + 1)
		@warning_ignore("integer_division")
		slot.position = SLOT_ORIGIN + SLOT_PITCH * Vector2(index % COLUMNS, index / COLUMNS)
		slot.shadow = shadow.texture if shadow != null else null
		slots.add_child(slot)
	var tabs := _add_group(TABS)
	for index: int in ItemData.Tab.size():
		# The click area takes in the selected tab's raised top row.
		var tab := UiTab.new()
		tab.name = "Tab%d" % (index + 1)
		tab.index = index
		tab.normal_look = ^"Disabled"
		tab.selected_look = ^"Enabled"
		tab.position = TAB_POSITION + Vector2(TAB_SIZE.x * index, -TAB_RAISE)
		tab.size = TAB_SIZE + Vector2(0.0, TAB_RAISE)
		for look: Array in [["Disabled", TABS_DISABLED, TAB_RAISE], ["Enabled", TABS_ENABLED, 0]]:
			var rect: TextureRect = UiSceneBuilder.make_canvas(layout, "%s/%d" % [look[1], index])
			rect.name = look[0]
			rect.position = Vector2(0.0, look[2])
			tab.add_child(rect)
		tabs.add_child(tab)
	UiTab.group(tabs.get_children())
	var scroll_bar := UiScrollBar.new()
	scroll_bar.name = String(SCROLL_BAR)
	scroll_bar.pieces = SCROLL_PIECES
	scroll_bar.position = Vector2(layout.get_vector(SCROLL_AT))
	scroll_bar.size = Vector2(15, SCROLL_LENGTH)
	add_child(scroll_bar)
	var meso := UiText.new()
	meso.name = String(MESO)
	meso.font = Assets.ui_font(MESO_FONT_SIZE, false, MESO_FONT_FACE)
	meso.font_size = MESO_FONT_SIZE
	meso.color = Color.BLACK
	meso.align_right = true
	var meso_at := Vector2(layout.get_vector(MESO_AT))
	meso.position = Vector2(0.0, meso_at.y)
	meso.size = Vector2(meso_at.x, MESO_FONT_SIZE)
	add_child(meso)
	var basic: UiLayoutData = Assets.ui_layout(BASIC_UI)
	if basic != null:
		var close: TextureButton = UiSceneBuilder.make_state_button(basic, CLOSE_BUTTON)
		close.name = String(CLOSE)
		close.position = CLOSE_POSITION
		add_child(close)
	var held := Control.new()
	held.name = String(HELD)
	held.top_level = true
	held.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(held)


func _add_group(path: NodePath) -> Control:
	var group := Control.new()
	group.name = String(path)
	group.size = size
	group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(group)
	return group


func _ready() -> void:
	if layout == null:
		return
	mouse_filter = Control.MOUSE_FILTER_STOP
	# Closing the inventory ends a palette's use mode.
	visibility_changed.connect(
		func() -> void:
			if not visible:
				end_palette_mode()
				# Closing the inventory clears the new item mark.
				new_mark.clear()
				_show_new_mark(1),
	)
	# Over the slots' icons and counts and the tabs.
	var mark := get_node_or_null(NEW_MARK) as Control
	if mark != null:
		move_child(mark, get_node(TABS).get_index() + 1)
	position = DEFAULT_POSITION
	(get_node(SCROLL_BAR) as UiScrollBar).scrolled.connect(
		func(_first: int) -> void:
			_show_slots(),
	)
	var close: TextureButton = get_node_or_null(CLOSE) as TextureButton
	if close != null:
		close.pressed.connect(close_requested.emit)
	var coin: TextureButton = get_node_or_null(UiSceneBuilder.get_node_path(COIN_BUTTON)) as TextureButton
	if coin != null:
		coin.pressed.connect(_ask_meso_drop)
	for entry: Array in [[GATHER_BUTTON, false], [SORT_BUTTON, true]]:
		var button: TextureButton = get_node_or_null(UiSceneBuilder.get_node_path(entry[0])) as TextureButton
		if button != null:
			button.pressed.connect(_arrange.bind(entry[1]))
	for tab: UiTab in get_node(TABS).get_children():
		tab.chosen.connect(_on_tab_chosen)
	UiTab.pass_other_input(self)
	_restore_scroll()
	refresh()


## Shows [member inventory] and [member stats] again; a held item that is gone is let go.
func refresh() -> void:
	if not is_node_ready():
		return
	if _held_slot != 0 and not inventory.get(current_tab, { }).has(_held_slot):
		_held_slot = 0
		GameCursor.dragging = false
	var scroll_bar: UiScrollBar = get_node(SCROLL_BAR)
	scroll_bar.set_range(ceili(float(_get_slot_count()) / COLUMNS), ROWS, scroll_bar.first)
	_show_tabs()
	(get_node(MESO) as UiText).text = TextFormat.group_digits(stats.meso) if stats != null else ""
	_show_tool_buttons(bool(is_dead.call()))
	_show_slots()


## The controller's LB / RB (ui.md "Controller" 5): the next or previous tab, wrapping.
func cycle_tab(step: int) -> void:
	select_tab(posmod(current_tab - ItemData.Tab.EQUIP + step, ItemData.Tab.CASH) + ItemData.Tab.EQUIP)


func select_tab(tab: int) -> void:
	if tab == current_tab or _held_slot != 0:
		return
	UiTab.play_sound(self)
	_show_tab(tab)


## A tab was clicked: it shows unless an item is held (the tab strip keeps the current tab then).
func _on_tab_chosen(index: int) -> void:
	var tab: int = index + ItemData.Tab.EQUIP
	if tab == current_tab or _held_slot != 0:
		_show_tabs()
		return
	_show_tab(tab)


func _show_tabs() -> void:
	for tab: UiTab in get_node(TABS).get_children():
		tab.show_selected(tab.index + ItemData.Tab.EQUIP == current_tab)


func _show_tab(tab: int) -> void:
	current_tab = tab
	_restore_scroll()
	refresh()


## Scrolls the shown tab to where it was left ([member scroll_rows]; the top the first time).
func _restore_scroll() -> void:
	var scroll_bar: UiScrollBar = get_node(SCROLL_BAR)
	scroll_bar.set_range(ceili(float(_get_slot_count()) / COLUMNS), ROWS, scroll_rows.get(current_tab, 0))


## Slots per tab (decomp/spec/ui-windows.md 3: from the character data; every tab starts with 30).
func _get_slot_count() -> int:
	return get_slot_count(current_tab)


## How many slots the character's [param tab] has (the server's counts, [member slot_counts]).
static func get_slot_count(tab: int) -> int:
	return int(slot_counts.get(tab, Inventory.get_default_slot_count(tab)))


## Fills the grid's slots from the scrolled position.
func _show_slots() -> void:
	var items: Dictionary = inventory.get(current_tab, { })
	var first_row: int = (get_node(SCROLL_BAR) as UiScrollBar).first
	scroll_rows[current_tab] = first_row
	var first_slot: int = first_row * COLUMNS + 1
	for slot_node: ItemSlot in get_node(SLOTS).get_children():
		var slot: int = first_slot + slot_node.get_index()
		var entry: Array = items.get(slot, [0, 0])
		slot_node.item_id = int(entry[0])
		slot_node.count = int(entry[1])
		slot_node.data = entry[2] if entry.size() > 2 else { }
		# The inventory shows the expiry clock (ui-drawing.md "Icon badges").
		slot_node.show_expiry = true
		# A palette's use mode dims the Deco items it can't be used on.
		slot_node.dimmed = (
			_palette_id != 0 and current_tab == ItemData.Tab.DECO and int(entry[0]) != 0
			and not Palettes.get_refusal(_palette_id, entry).is_empty()
		)
		slot_node.cooldown = _get_cooldown_frame(int(entry[0]))
	_show_active_pet(first_slot)
	_show_new_mark(first_slot)
	_show_held()


## The new item mark: its tab's flash, and its slot's ring while that tab is shown and the slot scrolled into view.
func _show_new_mark(first_slot: int) -> void:
	var mark := get_node_or_null(NEW_MARK) as Control
	if mark == null:
		return
	var marked: bool = new_mark.is_marked()
	mark.visible = marked
	if not marked:
		return
	var shown: bool = new_mark.tab == current_tab
	var tab_x: float = NEW_TAB_AT.x + NEW_TAB_PITCH * (new_mark.tab - ItemData.Tab.EQUIP)
	_place_mark(mark.get_node(^"Tab0"), Vector2(tab_x, NEW_TAB_AT.y), not shown)
	_place_mark(mark.get_node(^"Tab1"), Vector2(tab_x, NEW_SHOWN_TAB_Y), shown)
	var index: int = new_mark.slot - first_slot
	var slots: Control = get_node(SLOTS)
	var in_view: bool = shown and index >= 0 and index < slots.get_child_count()
	var at: Vector2 = slots.position + (slots.get_child(index) as Control).position if in_view else Vector2.ZERO
	_place_mark(mark.get_node(^"inventory"), at + NEW_SLOT_OFFSET, in_view)


## Shows the mark animation [param node] with its art's top-left at [param top_left] (it draws at −origin).
static func _place_mark(node: UiAnimation, top_left: Vector2, shown: bool) -> void:
	node.visible = shown
	var has_frames: bool = node.animation != null and not node.animation.frames.is_empty()
	var frame: SpriteData = node.animation.frames[0] if has_frames else null
	node.position = top_left + (Vector2(frame.origin) if frame != null else Vector2.ZERO)


## The summoned pet's fill under its Cash slot's icon while that slot is shown.
func _show_active_pet(first_slot: int) -> void:
	var frame := get_node_or_null(ACTIVE_PET_FILL) as Control
	if frame == null:
		return
	var index: int = active_pet_slot - first_slot
	var slots: Control = get_node(SLOTS)
	frame.visible = (
		current_tab == ItemData.Tab.CASH and active_pet_slot > 0 and index >= 0 and index < slots.get_child_count()
	)
	if frame.visible:
		frame.position = slots.position + (slots.get_child(index) as Control).position


## The "cooltime" frame for item [param item_id] (frame = (cd − remaining) / cd · 15), or null when it has no
## running cooldown or the tab shows none.
func _get_cooldown_frame(item_id: int) -> SpriteData:
	if item_id == 0 or not COOLDOWN_TABS.has(current_tab):
		return null
	var item: ItemData = Assets.item(item_id)
	if item == null or not cooldowns.has(get_cooldown_group(item)):
		return null
	var cooldown: Array = cooldowns[get_cooldown_group(item)]
	# The client counts whole seconds left and draws nothing once none are (it waits for the server's remove).
	@warning_ignore("integer_division")
	var remaining: int = (int(cooldown[0]) - Time.get_ticks_msec()) / 1000
	var frames: SpriteAnimationData = layout.get_animation(COOLDOWN_FRAMES)
	if remaining <= 0 or frames == null or frames.frames.is_empty():
		return null
	var total: float = cooldown[1] / 1000.0
	var index: int = clampi(int((total - remaining) / total * 15.0), 0, frames.frames.size() - 1)
	return frames.frames[index]


## The dragged copy at 50 % alpha under the cursor; the slot keeps showing the item (ui.md "Dragging").
func _show_held() -> void:
	var held: Control = get_node(HELD)
	var icon: SpriteData = (
		ItemSlot.get_icon(int(inventory[current_tab][_held_slot][0]))
		if (_held_slot != 0 and inventory.get(current_tab, { }).has(_held_slot))
		else null
	)
	EquipmentWindow.show_held_icon(
		held,
		icon,
		held.get_global_mouse_position() + HELD_OFFSET,
		EquipmentWindow.HELD_ALPHA,
	)


func _process(_delta: float) -> void:
	_update_tool_tip()
	# Gather and Sort follow the dead state every update, as CW re-evaluates them (items.md 5).
	var dead: bool = is_dead.call()
	if dead != _tools_disabled:
		_show_tool_buttons(dead)
	if _held_slot != 0:
		_show_held()
	if not cooldowns.is_empty() and visible:
		_show_slots()


## Gather and Sort are disabled while [param dead].
func _show_tool_buttons(dead: bool) -> void:
	_tools_disabled = dead
	for path: String in [GATHER_BUTTON, SORT_BUTTON]:
		var button: TextureButton = get_node_or_null(UiSceneBuilder.get_node_path(path)) as TextureButton
		if button != null:
			button.disabled = dead


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.pressed and _palette_id != 0 and _palette_click(button):
		accept_event()
		return
	if button != null and button.pressed:
		match button.button_index:
			MOUSE_BUTTON_LEFT:
				var slot: int = _get_slot_at(button.position)
				var double_click: bool = _clicks.press_at(button.position, Time.get_ticks_msec())
				if double_click and _held_slot == 0:
					# A double-click with nothing held does nothing (items.md 2.8).
					pass
				elif double_click:
					var held: int = _held_slot
					_let_go()
					if is_trading.call():
						# With a trade open a double-click offers the item (social.md "Trade" 4).
						trade_put_requested.emit(current_tab, held, Vector2.INF)
					elif is_dead.call():
						notice_wanted.emit(DEAD)
					elif current_tab == ItemData.Tab.USE and _is_pet_food(held):
						pet_food_used.emit(held, int(inventory[ItemData.Tab.USE][held][0]))
					elif current_tab == ItemData.Tab.USE and _is_stat_change(held):
						_try_use(held)
					elif (
						current_tab == ItemData.Tab.USE
						and ScriptItems.is_script_item(Assets.item(_get_use_id(held))) and _can_request(USE_GAP_MS)
					):
						script_item_used.emit(ItemData.Tab.USE, held, _get_use_id(held))
					elif (
						current_tab == ItemData.Tab.USE
						and _get_use_id(held) in [Aurora.STAMP, Aurora.PALETTE_COUPON, Aurora.CLEANSER_COUPON]
					):
						stamp_item_used.emit(held, _get_use_id(held))
					elif current_tab == ItemData.Tab.EQUIP or current_tab == ItemData.Tab.DECO:
						try_equip(held)
					elif current_tab == ItemData.Tab.CASH:
						_try_cash_item(held)
					elif current_tab == ItemData.Tab.SETUP:
						var entry: Array = inventory.get(ItemData.Tab.SETUP, { }).get(held, [])
						if not entry.is_empty() and ItemData.is_chair(int(entry[0])):
							chair_requested.emit(int(entry[0]))
					elif current_tab == ItemData.Tab.ETC:
						var entry: Array = inventory.get(ItemData.Tab.ETC, { }).get(held, [])
						var item_id: int = int(entry[0]) if not entry.is_empty() else 0
						if (
							item_id == MiniRooms.CARDS_ITEM
							or (item_id >= MiniRooms.OMOK_FIRST and item_id <= MiniRooms.OMOK_LAST)
						):
							game_item_used.emit(item_id)
				elif slot != 0:
					_click_slot(slot)
				elif DRAG_REGION.has_point(button.position):
					start_drag(button.position)
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				var step: int = -1 if button.button_index == MOUSE_BUTTON_WHEEL_UP else 1
				var scroll_bar: UiScrollBar = get_node(SCROLL_BAR)
				scroll_bar.set_range(scroll_bar.total, ROWS, scroll_bar.first + step)
				_show_slots()
		accept_event()
	elif button != null and button.button_index == MOUSE_BUTTON_LEFT:
		end_drag()
	elif (
		button != null and button.button_index == MOUSE_BUTTON_RIGHT
		and _held_slot == 0 and current_tab == ItemData.Tab.DECO
	):
		# Right-button up on a Deco item: the Aurora Stamp exchange (items.md 10).
		var right_slot: int = _get_slot_at(button.position)
		if right_slot != 0 and inventory.get(ItemData.Tab.DECO, { }).has(right_slot):
			stamp_exchange_wanted.emit(right_slot)
		accept_event()
	drag_to(event as InputEventMouseMotion)


## A click outside the window while holding an item drops it on the field (a click on another window would hand it
## to that window; there are none yet).
func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if _palette_id != 0 and key != null and key.pressed and not key.echo and key.physical_keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		end_palette_mode()
		return
	if _held_slot != 0 and key != null and key.pressed and not key.echo and key.physical_keycode == KEY_ESCAPE:
		# Esc puts the held item back and closes nothing (decomp/spec/ui.md "Esc").
		get_viewport().set_input_as_handled()
		_let_go()
		return
	var button := event as InputEventMouseButton
	if _held_slot == 0 or button == null or not button.pressed or button.button_index != MOUSE_BUTTON_LEFT:
		return
	if UiRects.has_mouse(self):
		return
	# On another window the item is handed to it (a key takes it); only the world gets a drop.
	var hovered: Control = get_viewport().gui_get_hovered_control()
	if hovered != null and not is_ancestor_of(hovered):
		if is_trading.call():
			trade_put_requested.emit(current_tab, _held_slot, get_global_mouse_position())
		_let_go.call_deferred()
		return
	get_viewport().set_input_as_handled()
	_drop_held()


## Drops the held item on the field after the client's checks and questions (decomp/spec/items.md 9).
func _drop_held() -> void:
	var slot: int = _held_slot
	var tab: int = current_tab
	var entry: Array = inventory[tab][slot]
	var item_id: int = int(entry[0])
	var item: ItemData = Assets.item(item_id)
	var info: Dictionary = item.info if item != null else { }
	@warning_ignore("integer_division")
	var prefix: int = item_id / 10000
	_let_go()
	# The account's trade restriction comes first (items.md 9).
	var restriction: String = get_drop_refusal.call(item_id)
	if not restriction.is_empty():
		notice_wanted.emit(restriction)
		return
	if is_dead.call():
		notice_wanted.emit(DEAD)
		return
	if not _can_request():
		return
	if get_field_limit.call() & MapInfoData.FieldLimit.NO_DROP:
		message_wanted.emit(CANNOT_DROP_HERE)
		return
	if (
		tab >= ItemData.Tab.CASH or int(info.get("cash", 0)) != 0
		or int(info.get("noDrop", 0)) != 0 or item_id in UNDROPPABLE_ITEMS
	):
		notice_wanted.emit(CANNOT_DROP_ITEM)
		return
	var questions := PackedStringArray()
	if int(info.get("quest", 0)) != 0:
		questions.append(QUEST_ITEM_QUESTION)
	if prefix == SETUP_ITEM_PREFIX:
		questions.append(SETUP_ITEM_QUESTION)
	if int(info.get("tradeBlock", 0)) != 0:
		questions.append(TRADE_BLOCK_QUESTION)
	var single: bool = tab == ItemData.Tab.EQUIP or prefix == RECHARGEABLE_PREFIX
	_ask_then(
		questions,
		func() -> void:
			if single or int(entry[1]) <= 1:
				_request(slot, 0, 1)
			else:
				number_wanted.emit(
					DROP_COUNT_PROMPT,
					int(entry[1]),
					1,
					int(entry[1]),
					func(count: int) -> void:
						_request(slot, 0, count),
				),
	)


## Asks [param questions] one after another; [param then] runs once every one got a Yes.
func _ask_then(questions: PackedStringArray, then: Callable) -> void:
	if questions.is_empty():
		then.call()
		return
	question_wanted.emit(questions[0], _ask_then.bind(questions.slice(1), then))


## The Coin button (decomp/spec/items.md 10): the dialog opens with no gate; its OK runs the checks in order.
func _ask_meso_drop() -> void:
	if stats == null:
		return
	if is_dead.call():
		notice_wanted.emit(DEAD)
		return
	number_wanted.emit(
		MESO_DROP_PROMPT,
		MESO_DROP_MIN,
		MESO_DROP_MIN,
		mini(stats.meso, MESO_DROP_MAX),
		func(amount: int) -> void:
			if not _can_request(MESO_GAP_MS):
				return
			if get_field_limit.call() & MapInfoData.FieldLimit.NO_DROP:
				message_wanted.emit(CANNOT_DROP_HERE)
			elif amount > stats.meso:
				notice_wanted.emit(NOT_ENOUGH_MESOS)
			elif not has_floor_below.call():
				message_wanted.emit(CANNOT_DROP_HERE)
			else:
				gate.pending = true
				meso_drop_requested.emit(amount),
	)


## Whether Use-tab [param slot] holds a stat-change item (a double-click uses only those).
func _is_pet_food(slot: int) -> bool:
	var entry: Array = inventory.get(ItemData.Tab.USE, { }).get(slot, [])
	return not entry.is_empty() and Pets.is_food(int(entry[0]))


## A palette's use mode (items.md 10): its cursor (Cursor.img 28 / 22) and the ineligible Deco items dimmed. A left
## click on a Deco item uses the palette on it, a tab click switches tabs, any other click, a right-click or Esc ends
## the mode. The window moves to the Deco tab, where the targets are, by the project owner's choice: live keeps the
## tab it was on (items.md 10 "Use mode", M).
func start_palette_mode(slot: int, palette_id: int) -> void:
	_palette_slot = slot
	_palette_id = palette_id
	GameCursor.forced_state = DYE_PALETTE_CURSOR if Palettes.dyes(palette_id) else CLEANSER_CURSOR
	if current_tab != ItemData.Tab.DECO and _held_slot == 0:
		_show_tab(ItemData.Tab.DECO)
		return
	_show_slots()


func end_palette_mode() -> void:
	if _palette_id == 0:
		return
	_palette_slot = 0
	_palette_id = 0
	GameCursor.forced_state = -1
	_show_slots()


## A click in the use mode: true when it was handled here (anything but a tab click, which the tabs take).
func _palette_click(button: InputEventMouseButton) -> bool:
	if button.button_index != MOUSE_BUTTON_LEFT:
		end_palette_mode()
		return true
	var slot: int = _get_slot_at(button.position)
	var palette_slot: int = _palette_slot
	var palette_id: int = _palette_id
	end_palette_mode()
	if slot != 0 and current_tab == ItemData.Tab.DECO and inventory.get(ItemData.Tab.DECO, { }).has(slot):
		palette_target_chosen.emit(palette_slot, palette_id, slot)
	return true


func _get_use_id(slot: int) -> int:
	var entry: Array = inventory.get(ItemData.Tab.USE, { }).get(slot, [])
	return int(entry[0]) if not entry.is_empty() else 0


func _is_stat_change(slot: int) -> bool:
	var entry: Array = inventory.get(ItemData.Tab.USE, { }).get(slot, [])
	@warning_ignore("integer_division")
	return not entry.is_empty() and int(entry[0]) / 10000 in STAT_CHANGE_PREFIXES


## Gather / Sort: a held item goes back first; refused silently by the gate (decomp/spec/items.md 11).
func _arrange(sorted: bool) -> void:
	_let_go()
	if not _can_request():
		return
	gate.pending = true
	arrange_requested.emit(current_tab, sorted)


## Item (or group) [param item_id]'s cooldown started, lasting [param duration_ms], or ended ([param removed]).
func set_cooldown(item_id: int, removed: bool, duration_ms: int) -> void:
	if removed:
		cooldowns.erase(item_id)
	else:
		cooldowns[item_id] = [Time.get_ticks_msec() + duration_ms, duration_ms]
	_show_slots()


## The item held, as [tab, slot], empty for none (the equipment window puts it on).
func get_held() -> Array:
	return [current_tab, _held_slot] if _held_slot != 0 else []


## Lets go of the held item without moving it (another window took it).
func release_held() -> void:
	_let_go()


## Equips the item in Equip-tab [param slot] if the client's checks pass (decomp/spec/items.md "Equipment" 3-6): the
## requirements against the stats without it and without what it would push out (SP 1254, or SP 1288 when only the
## job fails), a free Equip-tab slot for each pushed-out item beyond the one it swaps with (SP 1283); then the move
## to its position goes through the exclusive gate.
## [param destination] is the position aimed at (an equipment-window slot), its own one when 0.
func try_equip(slot: int, destination: int = 0) -> void:
	var tab: int = ItemData.Tab.DECO if current_tab == ItemData.Tab.DECO else ItemData.Tab.EQUIP
	var slots: Dictionary = inventory.get(tab, { })
	var entry: Array = slots.get(slot, [])
	var item: ItemData = Assets.item(int(entry[0])) if not entry.is_empty() else null
	if item == null or stats == null or EquipSlots.get_slot(item.id) == 0:
		return
	if bool(is_battle_locked.call()):
		return
	var cash: bool = tab == ItemData.Tab.DECO
	# A wrong gender, or a drop on a slot that isn't the item's, is refused silently (items.md "Equipping"); a ring
	# may go in any ring slot, a double-click puts it in the first empty one.
	if (
		(destination != 0 and destination not in EquipSlots.get_positions(item.id, cash))
		or not stats.fits_gender(item.id)
	):
		return
	var worn_at: int = destination if destination != 0 else EquipSlots.pick_position(item.id, cash, slots)
	var displaced: Array[int] = EquipSlots.get_displaced(slots, item.id)
	var bonus: Dictionary = EquipSlots.get_bonus(inventory, [worn_at] + displaced)
	if not stats.meets_requirements(item.info, bonus, item.id):
		var job_only: bool = stats.meets_stat_requirements(item.info, bonus, item.id)
		notice_wanted.emit(EQUIP_JOB_FAILED if job_only else EQUIP_STATS_FAILED)
		return
	var free: int = 0
	for index: int in range(1, get_slot_count(ItemData.Tab.EQUIP) + 1):
		if not slots.has(index):
			free += 1
	if displaced.size() > free:
		message_wanted.emit(EQUIP_TAB_FULL)
		return
	var send: Callable = func() -> void:
		if not _can_request():
			return
		gate.pending = true
		# Equipping plays DragEnd (items.md "Equipping"; Phase 3 audit AUD-02).
		Sfx.play(self, DRAG_END_SOUND)
		move_requested.emit(tab, slot, worn_at, 1)
	# A crate item still exchangeable for Aurora Stamps asks first (SP 6261, items.md 10).
	if Aurora.is_exchangeable(entry):
		question_wanted.emit(EQUIP_EXCHANGEABLE, send)
		return
	send.call()


## Uses the item in Use-tab [param slot] if the client's checks pass (decomp/spec/items.md "Using items" 2).
func _try_use(slot: int) -> void:
	var entry: Array = inventory.get(ItemData.Tab.USE, { }).get(slot, [])
	if entry.is_empty():
		return
	var item: ItemData = Assets.item(int(entry[0]))
	if item == null or stats == null:
		return
	# The client's order (items.md "Using items" 2): the map's potion ban (field limit bit 10; no live map has
	# allowedItem lists), the item's level, the cooldown, then the exclusive gate, whose HP > 0 test comes last.
	if item.restores_hp_or_mp() and get_field_limit.call() & MapInfoData.FieldLimit.NO_POTIONS:
		message_wanted.emit(NOT_USABLE_HERE)
		return
	if stats.level < int(item.info.get("reqLevel", 0)):
		message_wanted.emit(LEVEL_TOO_LOW)
		return
	# Return Scroll to My Home: its own checks; the cooldown refusal is the server's (code 15).
	if item.id == HOME_SCROLL:
		_try_home_scroll(slot)
		return
	var now: int = Time.get_ticks_msec()
	if cooldowns.has(get_cooldown_group(item)):
		if now - _last_not_yet_ms >= NOT_YET_REPEAT_MS:
			_last_not_yet_ms = now
			message_wanted.emit(NOT_YET)
		return
	# Return scrolls: a 500 ms gate, then the map checks (items.md "Return scrolls").
	if item.spec.has("moveTo"):
		if not _can_request(REQUEST_GAP_MS):
			return
		var refusal: String = ItemData.get_scroll_target(item, get_map_id.call(), get_map_info.call())[1]
		if not refusal.is_empty():
			notice_wanted.emit(NOT_ON_THIS_MAP if refusal == "map" else CANNOT_GO_THERE)
			return
		_send_use(slot, item.id)
		return
	# A direct cosmetic coupon asks first with its before / after preview (items.md "Beauty" 4); a hair of the other
	# gender or the style already worn does nothing (silent, M).
	if Beauty.is_cosmetic(item):
		if not bool(can_use_cosmetic.call(item)):
			return
		if _can_request(USE_GAP_MS):
			cosmetic_preview_wanted.emit(
				item.id,
				func() -> void:
					_send_use(slot, item.id),
			)
		return
	if ItemData.is_morph_item(item):
		match int(get_morph_refusal.call()):
			MORPH_BUSY:
				notice_wanted.emit(BUSY)
				return
			MORPH_SILENT:
				return
	# A profession kit while its stat runs: "Invalid request." (SP 4845; items.md).
	if TemporaryStats.KIT_STATS.has(item.id) and stats.temporary.has_stat(TemporaryStats.KIT_STATS[item.id]):
		notice_wanted.emit(INVALID_REQUEST)
		return
	if not _can_request(USE_GAP_MS):
		return
	# Summoning sacks: not on field-limit bit 2 maps, then a Yes / No (map allowedItem lists aren't converted).
	if not item.summons.is_empty():
		if get_field_limit.call() & MapInfoData.FieldLimit.NO_SUMMON_SACK:
			notice_wanted.emit(NOT_ON_THIS_MAP)
			return
		question_wanted.emit(
			SUMMON_QUESTION,
			func() -> void:
				_send_use(slot, item.id),
		)
		return
	# The EXP book: up to its maxLevel (a chat line).
	if item.spec.has("exp") and stats.level > int(item.info.get("maxLevel", stats.level)):
		message_wanted.emit(LEVEL_TOO_HIGH)
		return
	# An EXP coupon over a running one asks first (they don't stack).
	if item.spec.has("expBuff") and stats.temporary.has_stat(TemporaryStats.EXP_BUFF_RATE):
		question_wanted.emit(
			EXP_COUPON_QUESTION,
			func() -> void:
				_send_use(slot, item.id),
		)
		return
	_send_use(slot, item.id)


## Return Scroll to My Home (housing.md 3): a 500 ms gate, a citizenship town (SP 6163, chat), not on a Mystic Door
## or return-scroll limited map or in a house (SP 182), and the map on the town's continent (SP 2119).
func _try_home_scroll(slot: int) -> void:
	if not _can_request(REQUEST_GAP_MS):
		return
	var town: int = int(get_citizenship_town.call())
	if town == 0:
		message_wanted.emit(NO_HOUSE)
		return
	var limit: int = int(get_field_limit.call())
	if (
		limit & (MapInfoData.FieldLimit.NO_MYSTIC_DOOR | MapInfoData.FieldLimit.NO_RETURN_SCROLL)
		or bool(is_in_house.call())
	):
		notice_wanted.emit(NOT_ON_THIS_MAP)
		return
	var continent: int = ItemData.get_continent(int(get_map_id.call()))
	if continent < 0 or continent != ItemData.get_continent(Citizenship.TOWN_MAPS[town]):
		notice_wanted.emit(CANNOT_GO_THERE)
		return
	_send_use(slot, HOME_SCROLL)


## Sends the use of the item in [param slot] when the request gate still allows it.
func _send_use(slot: int, item_id: int) -> void:
	var gap: int = (
		REQUEST_GAP_MS if Assets.item(item_id) != null and Assets.item(item_id).spec.has("moveTo") else USE_GAP_MS
	)
	if not _can_request(gap) or int(inventory.get(ItemData.Tab.USE, { }).get(slot, [0])[0]) != item_id:
		return
	gate.pending = true
	use_requested.emit(slot, item_id)


## An item key (decomp/spec/items.md "Using items" 1; ui-windows.md "Keys in play"): uses the first stack of
## [param item_id] in ascending slot order in its tab (Use, Set-up for chairs, Cash: 513 / 568 / Water of Life),
## through the same checks as a double-click; silent when there is none, while dead, and under Dark Sight for
## anything but a stat-change potion. (The 501 effect and 516 emotion items exist in CW's data but none is sold or
## given, so their key types aren't handled.)
func use_item_id(item_id: int) -> void:
	# Silent while dead (ui-windows.md "Keys in play": item keys).
	if stats == null or stats.hp <= 0:
		return
	var tab: int = ItemData.Tab.USE
	if ItemData.is_chair(item_id):
		tab = ItemData.Tab.SETUP
	elif ItemData.get_tab(item_id) == ItemData.Tab.CASH:
		tab = ItemData.Tab.CASH
	var slot: int = _find_first(tab, item_id)
	if slot < 0:
		return
	# Under Dark Sight only stat-change potions work.
	if stats.temporary.has_stat(TemporaryStats.DARK_SIGHT) and not (tab == ItemData.Tab.USE and _is_stat_change(slot)):
		return
	match tab:
		ItemData.Tab.SETUP:
			# The double-click's request; a press while seated does nothing (no standing up).
			chair_requested.emit(item_id)
		ItemData.Tab.CASH:
			_try_cash_item(slot)
		_:
			# Pet food feeds the pet, as a double-click does.
			if Pets.is_food(item_id):
				pet_food_used.emit(slot, item_id)
			elif ScriptItems.is_script_item(Assets.item(item_id)):
				if _can_request(USE_GAP_MS):
					script_item_used.emit(ItemData.Tab.USE, slot, item_id)
			else:
				_try_use(slot)


## The lowest slot of [param tab] holding [param item_id], −1 for none.
func _find_first(tab: int, item_id: int) -> int:
	var slots: Dictionary = inventory.get(tab, { })
	var ordered: Array = slots.keys()
	ordered.sort()
	for slot: int in ordered:
		if int(slots[slot][0]) == item_id:
			return slot
	return -1


## A Cash-tab item's use: a megaphone (Item/Cash/0507: megaphone and super megaphone) opens its dialog when the
## level allows (else SP 2207 in the chat log).
func _try_cash_item(slot: int) -> void:
	var entry: Array = inventory.get(ItemData.Tab.CASH, { }).get(slot, [])
	if entry.is_empty():
		return
	var item_id: int = int(entry[0])
	var item: ItemData = Assets.item(item_id)
	if Palettes.is_palette(item_id):
		start_palette_mode(slot, item_id)
		return
	if PlayerShops.PERMIT_LISTINGS.has(item_id):
		store_permit_used.emit(slot, item_id)
		return
	if BeautyAlbum.FILMS.has(item_id):
		film_used.emit(slot, item_id)
		return
	if Crates.is_crate(item_id):
		crate_used.emit(slot, item_id)
		return
	if (Pets.is_pet(item_id) or item_id in [Pets.NAME_TAG, Pets.WATER_OF_LIFE] or Pets.get_skill_flag(item) != 0):
		pet_item_used.emit(slot, item_id)
		return
	if WeatherItems.is_weather(item):
		weather_requested.emit(slot, item_id)
		return
	if StatReset.is_reset(item_id):
		stat_reset_requested.emit(slot, item_id)
		return
	if item_id == Pets.PREMIUM_FOOD:
		pet_food_used.emit(slot, item_id)
		return
	if item_id == StorageRules.PORTABLE_STORAGE:
		portable_storage_requested.emit(slot)
		return
	if EffectItems.is_effect_item(item_id):
		effect_item_toggled.emit(item_id, slot)
		return
	if ScriptItems.is_script_item(item):
		script_item_used.emit(ItemData.Tab.CASH, slot, item_id)
		return
	if item == null or not Megaphones.is_megaphone(item_id):
		return
	if stats != null and stats.level < int(item.info.get("reqLevel", 0)):
		message_wanted.emit(LEVEL_TOO_LOW)
		return
	if item_id % 10 == Megaphones.KIND_ITEM:
		item_megaphone_requested.emit(slot, item_id)
	else:
		megaphone_requested.emit(slot, item_id)


## How long [param item]'s use cooldown (or its group's) still runs, in ms (0 when it doesn't).
func get_cooldown_left(item: ItemData) -> int:
	if item == null or not cooldowns.has(get_cooldown_group(item)):
		return 0
	return maxi(int(cooldowns[get_cooldown_group(item)][0]) - Time.get_ticks_msec(), 0)


## Whether [param item]'s use cooldown (or its shared group's) still runs.
func is_cooling_down(item: ItemData) -> bool:
	return cooldowns.has(get_cooldown_group(item))


## The id an item's cooldown runs under: its shared group (useCooldownSharedItemID), else its own.
static func get_cooldown_group(item: ItemData) -> int:
	return int(item.info.get("useCooldownSharedItemID", item.id))


func _click_slot(slot: int) -> void:
	var worn: Array = equipment_held.call()
	if _held_slot == 0 and not worn.is_empty():
		# A worn item from the equipment window, taken off onto this slot of its tab.
		release_equipment_held.call()
		if int(worn[0]) == current_tab and not bool(is_battle_locked.call()) and _can_request():
			gate.pending = true
			move_requested.emit(current_tab, int(worn[1]), slot, 1)
		return
	if _held_slot == 0:
		if inventory.get(current_tab, { }).has(slot) and _can_request():
			_held_slot = slot
			GameCursor.dragging = true
			Sfx.play(self, DRAG_START_SOUND)
			# A bindable item can go onto a key while held.
			var carried: Array = KeyDrag.item_binding(int(inventory[current_tab][slot][0]))
			if not carried.is_empty():
				KeyDrag.start(carried, _let_go)
			_show_slots()
		return
	if slot != _held_slot:
		_request(_held_slot, slot, -1)
	_let_go()


## Sends a move or drop, if the request gates allow (decomp/spec/items.md 8).
func _request(source: int, destination: int, count: int) -> void:
	if not _can_request():
		return
	gate.pending = true
	# A drop on the field plays no DragEnd: the drop's own DropItem sound is the only one.
	move_requested.emit(current_tab, source, destination, count)
	_let_go()


## Uses the item in [param source_tab] (Use or Cash) [param scroll_slot] on the worn equip at [param tab] /
## [param equip_position] (items.md "Scrolling" 0-2; the equipment window's slots are CW's only target), in CW's
## order: the drop plays DragEnd, an empty slot does nothing, the dead get SP 93, the exclusive gate refuses
## silently; then anything but a scroll (204xxxx) of the equip's category ((scroll id % 10000) / 100 = (equip id /
## 10000) % 100) gets SP 3960, and an equip level outside the scroll's range SP 4142. The upgrade slots left are the
## server's to check.
func try_scroll(scroll_slot: int, tab: int, equip_position: int, source_tab: int = ItemData.Tab.USE) -> void:
	var scroll_entry: Array = inventory.get(source_tab, { }).get(scroll_slot, [])
	var equip_entry: Array = inventory.get(tab, { }).get(equip_position, [])
	Sfx.play(self, DRAG_END_SOUND)
	if scroll_entry.is_empty() or equip_entry.is_empty():
		return
	if is_dead.call():
		notice_wanted.emit(DEAD)
		return
	if not _can_request():
		return
	var scroll_id: int = int(scroll_entry[0])
	var equip_id: int = int(equip_entry[0])
	var scroll: ItemData = Assets.item(scroll_id)
	var equip: ItemData = Assets.item(equip_id)
	@warning_ignore("integer_division")
	var fits: bool = (
		source_tab == ItemData.Tab.USE and scroll_id / 10000 == Scrolls.SCROLL_PREFIX
		and (scroll_id % 10000) / 100 == (equip_id / 10000) % 100
	)
	if not fits:
		notice_wanted.emit(SCROLL_REFUSED % (scroll.item_name if scroll != null else ""))
		return
	var required: int = int(equip.info.get("reqLevel", 0)) if equip != null else 0
	var low: int = int(scroll.info.get("reqEquipLevelMin", 0)) if scroll != null else 0
	var high: int = int(scroll.info.get("reqEquipLevelMax", 0)) if scroll != null else 0
	if (low > 0 and required < low) or (high > 0 and required > high):
		notice_wanted.emit(SCROLL_LEVEL_REFUSED)
		return
	gate.pending = true
	scroll_requested.emit(scroll_slot, tab, equip_position)


## The exclusive request gate: nothing pending, alive and [param gap_ms] since the server's last answer.
func _can_request(gap_ms: int = REQUEST_GAP_MS) -> bool:
	return gate.can_send(stats == null or stats.hp > 0, gap_ms)


func _let_go() -> void:
	_held_slot = 0
	GameCursor.dragging = false
	if KeyDrag.on_end == _let_go:
		KeyDrag.clear()
	_show_slots()


## The cursor over this window (decomp/spec/ui.md 29): the item-slot hand over a filled slot.
func get_cursor_state(at: Vector2) -> int:
	var slot: int = _get_slot_at(at)
	return GameCursor.ITEM_SLOT if slot != 0 and inventory.get(current_tab, { }).has(slot) else GameCursor.NORMAL


## The slot (1-based, scrolled) under [param at], 0 for none.
func _get_slot_at(at: Vector2) -> int:
	for slot_node: ItemSlot in get_node(SLOTS).get_children():
		if Rect2(slot_node.position, ItemSlot.SLOT_SIZE).has_point(at):
			var slot: int = (get_node(SCROLL_BAR) as UiScrollBar).first * COLUMNS + slot_node.get_index() + 1
			return slot if slot <= _get_slot_count() else 0
	return 0


## The hovered item's tooltip, with the worn item beside it for an equip (none while holding one).
func _update_tool_tip() -> void:
	var slot: int = 0
	if visible and _held_slot == 0 and get_viewport().gui_get_hovered_control() == self:
		slot = _get_slot_at(get_local_mouse_position())
	var entry: Array = inventory.get(current_tab, { }).get(slot, []) if slot != 0 else []
	var key: String = "%d:%d:%s" % [current_tab, slot, str(entry)]
	_tool_tip_key = ItemToolTip.update_hover(
		tool_tip_layer,
		_tool_tips,
		_tool_tip_key,
		key,
		entry,
		inventory,
		stats,
		current_tab == ItemData.Tab.EQUIP,
	)
