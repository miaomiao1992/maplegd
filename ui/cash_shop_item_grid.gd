## A Cash Shop item grid (login-and-channels.md "The Cash Shop window" 6): the cash locker's (2 rows) and the item
## inventory's (3 rows), 6 across over the panel's "canvas:itemSlot" art: slots 38 px apart across and 37 down (the
## art's cells), each item an [ItemSlot] at its cell's top-left (its icon and ItemNo count, by the inventory's rules;
## login-and-channels.md 7), the selected ones under slotEntity/selected, the panel's VScr4 bar a page a step (12
## items in the locker, 18 in the inventory; the wheel too), a tooltip on hover. A click toggles a slot's selection
## (any number; kept by the entry's serial or tab + slot through scrolls, searches, sorts and reloads), a double-click
## asks for the move ([signal activated]). Its nodes are one cell each (a highlight and an item slot), refilled as it
## scrolls.
class_name CashShopItemGrid
extends Control

signal selected(index: int)
signal activated(index: int)

const COLUMNS: int = 6
const PITCH := Vector2(38, 37)
const DOUBLE_CLICK_MS: int = 500
## Where each panel's count starts on its slot.
const LOCKER_COUNT_AT := Vector2(0, 19)
const INVENTORY_COUNT_AT := Vector2(1, 19)

## The shown entries: {"item_id", "count", "data"} in order.
var entries: Array[Dictionary] = []
@export var rows: int = 2
var first_row: int = 0
## The selected entries' keys ([method get_key]) → true.
var selected_keys: Dictionary = { }
## The locker's rule: a count only above 1 at (0, 19); the inventory's: every slot's, even 1 (equipment and pets
## too), at (1, 19) (live 2026-10-24_18-55-25; login-and-channels.md 7).
var hide_single_count: bool = false
var stats: CharacterStats
var _scroll: UiScrollBar
var _last_click_ms: int = -1000000
var _last_click_index: int = -1
var _tips: Array[ItemToolTip] = []
var _tip_key: String = ""
var _hovered: int = -1


## A grid of [param row_count] rows, its bar at [param scroll_at] (from the grid's top-left), [param scroll_length]
## long.
static func create(row_count: int, scroll_at: Vector2, scroll_length: int) -> CashShopItemGrid:
	var grid := CashShopItemGrid.new()
	grid.rows = row_count
	grid.size = Vector2(PITCH.x * COLUMNS - 3, PITCH.y * row_count - 1)
	grid.mouse_filter = Control.MOUSE_FILTER_STOP
	var layout: UiLayoutData = Assets.ui_layout(CashShopStage.UI_NAME)
	var highlight: SpriteData = layout.get_canvas("slotEntity/selected") if layout != null else null
	for cell: int in COLUMNS * row_count:
		var slot := Control.new()
		slot.name = "Slot%d" % cell
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		@warning_ignore("integer_division")
		slot.position = Vector2(PITCH.x * (cell % COLUMNS), PITCH.y * (cell / COLUMNS))
		grid.add_child(slot)
		var mark := TextureRect.new()
		mark.name = "Highlight"
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if highlight != null:
			mark.texture = highlight.texture
			mark.position = -Vector2(highlight.origin)
		mark.visible = false
		slot.add_child(mark)
		var item := ItemSlot.new()
		item.name = "Item"
		slot.add_child(item)
	var bar := UiScrollBar.new()
	bar.name = "Scroll"
	bar.pieces = "VScr4"
	bar.size = Vector2(15, scroll_length)
	bar.position = scroll_at
	grid.add_child(bar)
	return grid


func _ready() -> void:
	_scroll = get_node_or_null(^"Scroll")
	if _scroll == null:
		return
	_scroll.scrolled.connect(
		func(first: int) -> void:
			first_row = first * rows
			refresh(),
	)
	mouse_exited.connect(
		func() -> void:
			_hovered = -1
			_update_tip(),
	)
	set_entries(entries)


