## Home Decoration (decomp/spec/housing.md 16; UI/Housing.img/HomeDecoration, 179 × 476): STORED DECO, the Set Up tab's
## furniture as a 4-column grid (9, 46)–(149, 150) (32 × 32 icons, 36 × 34 apart, 3 rows; the count shown = held +
## saved − placed, over 1 in ItemNo digits at the cell + (0, 20)); PLACED DECO (12, 161) with "%d/%d" right-aligned at
## (149, 161) and its grid (9, 178)–(149, 244) (2 rows); PLACED FUNCTIONAL (12, 272) with the Storage / Training /
## Crafting Station counts at y 292 / 311 / 330 (right at 149) and its grid (9, 353)–(149, 419). Placed cells have a
## delete button at the cell + (24, −2); the selected cell a 1 px #FFFF00 border. Texts Arial 11 #24476B (the section
## titles bold, assumed). Remove All (decor (9, 247), functional (9, 422)), the expand buttons (the registrar), Save
## (39, 450), Cancel (107, 450) and the close button at (160, 7).
class_name HomeDecorationWindow
extends Control

signal stored_picked(item_id: int)
signal placed_picked(serial_index: int)
signal placed_deleted(serial_index: int)
signal remove_all_requested(functional: bool)
signal expand_requested(category: int)
signal save_requested
signal cancel_requested

const UI_NAME: String = "Housing"
const ROOT: String = "HomeDecoration/"
const TEXT_COLOR := Color8(0x24, 0x47, 0x6B)
const SELECTED_COLOR := Color8(0xFF, 0xFF, 0x00)
const COLUMNS: int = 4
const CELL_PITCH := Vector2(36, 34)
const CELL_SIZE := Vector2(32, 32)
const DELETE_AT := Vector2(24, -2)
const FUNCTIONAL_ROWS: Array[Array] = [["Storage", "vector:posStorage", "vector:posStorageCount", 1],
	["Training", "vector:posTraining", "vector:posTrainingCount", 2],
	["Crafting Station", "vector:posCraftingStation", "vector:posCraftingCount", 3]]
const EXPAND_BUTTONS: Array[Array] = [["expandDeco", 0], ["expandStorage", 1], ["expandTraining", 2],
	["expandCrafting", 3]]

## [item id, count] the Set Up tab offers, the placed pieces (index → piece) and the limits.
var stored: Array = []
var placed: Array = []
var limits: Array = ServerHousing.START_LIMITS.duplicate()
var selected: int = -1
var _layout: UiLayoutData
var _layer: Control
var _grids: Dictionary[String, Dictionary] = {}
var _delete_buttons: Array[TextureButton] = []
var _remove_buttons: Dictionary[String, TextureButton] = {}


static func create() -> HomeDecorationWindow:
	return HomeDecorationWindow.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_layout = Assets.ui_layout(UI_NAME)
	if _layout == null:
		return
	var background: TextureRect = UiSceneBuilder.make_canvas(_layout, ROOT + "backgrnd")
	add_child(background)
	size = background.size
	_layer = Control.new()
	_layer.size = size
	_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.draw.connect(_draw_window)
	add_child(_layer)
	for grid: Array in [["stored", "Stored", "scroll:scrollStored", 3], ["deco", "PlacedDeco", "scroll:scrollPlacedDeco", 2],
			["functional", "PlacedFunc", "scroll:scrollPlacedFunc", 2]]:
		var scroll := UiScrollBar.new()
		scroll.pieces = "VScr4"
		scroll.position = Vector2(_layout.get_vector(ROOT + str(grid[2]) + "/lt"))
		scroll.size = Vector2(15, int(_layout.get_value(ROOT + str(grid[2]) + "/length", 66)))
		var key: String = grid[0]
		scroll.scrolled.connect(func(first: int) -> void:
			_grids[key]["first"] = first
			refresh())
		add_child(scroll)
		_grids[key] = {"lt": Vector2(_layout.get_vector(ROOT + "vector:posGrid%s_lt" % grid[1])),
			"rows": int(grid[3]), "first": 0, "scroll": scroll}
	var buttons: Array = [["save", func() -> void: save_requested.emit()],
		["cancel", func() -> void: cancel_requested.emit()],
		["removeAllDeco", func() -> void: remove_all_requested.emit(false)],
		["removeAllFunctional", func() -> void: remove_all_requested.emit(true)]]
	for entry: Array in EXPAND_BUTTONS:
		var category: int = entry[1]
		buttons.append([entry[0], func() -> void: expand_requested.emit(category)])
	for entry: Array in buttons:
		var button: TextureButton = UiSceneBuilder.make_button(_layout, ROOT + "button:" + str(entry[0]))
		Hud.add_button_sounds(button)
		button.pressed.connect(entry[1])
		add_child(button)
		_remove_buttons[str(entry[0])] = button
	var close: TextureButton = UiSceneBuilder.make_state_button(Assets.ui_layout("Basic"), "BtClose")
	close.position = Vector2(_layout.get_vector(ROOT + "vector:exitbutton"))
	Hud.add_button_sounds(close)
	close.pressed.connect(func() -> void: cancel_requested.emit())
	add_child(close)
	refresh()


func set_contents(new_stored: Array, new_placed: Array, new_limits: Array, new_selected: int) -> void:
	stored = new_stored
	placed = new_placed
	limits = new_limits
	selected = new_selected
	refresh()


