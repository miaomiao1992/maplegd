## Home Decoration (decomp/spec/housing.md 16; UI/Housing.img/HomeDecoration, 179 × 476): STORED DECO, the Set Up tab's
## furniture as a 4-column grid (9, 46)–(149, 150) (32 × 32 icons, 36 × 34 apart, 3 rows; the count shown = held +
## saved − placed, over 1 in ItemNo digits at the cell + (0, 20)); PLACED DECO (12, 161) with "%d/%d" right-aligned at
## (149, 161) and its grid (9, 178)–(149, 244) (2 rows); PLACED FUNCTIONAL (12, 272) with the Storage / Training /
## Crafting Station counts at y 292 / 311 / 330 (right at 149) and its grid (9, 353)–(149, 419). Placed cells have a
## delete button at the cell + (24, −2); the selected cell a 1 px #FFFF00 border. Texts Arial 11 #24476B (the section
## titles bold, assumed). Remove All (decor (9, 247), functional (9, 422)), the expand buttons (the registrar), Save
## (39, 450), Cancel (107, 450) and the close button at (160, 7). It is dragged by its title strip (the top
## [constant DRAG_HEIGHT] px, assumed like the other windows'). Its scene
## (res://ui/<client>/HomeDecorationWindow.tscn, made by [method build_extras]) holds the art, the titles and counts,
## the three grids' cells (icon, count digits, selection border), the scroll bars, the buttons and each placed cell's
## delete button.
class_name HomeDecorationWindow
extends MapleWindow

signal stored_picked(item_id: int)
signal placed_picked(serial_index: int)
signal placed_deleted(serial_index: int)
signal remove_all_requested(functional: bool)
signal expand_requested(category: int)
signal save_requested
signal cancel_requested

const UI_NAME: String = "Housing"
const SCENE_NAME: String = "HomeDecorationWindow"
const ROOT: String = "HomeDecoration/"
const TEXT_COLOR := UiColors.TEXT_DARK
const SELECTED_COLOR := Color8(0xFF, 0xFF, 0x00)
const FONT_SIZE: int = 11
const COLUMNS: int = 4
const CELL_PITCH := Vector2(36, 34)
const CELL_SIZE := Vector2(32, 32)
const DELETE_AT := Vector2(24, -2)
const COUNT_DIGITS: int = 4
const DRAG_HEIGHT: float = 20.0
const TITLES: Array[Array] = [
	["STORED DECO", "vector:posSecStoredDeco"],
	["PLACED DECO", "vector:posSecPlacedDeco"],
	["PLACED FUNCTIONAL", "vector:posSecPlacedFunc"],
]
const FUNCTIONAL_ROWS: Array[Array] = [
	["Storage", "vector:posStorage", "vector:posStorageCount", 1],
	["Training", "vector:posTraining", "vector:posTrainingCount", 2],
	["Crafting Station", "vector:posCraftingStation", "vector:posCraftingCount", 3],
]
const EXPAND_BUTTONS: Array[Array] = [
	["expandDeco", 0],
	["expandStorage", 1],
	["expandTraining", 2],
	["expandCrafting", 3],
]
## The grids: key, node name, the art's name for its vectors, its scroll bar and its rows.
const GRIDS: Array[Array] = [
	["stored", "Stored", "Stored", "scroll:scrollStored", 3],
	["deco", "Deco", "PlacedDeco", "scroll:scrollPlacedDeco", 2],
	["functional", "Functional", "PlacedFunc", "scroll:scrollPlacedFunc", 2],
]
const DECO_COUNT: NodePath = ^"Content/DecoCount"
const CLOSE: NodePath = ^"BtClose"

## [item id, count] the Set Up tab offers, the placed pieces (index → piece) and the limits.
var stored: Array = []
var placed_pieces: Array = []
var limits: Array = Housing.START_LIMITS.duplicate()
var selected: int = -1
var _layout: UiLayoutData
var _grids: Dictionary[String, Dictionary] = { }
var _remove_buttons: Dictionary[String, TextureButton] = { }
var _tips: Array[ItemToolTip] = []
var _tip_key: String = ""


func _init() -> void:
	drag_height = DRAG_HEIGHT


static func create() -> HomeDecorationWindow:
	var window := UiSceneBuilder.instantiate(SCENE_NAME) as HomeDecorationWindow
	if window != null:
		return window
	window = HomeDecorationWindow.new()
	window.build_extras()
	return window


