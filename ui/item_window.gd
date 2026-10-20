## The inventory window (decomp/spec/ui-windows.md "Inventory", UI/Item.img), on the scene [UiSceneBuilder] makes
## from the image (res://ui/<client>/Item.tscn): six tabs, a 5 × 6 grid of the current tab's slots with the Basic
## "VScr4" scroll bar, the item icons with their shadows and counts, and the mesos. The window is dragged by its
## title bar and closed with Basic's "BtClose".
## Measured on live CW screenshots (2026-10-20, UI at 2×): the tabs at (5 + 33 × i, 24), the current one 1 px
## higher in its "enabled" look; each icon at the slot + (0, 32) − its origin over "canvas:shadow" at the slot +
## (3, 26); the count in Basic's "ItemNo" digits at the slot + (0, 20), for every item but pets (equipment shows
## "1"); the mesos in GDI Tahoma 11 black, comma-grouped, ending at "AutoBuild/vector:Meso" x with the cell top at
## its y; "BtClose" at (190, 6). Assumed: the title bar's drag region, the wheel scrolling one row, and the count's
## digits touching (no spacing).
## Moving items (decomp/spec/items.md 7-9): a left click picks an item up (its icon then follows the cursor, its base
## at the cursor + (−16, +16)), a click on another slot of the tab asks the server to move it there (the server
## swaps or merges; nothing is predicted), a click on the same slot puts it back and a click outside the window drops
## it on the field. Requests are 500 ms apart and refused while dead. Equipment, cash items and stars drop as one;
## other stacks ask "How many will you drop?" (1 .. the stack, the whole stack offered). The Coin button asks how
## many mesos to drop (10 .. min(mesos, 10,000); the default isn't known, 10 is assumed).
class_name ItemWindow
extends Control

## The window wants to close (its close button).
signal close_requested
## The window asks the server to move [param tab] slot [param source] to [param destination] (0 drops [param count]
## of it on the field; −1 moves the whole stack).
signal move_requested(tab: int, source: int, destination: int, count: int)
## The window asks the server to drop [param amount] mesos.
signal meso_drop_requested(amount: int)
## The window needs a number (the host shows a [NumberDialog]); [param on_value] gets the answer.
signal number_wanted(prompt: String, default: int, low: int, high: int, on_value: Callable)

const UI_NAME: String = "Item"
## The only image pieces CW draws (the rest are leftovers or drawn by this script).
const SHOWN: Array[String] = ["backgrnd", "AutoBuild"]
const TABS_ENABLED: String = "Tab/enabled"
const TABS_DISABLED: String = "Tab/disabled"
const TAB_POSITION := Vector2(5, 24)
const TAB_PITCH: int = 33
const TAB_RAISE: int = 1
## The grid (decomp/spec/ui-windows.md 2): slot (col, row) at (8 + 36·col, 50 + 34·row), 32 × 32.
const COLUMNS: int = 5
const ROWS: int = 6
const SLOT_ORIGIN := Vector2(8, 50)
const SLOT_PITCH := Vector2(36, 34)
const SLOT_SIZE := Vector2(32, 32)
const ICON_BASE := Vector2(0, 32)
const SHADOW: String = "canvas:shadow"
const SHADOW_OFFSET := Vector2(3, 26)
const COUNT_DIGITS: String = "ItemNo"
const COUNT_OFFSET := Vector2(0, 20)
## Pets (500xxxx) show no count.
const PET_PREFIX: int = 500
const SCROLL_AT: String = "AutoBuild/scroll:slot/lt"
const SCROLL_LENGTH: int = 202
const SCROLL_BAR: String = "VScr4"
const MESO_AT: String = "AutoBuild/vector:Meso"
const MESO_FONT_SIZE: int = 11
const MESO_FONT_FACE: String = "tahoma"
const MESO_COLOR := Color.BLACK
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
## A window edge this close to a screen edge snaps to it after a drag (decomp/spec/ui.md 9).
const SNAP_DISTANCE: float = 10.0
## StringPool 1315 and 1102.
const DROP_COUNT_PROMPT: String = "How many will you drop?"
const MESO_DROP_PROMPT: String = \
		"How many will you drop? (A portion of the amount may be lost if picked up by another user.)"
## Meso drops (decomp/spec/items.md 10).
const MESO_DROP_MIN: int = 10
const MESO_DROP_MAX: int = 10000
const COIN_BUTTON: String = "AutoBuild/button:Coin"