func refresh() -> void:
	if _layer == null:
		return
	for button: TextureButton in _delete_buttons:
		button.queue_free()
	_delete_buttons.clear()
	var lists: Dictionary = _get_lists()
	# Remove All is gray while nothing of its kind is placed (live).
	_remove_buttons["removeAllDeco"].disabled = (lists["deco"] as Array).is_empty()
	_remove_buttons["removeAllFunctional"].disabled = (lists["functional"] as Array).is_empty()
	for key: String in _grids:
		var grid: Dictionary = _grids[key]
		var count: int = (lists[key] as Array).size()
		@warning_ignore("integer_division")
		var total_rows: int = (count + COLUMNS - 1) / COLUMNS
		(grid["scroll"] as UiScrollBar).set_range(maxi(total_rows, int(grid["rows"])), int(grid["rows"]), int(grid["first"]))
		grid["first"] = (grid["scroll"] as UiScrollBar).first
		if key == "stored":
			continue
		for cell: int in int(grid["rows"]) * COLUMNS:
			var index: int = int(grid["first"]) * COLUMNS + cell
			if index >= count:
				break
			var button: TextureButton = UiSceneBuilder.make_button(_layout, ROOT + "button:delete")
			button.position = _cell_at(grid, cell) + DELETE_AT
			var piece_index: int = int((lists[key] as Array)[index])
			button.pressed.connect(func() -> void: placed_deleted.emit(piece_index))
			add_child(button)
			_delete_buttons.append(button)
	_layer.queue_redraw()


## {"stored": [stored index…], "deco": [placed index…], "functional": [placed index…]}.
func _get_lists() -> Dictionary:
	var deco: Array = []
	var functional: Array = []
	for index: int in placed.size():
		var category: int = ServerHousing.get_category(int((placed[index] as Dictionary)["item"]))
		if category == ServerHousing.CATEGORY_DECOR:
			deco.append(index)
		elif category >= 0:
			functional.append(index)
	return {"stored": range(stored.size()), "deco": deco, "functional": functional}


func _cell_at(grid: Dictionary, cell: int) -> Vector2:
	@warning_ignore("integer_division")
	return Vector2(grid["lt"]) + Vector2(CELL_PITCH.x * (cell % COLUMNS), CELL_PITCH.y * (cell / COLUMNS))


func _draw_window() -> void:
	var font: Font = Assets.ui_font(11)
	var bold: Font = Assets.ui_font(11, true)
	if font == null:
		return
	var title: Font = bold if bold != null else font
	_text(title, "STORED DECO", Vector2(_layout.get_vector(ROOT + "vector:posSecStoredDeco")))
	_text(title, "PLACED DECO", Vector2(_layout.get_vector(ROOT + "vector:posSecPlacedDeco")))
	_text(title, "PLACED FUNCTIONAL", Vector2(_layout.get_vector(ROOT + "vector:posSecPlacedFunc")))
	var lists: Dictionary = _get_lists()
	var category_counts: Array[int] = [(lists["deco"] as Array).size(), 0, 0, 0]
	for index: int in lists["functional"]:
		category_counts[ServerHousing.get_category(int((placed[index] as Dictionary)["item"]))] += 1
	_right_text(font, "%d/%d" % [category_counts[0], int(limits[0])],
			Vector2(_layout.get_vector(ROOT + "vector:posCountPlacedDeco")))
	for row: Array in FUNCTIONAL_ROWS:
		_text(font, str(row[0]), Vector2(_layout.get_vector(ROOT + str(row[1]))))
		_right_text(font, "%d/%d" % [category_counts[int(row[3])], int(limits[int(row[3])])],
				Vector2(_layout.get_vector(ROOT + str(row[2]))))
	for key: String in _grids:
		var grid: Dictionary = _grids[key]
		var list: Array = lists[key]
		for cell: int in int(grid["rows"]) * COLUMNS:
			var index: int = int(grid["first"]) * COLUMNS + cell
			if index >= list.size():
				break
			var at: Vector2 = _cell_at(grid, cell)
			var item_id: int
			var count: int = 1
			if key == "stored":
				item_id = int((stored[index] as Array)[0])
				count = int((stored[index] as Array)[1])
			else:
				item_id = int((placed[int(list[index])] as Dictionary)["item"])
			var icon: SpriteData = ItemSlot.get_icon(item_id)
			if icon != null:
				_layer.draw_texture(icon.texture, at + ItemSlot.ICON_BASE - Vector2(icon.origin))
			if count > 1:
				_draw_count(at, count)
			if key != "stored" and int(list[index]) == selected:
				_layer.draw_rect(Rect2(at, CELL_SIZE), SELECTED_COLOR, false, 1.0)


func _draw_count(at: Vector2, count: int) -> void:
	var basic: UiLayoutData = Assets.ui_layout("Basic")
	if basic == null:
		return
	var x: float = at.x + ItemSlot.COUNT_OFFSET.x
	for digit: String in str(count):
		var sprite: SpriteData = basic.get_canvas("ItemNo/" + digit)
		if sprite != null:
			_layer.draw_texture(sprite.texture, Vector2(x, at.y + ItemSlot.COUNT_OFFSET.y) - Vector2(sprite.origin))
			x += sprite.texture.get_width()


func _text(font: Font, text: String, at: Vector2) -> void:
	_layer.draw_string(font, at + Vector2(0, font.get_ascent(11)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, TEXT_COLOR)


func _right_text(font: Font, text: String, at: Vector2) -> void:
	var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	_text(font, text, Vector2(at.x - width, at.y))


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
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
