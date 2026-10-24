## A Cash Shop item grid (login-and-channels.md "The Cash Shop window" 6): the cash locker's (2 rows) and the item
## inventory's (3 rows), 6 across over the panel's "canvas:itemSlot" art: slots 38 px apart across and 37 down (the
## art's cells), each item's icon at its cell's top-left with its count at (0, cell height − 16) when more than 1
## (login-and-channels.md 7; CW draws ItemNo digits, the clone Arial 11), the selected one under slotEntity/selected,
## the panel's VScr4 bar a row a step (the wheel too), a tooltip on hover.
## A click selects, a double-click asks for the move ([signal activated]). Its nodes are one slot each (a highlight, an
## icon and a count), refilled as it scrolls.
class_name CashShopItemGrid
extends Control

signal selected(index: int)
signal activated(index: int)

const COLUMNS: int = 6
const PITCH := Vector2(38, 37)
const ICON_INSET := Vector2.ZERO
const COUNT_AT := Vector2(0, 21)
const COUNT_SIZE: int = 11
const DOUBLE_CLICK_MS: int = 500

## The shown entries: {"item_id", "count", "data"} in order.
var entries: Array[Dictionary] = []
@export var rows: int = 2
var first_row: int = 0
var selected_index: int = -1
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
		var icon := TextureRect.new()
		icon.name = "Icon"
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(icon)
		var count := UiText.new()
		count.name = "Count"
		count.font = Assets.ui_font(COUNT_SIZE)
		count.font_size = COUNT_SIZE
		count.color = Color.BLACK
		count.position = COUNT_AT
		count.size = Vector2(34, COUNT_SIZE + 4)
		slot.add_child(count)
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
	_scroll.scrolled.connect(func(first: int) -> void:
		first_row = first
		refresh())
	mouse_exited.connect(func() -> void:
		_hovered = -1
		_update_tip())
	set_entries(entries)


## Shows [param new_entries].
func set_entries(new_entries: Array[Dictionary]) -> void:
	entries = new_entries
	if selected_index >= entries.size():
		selected_index = -1
	@warning_ignore("integer_division")
	var total_rows: int = (entries.size() + COLUMNS - 1) / COLUMNS
	first_row = clampi(first_row, 0, maxi(total_rows - rows, 0))
	if _scroll != null:
		_scroll.set_range(total_rows, rows, first_row)
	refresh()


## The selected entry ({} for none).
func get_selected() -> Dictionary:
	return entries[selected_index] if selected_index >= 0 and selected_index < entries.size() else {}


func refresh() -> void:
	for cell: int in COLUMNS * rows:
		var slot: Control = get_node("Slot%d" % cell)
		var index: int = first_row * COLUMNS + cell
		var filled: bool = index < entries.size()
		(slot.get_node(^"Highlight") as CanvasItem).visible = filled and index == selected_index
		var icon: TextureRect = slot.get_node(^"Icon")
		var count: UiText = slot.get_node(^"Count")
		icon.visible = filled
		count.visible = filled
		if not filled:
			continue
		var entry: Dictionary = entries[index]
		var art: SpriteData = ItemSlot.get_icon(int(entry.get("item_id", 0)))
		icon.texture = art.texture if art != null else null
		if art != null:
			icon.size = art.texture.get_size()
			icon.position = ICON_INSET + ItemSlot.ICON_BASE - Vector2(art.origin)
		var amount: int = int(entry.get("count", 1))
		count.text = str(amount) if amount > 1 else ""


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
		_scroll.set_range(_scroll.total, rows, first_row + step)
		first_row = _scroll.first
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
		activated.emit(index)
		_last_click_index = -1
	else:
		_last_click_index = index
		_last_click_ms = now
	selected_index = index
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
		if not (shown.get("data", {}) as Dictionary).is_empty():
			entry.append(shown["data"])
	_tip_key = ItemToolTip.update_hover(host, _tips, _tip_key, "%d:%s" % [_hovered, str(entry)], entry, {}, stats, false)
