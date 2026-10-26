## The channel window (decomp/spec/ui-drawing.md "Channel change", login-and-channels.md "Channel change";
## UI/ChannelChange.img/Channel), on its scene (res://ui/<client>/ChannelWindow.tscn, made by [method build_extras]):
## 572 wide, t (61) + c stretched over N px + s (40), N = max(1, G) with G = max(0, LT.y − 61) + 22 × the cell rows
## past the first + 20; always centered, never saved. The world's art (69 × 20) at (15, 40 − h / 2); the channels as
## 68 × 20 cells at (7 + 70 (i % 8), 66 + 22 ⌊i / 8⌋), each "CH.n" at (+10, centered) cut to 58 px in Arial 11 bold
## white, drawn selected, current (channelCurrent), hover / normal when open, else disabled. BtChange (387, 74 + N),
## BtCancel (498, 74 + N), BtClose (552, 7). A click selects, a double-click changes; Enter changes, Esc closes and
## the arrows move, skipping cells that can't be picked; it drags by its top 22 px. It shows only what the login's
## world list said.
class_name ChannelWindow
extends Control

## The player picked [param channel] to move to.
signal change_requested(channel: int)
signal close_requested

const UI_NAME: String = "ChannelChange"
const SCENE_NAME: String = "ChannelWindow"
const ART: String = "Channel/"
const WIDTH: int = 572
const TOP_HEIGHT: int = 61
const BOTTOM_HEIGHT: int = 40
const COLUMNS: int = 8
const CELL_SIZE := Vector2(68, 20)
const CELL_STEP := Vector2(70, 22)
const CELLS_AT := Vector2(7, 66)
const LABEL_X: int = 10
const LABEL_WIDTH: int = 58
const LABEL_SIZE: int = 11
const LABEL: String = "CH.%d"
const WORLD_X: int = 15
const WORLD_CENTER_Y: int = 40
const CHANGE_X: int = 387
const CANCEL_X: int = 498
## The buttons sit 96 − 22 below the stretch's start (ui-drawing.md).
const BUTTON_Y: int = 74
const CLOSE_AT := Vector2(552, 7)
const DRAG_HEIGHT: float = 22.0
const TOP: NodePath = ^"Top"
const CENTER: NodePath = ^"Center"
const BOTTOM: NodePath = ^"Bottom"
const WORLD: NodePath = ^"World"
const CELLS: NodePath = ^"Cells"
const CHANGE: NodePath = ^"BtChange"
const CANCEL: NodePath = ^"BtCancel"
const CLOSE: NodePath = ^"BtClose"
## Channel status values ([enum LoginServer.ChannelStatus]).
const UNSELECTABLE: int = 1
const CLOSED: int = 2

var _art: UiLayoutData
var _channels: Array = []
var _current: int = -1
var _selected: int = -1
var _hovered: int = -1
var _dragging: bool = false
var _drag_offset := Vector2.ZERO


static func create() -> ChannelWindow:
	var path: String = UiSceneBuilder.get_scene_path(Assets.root, SCENE_NAME)
	if ResourceLoader.exists(path):
		return load(path).instantiate() as ChannelWindow
	var window := ChannelWindow.new()
	window.build_extras()
	return window


## Adds the window's nodes (saved with its scene): the frame (Top, Center, Bottom), the world's art, the cells' layer
## and the three buttons. [method show_channels] sizes it and fills the cells.
func build_extras() -> void:
	var art: UiLayoutData = Assets.ui_layout(UI_NAME)
	for entry: Array in [[TOP, "t"], [CENTER, "c"], [BOTTOM, "s"]]:
		var rect: TextureRect = UiSceneBuilder.make_canvas(art, ART + entry[1])
		rect.name = String(entry[0])
		add_child(rect)
	var world := TextureRect.new()
	world.name = String(WORLD)
	world.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(world)
	var cells := Control.new()
	cells.name = String(CELLS)
	cells.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cells)
	for entry: Array in [[CHANGE, "BtChange"], [CANCEL, "BtCancel"], [CLOSE, "BtClose"]]:
		var button: TextureButton = UiSceneBuilder.make_state_button(art, ART + entry[1])
		button.name = String(entry[0])
		add_child(button)