@export var layout: UiLayoutData
## Tab → slot (1-based) → [item id, count], shared with the field; and the stats holding the mesos.
var inventory: Dictionary[int, Dictionary] = {}
var stats: CharacterStats
var current_tab: int = ItemData.Tab.EQUIP

var _basic: UiLayoutData
var _slots := Control.new()
var _tabs := Control.new()
var _meso := Control.new()
var _scroll_bar := UiScrollBar.new()
var _meso_font: Font
var _dragging: bool = false
var _drag_offset := Vector2.ZERO
## The slot whose item is held (0 for none), in [member current_tab].
var _held_slot: int = 0
var _held := Control.new()
var _last_request_ms: int = -REQUEST_GAP_MS


## An inventory window for the current client: its saved scene, else one built from the converted image.
static func create() -> ItemWindow:
	var path: String = UiSceneBuilder.get_scene_path(Assets.root, UI_NAME)
	var window: ItemWindow = load(path).instantiate() as ItemWindow if ResourceLoader.exists(path) \
			else ItemWindow.new()
	if window.layout == null:
		window.layout = Assets.ui_layout(UI_NAME)
	return window


func _ready() -> void:
	if layout == null:
		return
	if get_child_count() == 0:
		UiSceneBuilder.build(layout, self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	position = DEFAULT_POSITION
	var background: SpriteData = layout.get_canvas("backgrnd")
	if background != null:
		size = background.texture.get_size()
	for child: Node in get_children():
		var item := child as CanvasItem
		if item != null:
			item.visible = SHOWN.has(String(child.name))
	_basic = Assets.ui_layout("Basic")
	_meso_font = Assets.ui_font(MESO_FONT_SIZE, false, MESO_FONT_FACE)
	for layer: Control in [_slots, _tabs, _meso]:
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.size = size
		add_child(layer)
	_slots.draw.connect(_draw_slots)
	_tabs.draw.connect(_draw_tabs)
	_meso.draw.connect(_draw_meso)
	if _basic != null:
		_scroll_bar.set_pieces(_basic, SCROLL_BAR)
		_add_close_button()
	_scroll_bar.position = Vector2(layout.get_vector(SCROLL_AT))
	_scroll_bar.size.y = SCROLL_LENGTH
	_scroll_bar.scrolled.connect(func(_first: int) -> void: _slots.queue_redraw())
	add_child(_scroll_bar)
	_held.top_level = true
	_held.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_held.draw.connect(_draw_held)
	add_child(_held)
	var coin: TextureButton = get_node_or_null(UiSceneBuilder.get_node_path(COIN_BUTTON)) as TextureButton
	if coin != null:
		coin.pressed.connect(_ask_meso_drop)
	refresh()


func _add_close_button() -> void:
	# Basic's buttons are plain state nodes (not "button:" widgets): each state converts as a one-frame animation.
	var close := TextureButton.new()
	for entry: Array in [["normal", "texture_normal"], ["pressed", "texture_pressed"],
			["mouseOver", "texture_hover"], ["disabled", "texture_disabled"]]:
		var look: SpriteAnimationData = _basic.get_animation("%s/%s" % [CLOSE_BUTTON, entry[0]])
		if look != null and not look.frames.is_empty():
			close.set(entry[1], look.frames[0].texture)
	close.position = CLOSE_POSITION
	close.pressed.connect(close_requested.emit)
	add_child(close)


## Redraws everything from [member inventory] and [member stats]; a held item that is gone is let go.
func refresh() -> void:
	if _held_slot != 0 and not inventory.get(current_tab, {}).has(_held_slot):
		_held_slot = 0
	_held.queue_redraw()
	var rows: int = ceili(float(_get_slot_count()) / COLUMNS)
	_scroll_bar.set_range(rows, ROWS, _scroll_bar.first)
	_slots.queue_redraw()
	_tabs.queue_redraw()
	_meso.queue_redraw()


func select_tab(tab: int) -> void:
	if tab == current_tab or _held_slot != 0:
		return
	current_tab = tab
	_scroll_bar.set_range(_scroll_bar.total, ROWS, 0)
	refresh()


## Slots per tab (decomp/spec/ui-windows.md 3: from the character data; every tab starts with 30).
func _get_slot_count() -> int:
	return Inventory.SLOTS_PER_TAB


func _draw_tabs() -> void:
	for tab: int in ItemData.Tab.values():
		var index: int = tab - ItemData.Tab.EQUIP
		var current: bool = tab == current_tab
		var sprite: SpriteData = layout.get_canvas("%s/%d" % [TABS_ENABLED if current else TABS_DISABLED, index])
		if sprite != null:
			var raise: int = TAB_RAISE if current else 0
			_tabs.draw_texture(sprite.texture, TAB_POSITION + Vector2(TAB_PITCH * index, -raise))


func _draw_slots() -> void:
	var slots: Dictionary = inventory.get(current_tab, {})
	var shadow: SpriteData = layout.get_canvas(SHADOW)
	var first_slot: int = _scroll_bar.first * COLUMNS + 1
	for index: int in COLUMNS * ROWS:
		var slot: int = first_slot + index
		if not slots.has(slot):
			continue
		@warning_ignore("integer_division")
		var at: Vector2 = SLOT_ORIGIN + SLOT_PITCH * Vector2(index % COLUMNS, index / COLUMNS)
		var item_id: int = int(slots[slot][0])
		if shadow != null:
			_slots.draw_texture(shadow.texture, at + SHADOW_OFFSET)
		var icon: SpriteData = _get_icon(item_id)
		# The held item's slot shows only its shadow and count (assumed).
		if icon != null and slot != _held_slot:
			_slots.draw_texture(icon.texture, at + ICON_BASE - Vector2(icon.origin))
		@warning_ignore("integer_division")
		if item_id / 10000 != PET_PREFIX:
			_draw_count(str(int(slots[slot][1])), at + COUNT_OFFSET)


static func _get_icon(item_id: int) -> SpriteData:
	var item: ItemData = Assets.item(item_id)
	if item == null or item.icon == null or item.icon.frames.is_empty():
		return null
	return item.icon.frames[0]


func _draw_held() -> void:
	if _held_slot == 0:
		return
	var icon: SpriteData = _get_icon(int(inventory[current_tab][_held_slot][0]))
	if icon != null:
		var base: Vector2 = _held.get_global_mouse_position() + HELD_OFFSET
		_held.draw_texture(icon.texture, base - Vector2(icon.origin))


func _process(_delta: float) -> void:
	if _held_slot != 0:
		_held.queue_redraw()


func _draw_count(text: String, at: Vector2) -> void:
	if _basic == null:
		return
	var x: float = at.x
	for digit: String in text:
		var sprite: SpriteData = _basic.get_canvas("%s/%s" % [COUNT_DIGITS, digit])
		if sprite == null:
			continue
		_slots.draw_texture(sprite.texture, Vector2(x, at.y) - Vector2(sprite.origin))
		x += sprite.texture.get_width()


func _draw_meso() -> void:
	if _meso_font == null or stats == null:
		return
	var text: String = _group_digits(stats.meso)
	var at := Vector2(layout.get_vector(MESO_AT))
	var width: float = _meso_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, MESO_FONT_SIZE).x
	_meso.draw_string(_meso_font, Vector2(at.x - width, at.y + _meso_font.get_ascent(MESO_FONT_SIZE)), text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, MESO_FONT_SIZE, MESO_COLOR)