## Adds the window's nodes (saved with its scene): the background; the titles, counts and grid cells; the scroll
## bars, buttons and close button; the placed grids' delete buttons.
func build_extras() -> void:
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	if layout == null:
		return
	var background: TextureRect = UiSceneBuilder.make_canvas(layout, ROOT + "backgrnd")
	background.name = "Background"
	add_child(background)
	size = background.size
	var content := Control.new()
	content.name = "Content"
	content.size = size
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(content)
	for index: int in TITLES.size():
		content.add_child(
			_make_text(
				"Title%d" % index,
				Vector2(layout.get_vector(ROOT + str(TITLES[index][1]))),
				str(TITLES[index][0]),
				true,
			)
		)
	content.add_child(
		_make_text(String(DECO_COUNT).get_file(), Vector2(layout.get_vector(ROOT + "vector:posCountPlacedDeco")))
	)
	for index: int in FUNCTIONAL_ROWS.size():
		var row: Array = FUNCTIONAL_ROWS[index]
		content.add_child(
			_make_text("Functional%d" % index, Vector2(layout.get_vector(ROOT + str(row[1]))), str(row[0]))
		)
		content.add_child(_make_text("FunctionalCount%d" % index, Vector2(layout.get_vector(ROOT + str(row[2])))))
	for grid: Array in GRIDS:
		var grid_node := Control.new()
		grid_node.name = str(grid[1])
		grid_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
		grid_node.position = Vector2(layout.get_vector(ROOT + "vector:posGrid%s_lt" % grid[2]))
		content.add_child(grid_node)
		for cell: int in int(grid[4]) * COLUMNS:
			grid_node.add_child(_make_cell(cell))
	for grid: Array in GRIDS:
		var scroll := UiScrollBar.new()
		scroll.name = "%sScroll" % grid[1]
		scroll.pieces = "VScr4"
		scroll.position = Vector2(layout.get_vector(ROOT + str(grid[3]) + "/lt"))
		scroll.size = Vector2(15, int(layout.get_value(ROOT + str(grid[3]) + "/length", 66)))
		add_child(scroll)
	var button_names: Array[String] = ["save", "cancel", "removeAllDeco", "removeAllFunctional"]
	for entry: Array in EXPAND_BUTTONS:
		button_names.append(str(entry[0]))
	for button_name: String in button_names:
		var button: TextureButton = UiSceneBuilder.make_button(layout, ROOT + "button:" + button_name)
		button.name = button_name
		add_child(button)
	var close: TextureButton = UiSceneBuilder.make_state_button(Assets.ui_layout("Basic"), "BtClose")
	close.name = String(CLOSE)
	close.position = Vector2(layout.get_vector(ROOT + "vector:exitbutton"))
	add_child(close)
	for grid: Array in GRIDS.slice(1):
		var lt := Vector2(layout.get_vector(ROOT + "vector:posGrid%s_lt" % grid[2]))
		for cell: int in int(grid[4]) * COLUMNS:
			var button: TextureButton = UiSceneBuilder.make_button(layout, ROOT + "button:delete")
			button.name = "Delete%s%d" % [grid[1], cell]
			button.position = lt + _cell_offset(cell) + DELETE_AT
			button.visible = false
			add_child(button)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_layout = Assets.ui_layout(UI_NAME)
	if _layout == null:
		return
	for grid: Array in GRIDS:
		var key: String = grid[0]
		var scroll: UiScrollBar = get_node("%sScroll" % grid[1])
		scroll.scrolled.connect(
			func(first: int) -> void:
				_grids[key]["first"] = first
				refresh(),
		)
		_grids[key] = {
			"node": get_node("Content/" + str(grid[1])),
			"name": grid[1],
			"rows": int(grid[4]),
			"first": 0,
			"scroll": scroll,
		}
	var actions: Dictionary[String, Callable] = {
		"save": func() -> void:
			save_requested.emit(),
		"cancel": func() -> void:
			cancel_requested.emit(),
		"removeAllDeco": func() -> void:
			remove_all_requested.emit(false),
		"removeAllFunctional": func() -> void:
			remove_all_requested.emit(true),
	}
	for entry: Array in EXPAND_BUTTONS:
		var category: int = entry[1]
		actions[str(entry[0])] = func() -> void:
			expand_requested.emit(category)
	for button_name: String in actions:
		var button: TextureButton = get_node(button_name)
		button.pressed.connect(actions[button_name])
		_remove_buttons[button_name] = button
	var close: TextureButton = get_node(CLOSE)
	close.pressed.connect(
		func() -> void:
			cancel_requested.emit(),
	)
	for key: String in ["deco", "functional"]:
		for cell: int in int(_grids[key]["rows"]) * COLUMNS:
			_get_delete_button(key, cell).pressed.connect(_on_delete.bind(key, cell))
	refresh()


func set_contents(new_stored: Array, new_placed: Array, new_limits: Array, new_selected: int) -> void:
	stored = new_stored
	placed_pieces = new_placed
	limits = new_limits
	selected = new_selected
	refresh()