func _ready() -> void:
	_art = Assets.ui_layout(UI_NAME)
	mouse_filter = Control.MOUSE_FILTER_STOP
	(get_node(CHANGE) as TextureButton).pressed.connect(_change)
	(get_node(CANCEL) as TextureButton).pressed.connect(close_requested.emit)
	(get_node(CLOSE) as TextureButton).pressed.connect(close_requested.emit)


## Shows [param channels] (the world list's: each {"id", "name", "load", "status"}) of world [param world_id], with
## [param current] (0-based) as the channel the character is on, which opens selected (live 2026-10-24: the
## selection draws over the current channel's look and Change is enabled).
func show_channels(world_id: int, channels: Array, current: int) -> void:
	_channels = channels
	_current = current
	_selected = current
	_hovered = -1
	@warning_ignore("integer_division")
	var rows: int = (maxi(channels.size(), 1) - 1) / COLUMNS
	var stretch: int = maxi(1, maxi(0, int(CELLS_AT.y) - TOP_HEIGHT) + int(CELL_STEP.y) * rows + int(CELL_SIZE.y))
	size = Vector2(WIDTH, TOP_HEIGHT + stretch + BOTTOM_HEIGHT)
	var center: TextureRect = get_node(CENTER)
	center.position = Vector2(0, TOP_HEIGHT)
	center.size = Vector2(WIDTH, stretch)
	(get_node(BOTTOM) as Control).position = Vector2(0, TOP_HEIGHT + stretch)
	(get_node(CHANGE) as Control).position = Vector2(CHANGE_X, BUTTON_Y + stretch)
	(get_node(CANCEL) as Control).position = Vector2(CANCEL_X, BUTTON_Y + stretch)
	(get_node(CLOSE) as Control).position = CLOSE_AT
	var world: TextureRect = get_node(WORLD)
	var world_art: SpriteData = _art.get_canvas(ART + "world/%d" % world_id) if _art != null else null
	world.visible = world_art != null
	if world_art != null:
		world.texture = world_art.texture
		world.size = world_art.texture.get_size()
		world.position = Vector2(WORLD_X, WORLD_CENTER_Y - floorf(world.size.y / 2.0))
	_build_cells()
	_refresh()
	# A plain dialog: always centered, never saved (ui.md 177).
	var screen: Vector2 = WindowPlacement.get_screen(self) if get_parent() != null else Vector2(1366, 768)
	position = ((screen - size) / 2.0).floor()


func _build_cells() -> void:
	var layer: Control = get_node(CELLS)
	# Detached at once: the refresh walks the layer's children by index.
	for child: Node in layer.get_children():
		layer.remove_child(child)
		child.queue_free()
	# Antialiased, as live draws it (2026-10-24 screenshot).
	var font: Font = Assets.ui_font(LABEL_SIZE, true, "arial", true)
	for index: int in _channels.size():
		var cell := TextureRect.new()
		cell.name = "Cell%d" % index
		@warning_ignore("integer_division")
		cell.position = CELLS_AT + Vector2(index % COLUMNS * CELL_STEP.x, index / COLUMNS * CELL_STEP.y)
		cell.size = CELL_SIZE
		cell.mouse_filter = Control.MOUSE_FILTER_PASS
		cell.gui_input.connect(_on_cell_input.bind(index))
		cell.mouse_entered.connect(
			func() -> void:
				_hovered = index
				_refresh(),
		)
		cell.mouse_exited.connect(
			func() -> void:
				if _hovered == index:
					_hovered = -1
					_refresh(),
		)
		var label := UiText.new()
		label.font = font
		label.font_size = LABEL_SIZE
		label.color = Color.WHITE
		label.max_width = LABEL_WIDTH
		label.text = LABEL % (int(_channels[index].get("id", index)) + 1)
		var height: float = font.get_height(LABEL_SIZE) if font != null else float(LABEL_SIZE)
		@warning_ignore("integer_division")
		label.position = Vector2(LABEL_X, floorf((CELL_SIZE.y - height) / 2.0))
		cell.add_child(label)
		layer.add_child(cell)