## Shows [param new_entries], keeping the selection of those still shown.
func set_entries(new_entries: Array[Dictionary]) -> void:
	entries = new_entries
	@warning_ignore("integer_division")
	var pages: int = maxi((entries.size() + COLUMNS * rows - 1) / (COLUMNS * rows), 1)
	@warning_ignore("integer_division")
	var page: int = clampi(first_row / rows, 0, pages - 1)
	first_row = page * rows
	if _scroll != null:
		_scroll.set_range(pages, 1, page)
	refresh()


## An entry's selection key: its locker serial, else its tab and slot.
static func get_key(entry: Dictionary) -> String:
	return (
		"s%d" % int(entry["serial"])
		if entry.has("serial")
		else "%d:%d" % [int(entry.get("tab", 0)), int(entry.get("slot", 0))]
	)


## The selected entries still shown, in their shown order.
func get_selected_entries() -> Array[Dictionary]:
	var chosen: Array[Dictionary] = []
	for entry: Dictionary in entries:
		if selected_keys.has(get_key(entry)):
			chosen.append(entry)
	return chosen


## Clears the selection (an inventory tab switch).
func clear_selection() -> void:
	selected_keys.clear()
	refresh()


func refresh() -> void:
	for cell: int in COLUMNS * rows:
		var slot: Control = get_node("Slot%d" % cell)
		var index: int = first_row * COLUMNS + cell
		var filled: bool = index < entries.size()
		(slot.get_node(^"Highlight") as CanvasItem).visible = filled and selected_keys.has(get_key(entries[index]))
		var item: ItemSlot = slot.get_node(^"Item")
		item.item_id = int((entries[index] as Dictionary).get("item_id", 0)) if filled else 0
		item.count = int((entries[index] as Dictionary).get("count", 1)) if filled else 0
		item.show_count = item.count > 1 if hide_single_count else true
		item.always_count = not hide_single_count
		item.count_offset = LOCKER_COUNT_AT if hide_single_count else INVENTORY_COUNT_AT
		item.data = (entries[index] as Dictionary).get("data", { }) if filled else { }


func _gui_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null:
		_hovered = _index_at(motion.position)
		_update_tip()
	var click := event as InputEventMouseButton
	if click == null or not click.pressed:
		return
	if click.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var step: int = -1 if click.button_index == MOUSE_BUTTON_WHEEL_UP else 1
		@warning_ignore("integer_division")
		_scroll.set_range(_scroll.total, 1, first_row / rows + step)
		first_row = _scroll.first * rows
		refresh()
		accept_event()
		return
	if click.button_index != MOUSE_BUTTON_LEFT:
		return
	var index: int = _index_at(click.position)
	if index < 0:
		return
	var now: int = Time.get_ticks_msec()
	if index == _last_click_index and now - _last_click_ms < DOUBLE_CLICK_MS:
		_last_click_index = -1
		selected_keys[get_key(entries[index])] = true
		activated.emit(index)
	else:
		_last_click_index = index
		_last_click_ms = now
		var key: String = get_key(entries[index])
		if selected_keys.has(key):
			selected_keys.erase(key)
		else:
			selected_keys[key] = true
	selected.emit(index)
	refresh()
	accept_event()


func _index_at(at: Vector2) -> int:
	if at.x < 0 or at.y < 0 or at.x >= PITCH.x * COLUMNS or at.y >= PITCH.y * rows:
		return -1
	var index: int = (first_row + int(at.y / PITCH.y)) * COLUMNS + int(at.x / PITCH.x)
	return index if index < entries.size() else -1


## The hovered item's tooltip, placed in the stage.
func _update_tip() -> void:
	var host: Control = get_parent_control()
	while host != null and not host is CashShopStage:
		host = host.get_parent_control()
	if host == null:
		return
	var entry: Array = []
	if _hovered >= 0 and _hovered < entries.size():
		var shown: Dictionary = entries[_hovered]
		entry = [int(shown.get("item_id", 0)), int(shown.get("count", 1))]
		if not (shown.get("data", { }) as Dictionary).is_empty():
			entry.append(shown["data"])
	_tip_key = ItemToolTip.update_hover(
		host,
		_tips,
		_tip_key,
		"%d:%s" % [_hovered, str(entry)],
		entry,
		{ },
		stats,
		false,
	)