func refresh() -> void:
	if _layout == null:
		return
	var lists: Dictionary = _get_lists()
	# Remove All is gray while nothing of its kind is placed (live).
	_remove_buttons["removeAllDeco"].disabled = (lists["deco"] as Array).is_empty()
	_remove_buttons["removeAllFunctional"].disabled = (lists["functional"] as Array).is_empty()
	# An expand button is enabled while its category can still grow (housing.md 18).
	for entry: Array in EXPAND_BUTTONS:
		var category: int = entry[1]
		_remove_buttons[str(entry[0])].disabled = (
			category >= limits.size() or int(limits[category]) >= int(Housing.EXPANSIONS[category]["max"])
		)
	for key: String in _grids:
		var grid: Dictionary = _grids[key]
		var count: int = (lists[key] as Array).size()
		@warning_ignore("integer_division")
		var total_rows: int = (count + COLUMNS - 1) / COLUMNS
		(
			grid["scroll"] as UiScrollBar
		).set_range(maxi(total_rows, int(grid["rows"])), int(grid["rows"]), int(grid["first"]))
		grid["first"] = (grid["scroll"] as UiScrollBar).first
		for cell: int in int(grid["rows"]) * COLUMNS:
			var index: int = int(grid["first"]) * COLUMNS + cell
			_update_cell(key, cell, index, lists[key])
			if key != "stored":
				_get_delete_button(key, cell).visible = index < count
	_update_counts(lists)


## {"stored": [stored index…], "deco": [placed index…], "functional": [placed index…]}.
func _get_lists() -> Dictionary:
	var deco: Array = []
	var functional: Array = []
	for index: int in placed_pieces.size():
		var category: int = Housing.get_category(int((placed_pieces[index] as Dictionary)["item"]))
		if category == Housing.CATEGORY_DECOR:
			deco.append(index)
		elif category >= 0:
			functional.append(index)
	return { "stored": range(stored.size()), "deco": deco, "functional": functional }


static func _cell_offset(cell: int) -> Vector2:
	@warning_ignore("integer_division")
	return Vector2(CELL_PITCH.x * (cell % COLUMNS), CELL_PITCH.y * (cell / COLUMNS))


func _cell_at(grid: Dictionary, cell: int) -> Vector2:
	return (grid["node"] as Control).position + _cell_offset(cell)


static func _make_text(text_name: String, at: Vector2, text: String = "", bold: bool = false) -> UiText:
	var line := UiText.new()
	line.name = text_name
	line.font = Assets.ui_font(FONT_SIZE, bold)
	line.font_size = FONT_SIZE
	line.color = TEXT_COLOR
	line.position = at
	line.text = text
	return line


## Grid cell [param cell]: the icon, the count's ItemNo digits and the selection border.
static func _make_cell(cell: int) -> Control:
	var cell_node := Control.new()
	cell_node.name = "Cell%d" % cell
	cell_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell_node.position = _cell_offset(cell)
	var icon := TextureRect.new()
	icon.name = "Icon"
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell_node.add_child(icon)
	var digits := Control.new()
	digits.name = "Count"
	digits.mouse_filter = Control.MOUSE_FILTER_IGNORE
	digits.position = ItemSlot.COUNT_OFFSET
	cell_node.add_child(digits)
	for index: int in COUNT_DIGITS:
		var digit := TextureRect.new()
		digit.name = "Digit%d" % index
		digit.mouse_filter = Control.MOUSE_FILTER_IGNORE
		digits.add_child(digit)
	var border := ReferenceRect.new()
	border.name = "Selected"
	border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	border.editor_only = false
	border.border_color = SELECTED_COLOR
	border.border_width = 1.0
	border.size = CELL_SIZE
	border.visible = false
	cell_node.add_child(border)
	return cell_node


func _get_delete_button(key: String, cell: int) -> TextureButton:
	return get_node("Delete%s%d" % [_grids[key]["name"], cell])


## Cell [param cell] of grid [param key] showing entry [param index] of [param list] (empty past its end).
func _update_cell(key: String, cell: int, index: int, list: Array) -> void:
	var cell_node: Control = (_grids[key]["node"] as Control).get_child(cell)
	cell_node.visible = index < list.size()
	if not cell_node.visible:
		return
	var item_id: int
	var count: int = 1
	if key == "stored":
		item_id = int((stored[index] as Array)[0])
		count = int((stored[index] as Array)[1])
	else:
		item_id = int((placed_pieces[int(list[index])] as Dictionary)["item"])
	var icon: SpriteData = ItemSlot.get_icon(item_id)
	var icon_rect: TextureRect = cell_node.get_node(^"Icon")
	icon_rect.visible = icon != null
	if icon != null:
		icon_rect.texture = icon.texture
		icon_rect.position = ItemSlot.ICON_BASE - Vector2(icon.origin)
		icon_rect.size = icon.texture.get_size()
	_update_count(cell_node.get_node(^"Count"), count)
	(cell_node.get_node(^"Selected") as CanvasItem).visible = key != "stored" and int(list[index]) == selected