## [param value] with commas every three digits ("97,097").
static func _group_digits(value: int) -> String:
	var text: String = str(absi(value))
	var grouped: String = ""
	while text.length() > 3:
		grouped = "," + text.right(3) + grouped
		text = text.left(-3)
	return ("-" if value < 0 else "") + text + grouped


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.pressed:
		match button.button_index:
			MOUSE_BUTTON_LEFT:
				var tab: int = _get_tab_at(button.position)
				var slot: int = _get_slot_at(button.position)
				if tab != 0:
					select_tab(tab)
				elif slot != 0:
					_click_slot(slot)
				elif DRAG_REGION.has_point(button.position):
					_dragging = true
					_drag_offset = button.position
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				var step: int = -1 if button.button_index == MOUSE_BUTTON_WHEEL_UP else 1
				_scroll_bar.set_range(_scroll_bar.total, ROWS, _scroll_bar.first + step)
				_slots.queue_redraw()
		accept_event()
	elif button != null and button.button_index == MOUSE_BUTTON_LEFT:
		_dragging = false
	var motion := event as InputEventMouseMotion
	if motion != null and _dragging:
		_move_to(position + motion.position - _drag_offset)


## A click outside the window while holding an item drops it on the field (a click on another window would hand it
## to that window; there are none yet).
func _input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if _held_slot == 0 or button == null or not button.pressed or button.button_index != MOUSE_BUTTON_LEFT:
		return
	if get_global_rect().has_point(get_global_mouse_position()):
		return
	var entry: Array = inventory[current_tab][_held_slot]
	@warning_ignore("integer_division")
	var rechargeable: bool = int(entry[0]) / 10000 == RECHARGEABLE_PREFIX
	var single: bool = current_tab == ItemData.Tab.EQUIP or current_tab >= ItemData.Tab.CASH or rechargeable
	get_viewport().set_input_as_handled()
	if single or int(entry[1]) <= 1:
		_request(_held_slot, 0, 1)
		return
	var slot: int = _held_slot
	_let_go()
	number_wanted.emit(DROP_COUNT_PROMPT, int(entry[1]), 1, int(entry[1]),
			func(count: int) -> void: _request(slot, 0, count))