## Whether channel cell [param index] can be picked: open, not unselectable, not the current one.
func can_pick(index: int) -> bool:
	if index < 0 or index >= _channels.size() or index == _current:
		return false
	var status: int = int(_channels[index].get("status", 0))
	return status != UNSELECTABLE and status != CLOSED


func _refresh() -> void:
	var layer: Control = get_node(CELLS)
	for index: int in layer.get_child_count():
		var cell := layer.get_child(index) as TextureRect
		var state: String = "channelDisabled"
		if index == _selected:
			state = "channelSelected"
		elif index == _current:
			state = "channelCurrent"
		elif can_pick(index):
			state = "channelHover" if index == _hovered else "channelNormal"
		var art: SpriteData = _art.get_canvas(ART + state) if _art != null else null
		cell.texture = art.texture if art != null else null


func _on_cell_input(event: InputEvent, index: int) -> void:
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT or not can_pick(index):
		return
	_selected = index
	_refresh()
	if click.double_click:
		_change()


## Change (and Enter, and a double-click): sends only for an open channel other than the current one; otherwise
## nothing happens and the window stays (ui-windows.md 77).
func _change() -> void:
	if _selected >= 0 and _selected != _current and can_pick(_selected):
		change_requested.emit(int(_channels[_selected].get("id", _selected)))


## Modal (ui-windows.md 77): Enter changes, Esc closes, the arrows move the selection (skipping cells that can't be
## picked); no key and no click outside the window goes anywhere else while it shows.
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var outside := event as InputEventMouseButton
	if outside != null and not get_global_rect().has_point(outside.position):
		get_viewport().set_input_as_handled()
		return
	var key := event as InputEventKey
	if key == null:
		return
	if not key.pressed:
		get_viewport().set_input_as_handled()
		return
	match key.keycode:
		KEY_ENTER, KEY_KP_ENTER:
			_change()
		KEY_ESCAPE:
			close_requested.emit()
		KEY_LEFT:
			_move(-1)
		KEY_RIGHT:
			_move(1)
		KEY_UP:
			_move(-COLUMNS)
		KEY_DOWN:
			_move(COLUMNS)
	get_viewport().set_input_as_handled()


## Left / Right ([param step] ±1): the previous / next channel in order, running across rows and wrapping from the
## last to the first and back (live, the user 2026-10-24). Up / Down (±8): a row up or down in the same column,
## wrapping within the column (a short last row is pulled back to the last channel). Cells that can't be picked
## are skipped; with none to go to, the selection stays (ui-windows.md 77).
func _move(step: int) -> void:
	var count: int = _channels.size()
	if count == 0:
		return
	var from: int = _selected if _selected >= 0 else _current
	if absi(step) == 1:
		var index: int = from
		for tried: int in count:
			index = posmod(index + step, count)
			if can_pick(index):
				_select_cell(index)
				return
		return
	var rows: int = ceili(count / float(COLUMNS))
	var column: int = from % COLUMNS
	@warning_ignore("integer_division")
	var row: int = from / COLUMNS
	for tried: int in rows:
		row = posmod(row + signi(step), rows)
		var index: int = mini(row * COLUMNS + column, count - 1)
		if can_pick(index):
			_select_cell(index)
			return


func _select_cell(index: int) -> void:
	_selected = index
	_refresh()


## The hover clears when the mouse leaves the window.
func _notification(what: int) -> void:
	if (
		what == NOTIFICATION_MOUSE_EXIT and _hovered >= 0
		and not get_global_rect().has_point(get_global_mouse_position())
	):
		_hovered = -1
		_refresh()


func _gui_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null and _dragging:
		position = WindowPlacement.drag(self, motion, _drag_offset)
		accept_event()
		return
	var click := event as InputEventMouseButton
	if click == null or click.button_index != MOUSE_BUTTON_LEFT:
		return
	accept_event()
	if not click.pressed:
		_dragging = false
	elif click.position.y < DRAG_HEIGHT:
		_dragging = true
		_drag_offset = click.position