## [param count] in Basic's ItemNo digits when over 1.
func _update_count(digits: Control, count: int) -> void:
	var basic: UiLayoutData = Assets.ui_layout("Basic")
	var text: String = str(count) if count > 1 else ""
	var x: float = 0.0
	for index: int in digits.get_child_count():
		var rect: TextureRect = digits.get_child(index)
		var sprite: SpriteData = (
			basic.get_canvas("ItemNo/" + text[index]) if basic != null and index < text.length() else null
		)
		rect.visible = sprite != null
		if sprite == null:
			continue
		rect.texture = sprite.texture
		rect.position = Vector2(x, 0) - Vector2(sprite.origin)
		rect.size = sprite.texture.get_size()
		x += sprite.texture.get_width()


## The placed counts: "%d/%d" right-aligned for the decor and each functional category.
func _update_counts(lists: Dictionary) -> void:
	var category_counts: Array[int] = [(lists["deco"] as Array).size(), 0, 0, 0]
	for index: int in lists["functional"]:
		category_counts[Housing.get_category(int((placed_pieces[index] as Dictionary)["item"]))] += 1
	_set_right_text(
		get_node(DECO_COUNT),
		"%d/%d" % [category_counts[0], int(limits[0])],
		Vector2(_layout.get_vector(ROOT + "vector:posCountPlacedDeco")).x,
	)
	for index: int in FUNCTIONAL_ROWS.size():
		var row: Array = FUNCTIONAL_ROWS[index]
		_set_right_text(
			get_node("Content/FunctionalCount%d" % index),
			"%d/%d" % [category_counts[int(row[3])], int(limits[int(row[3])])],
			Vector2(_layout.get_vector(ROOT + str(row[2]))).x,
		)


static func _set_right_text(line: UiText, text: String, right: float) -> void:
	line.text = text
	var width: float = (
		line.font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x if line.font != null else 0.0
	)
	line.position.x = right - width


func _on_delete(key: String, cell: int) -> void:
	var list: Array = _get_lists()[key]
	var index: int = int(_grids[key]["first"]) * COLUMNS + cell
	if index < list.size():
		placed_deleted.emit(int(list[index]))


func _gui_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if drag_to(motion):
		accept_event()
		return
	if motion != null:
		_update_tip(motion.position)
	var click := event as InputEventMouseButton
	if click == null or click.button_index != MOUSE_BUTTON_LEFT:
		return
	end_drag()
	if not click.pressed:
		accept_event()
		return
	if try_start_drag(click.position):
		accept_event()
		return
	var lists: Dictionary = _get_lists()
	for key: String in _grids:
		var grid: Dictionary = _grids[key]
		for cell: int in int(grid["rows"]) * COLUMNS:
			var index: int = int(grid["first"]) * COLUMNS + cell
			if index >= (lists[key] as Array).size():
				break
			if Rect2(_cell_at(grid, cell), CELL_SIZE).has_point(click.position):
				if key == "stored":
					stored_picked.emit(int((stored[index] as Array)[0]))
				else:
					placed_picked.emit(int((lists[key] as Array)[index]))
				accept_event()
				return
	accept_event()


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT or what == NOTIFICATION_EXIT_TREE:
		_update_tip(Vector2(-1, -1))


## The hovered cell's item tooltip (housing.md 16), none off the cells.
func _update_tip(at: Vector2) -> void:
	var item_id: int = 0
	var lists: Dictionary = _get_lists()
	for key: String in _grids:
		var grid: Dictionary = _grids[key]
		for cell: int in int(grid["rows"]) * COLUMNS:
			var index: int = int(grid["first"]) * COLUMNS + cell
			if index >= (lists[key] as Array).size():
				break
			if Rect2(_cell_at(grid, cell), CELL_SIZE).has_point(at):
				item_id = (
					int((stored[index] as Array)[0])
					if key == "stored"
					else int((placed_pieces[int((lists[key] as Array)[index])] as Dictionary)["item"])
				)
	var host: Control = get_parent_control()
	if host == null:
		return
	var entry: Array = [item_id, 1, { }] if item_id != 0 else []
	_tip_key = ItemToolTip.update_hover(
		host,
		_tips,
		_tip_key,
		str(item_id) if item_id != 0 else "",
		entry,
		{ },
		null,
		false,
	)