func _ask_meso_drop() -> void:
	if stats == null or stats.meso < MESO_DROP_MIN or not _can_request():
		return
	number_wanted.emit(MESO_DROP_PROMPT, MESO_DROP_MIN, MESO_DROP_MIN, mini(stats.meso, MESO_DROP_MAX),
			func(amount: int) -> void:
				if _can_request():
					_last_request_ms = Time.get_ticks_msec()
					meso_drop_requested.emit(amount))


func _click_slot(slot: int) -> void:
	if _held_slot == 0:
		if inventory.get(current_tab, {}).has(slot) and _can_request():
			_held_slot = slot
			_slots.queue_redraw()
			_held.queue_redraw()
		return
	if slot != _held_slot:
		_request(_held_slot, slot, -1)
	_let_go()


## Sends a move or drop, if the request gates allow (decomp/spec/items.md 8).
func _request(source: int, destination: int, count: int) -> void:
	if not _can_request():
		return
	_last_request_ms = Time.get_ticks_msec()
	move_requested.emit(current_tab, source, destination, count)
	_let_go()


func _can_request() -> bool:
	return Time.get_ticks_msec() - _last_request_ms >= REQUEST_GAP_MS and (stats == null or stats.hp > 0)


func _let_go() -> void:
	_held_slot = 0
	_slots.queue_redraw()
	_held.queue_redraw()


## The slot (1-based, scrolled) under [param at], 0 for none.
func _get_slot_at(at: Vector2) -> int:
	var local: Vector2 = at - SLOT_ORIGIN
	if local.x < 0.0 or local.y < 0.0:
		return 0
	var column: int = int(local.x / SLOT_PITCH.x)
	var row: int = int(local.y / SLOT_PITCH.y)
	var in_gap: bool = fmod(local.x, SLOT_PITCH.x) >= SLOT_SIZE.x or fmod(local.y, SLOT_PITCH.y) >= SLOT_SIZE.y
	if column >= COLUMNS or row >= ROWS or in_gap:
		return 0
	var slot: int = (_scroll_bar.first + row) * COLUMNS + column + 1
	return slot if slot <= _get_slot_count() else 0


## Moves the window, kept on the screen like the client clamps saved positions (decomp/spec/ui.md 10: x in
## −5..W − 16, y in −5..H − 16), with an edge within [constant SNAP_DISTANCE] of a screen edge snapped to it.
func _move_to(target: Vector2) -> void:
	var parent := get_parent() as Control
	var screen: Vector2 = parent.size if parent != null else get_viewport_rect().size
	var at := Vector2(clampf(target.x, -5.0, screen.x - 16.0), clampf(target.y, -5.0, screen.y - 16.0)).round()
	if absf(at.x) <= SNAP_DISTANCE:
		at.x = 0.0
	elif absf(screen.x - (at.x + size.x)) <= SNAP_DISTANCE:
		at.x = screen.x - size.x
	if absf(at.y) <= SNAP_DISTANCE:
		at.y = 0.0
	elif absf(screen.y - (at.y + size.y)) <= SNAP_DISTANCE:
		at.y = screen.y - size.y
	position = at


## The tab under [param at], 0 for none.
func _get_tab_at(at: Vector2) -> int:
	for tab: int in ItemData.Tab.values():
		var index: int = tab - ItemData.Tab.EQUIP
		var rect := Rect2(TAB_POSITION + Vector2(TAB_PITCH * index, -TAB_RAISE), Vector2(TAB_PITCH, 19))
		if rect.has_point(at):
			return tab
	return 0
