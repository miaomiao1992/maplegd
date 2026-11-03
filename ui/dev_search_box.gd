## A dev-tools search box ([DevToolsWindow]): a text edit whose matches show in a list under it as you type (by
## name, any case, or by id), from the asset index [member categories] (res://<asset root>/index/<name>.json, the
## data browser's), each with its index icon. The list shows from [constant MIN_QUERY] characters, every match (it
## scrolls), and follows the edit as the window moves. Picking a match (click, or Enter on the first) fills the box
## and sets [member selected_id].
class_name DevSearchBox
extends VBoxContainer

## A match was picked: its id and name.
signal picked(id: int, entry_name: String)

## The fewest typed characters that show matches.
const MIN_QUERY: int = 2
const LIST_HEIGHT: float = 420.0
const ROW_HEIGHT: float = 30.0
const ICON_SIZE := Vector2i(28, 28)

## The index files searched ("maps", "mobs", "npcs", "items", "equips", …), in order.
## An Array[String], not a PackedStringArray: Godot 4.8-beta1's export drops PackedStringArray properties saved on
## scene nodes.
@export var categories: Array[String] = []
@export var placeholder: String = ""
## The picked entry's id, -1 for none (the typed text may also be a bare id).
var selected_id: int = -1
## [id, name, icon] rows of the categories (icon: the index's region or layers, null for none), loaded on first use.
var _rows: Array[Array] = []
var _loaded: bool = false
var _shown: Array[Array] = []
## Which shown rows already have their icon (filled as they scroll into view).
var _iconed: Dictionary[int, bool] = { }
## The index images by path, loaded once.
static var _sheets: Dictionary[String, Texture2D] = { }


## Adds the box's nodes (saved with the window's scene): the edit and the (hidden) match list.
func build() -> void:
	var edit := LineEdit.new()
	edit.name = "Edit"
	edit.placeholder_text = placeholder
	edit.clear_button_enabled = true
	add_child(edit)
	var list := ItemList.new()
	list.name = "Matches"
	list.visible = false
	list.top_level = true
	list.z_index = 10
	list.fixed_icon_size = ICON_SIZE
	add_child(list)


func _ready() -> void:
	# The saved scenes predate the opaque style: it's applied here, and the icon size with it.
	var matches: ItemList = get_node(^"Matches")
	UiTheme.apply(matches, UiTheme.DEV_LIST)
	matches.fixed_icon_size = ICON_SIZE
	var edit: LineEdit = get_node(^"Edit")
	TextFilter.guard(edit)
	edit.text_changed.connect(_on_text_changed)
	edit.text_submitted.connect(
		func(_text: String) -> void:
			if not _shown.is_empty():
				_pick(0),
	)
	edit.focus_exited.connect(
		func() -> void:
			_hide_list.call_deferred(),
	)
	# Only a left click picks: item_clicked fires for the wheel too, which should scroll the list (the user,
	# 2026-10-27).
	(get_node(^"Matches") as ItemList).item_clicked.connect(
		func(index: int, _at: Vector2, button: int) -> void:
			if button == MOUSE_BUTTON_LEFT:
				_pick(index),
	)


## The id to use: the picked match's, else the typed text when it is a number, else -1.
func get_id() -> int:
	if selected_id >= 0:
		return selected_id
	var text: String = (get_node(^"Edit") as LineEdit).text.strip_edges()
	return int(text) if text.is_valid_int() else -1


func _on_text_changed(text: String) -> void:
	selected_id = -1
	_load_rows()
	var query: String = text.strip_edges().to_lower()
	_shown.clear()
	_iconed.clear()
	if query.length() >= MIN_QUERY:
		for row: Array in _rows:
			if str(row[0]).begins_with(query) or str(row[1]).to_lower().contains(query):
				_shown.append(row)
	var list: ItemList = get_node(^"Matches")
	list.clear()
	for row: Array in _shown:
		list.add_item("%s  (%d)" % [row[1], row[0]])
	list.visible = not _shown.is_empty()
	set_process(list.visible)
	if list.visible:
		list.size = Vector2((get_node(^"Edit") as LineEdit).size.x, minf(LIST_HEIGHT, ROW_HEIGHT * _shown.size() + 8.0))
		list.get_v_scroll_bar().value = 0.0
		_follow_edit()


## While the list shows: it stays under the edit (the window may move) and the rows in sight get their icons.
func _process(_delta: float) -> void:
	var list: ItemList = get_node(^"Matches")
	if not list.visible:
		set_process(false)
		return
	_follow_edit()
	_fill_icons(list)


func _follow_edit() -> void:
	var edit: LineEdit = get_node(^"Edit")
	(get_node(^"Matches") as ItemList).global_position = edit.global_position + Vector2(0, edit.size.y)


## Gives the rows in sight their icons (loading every match's icon at once would stall on a broad search).
func _fill_icons(list: ItemList) -> void:
	var first: int = list.get_item_at_position(Vector2(4, 4))
	var last: int = list.get_item_at_position(Vector2(4, list.size.y - 4))
	if first < 0:
		return
	if last < 0:
		last = list.item_count - 1
	for index: int in range(first, mini(last + 2, list.item_count)):
		if _iconed.has(index) or index >= _shown.size():
			continue
		_iconed[index] = true
		var icon: Texture2D = make_icon(_shown[index][2] if _shown[index].size() > 2 else null)
		if icon != null:
			list.set_item_icon(index, icon)


## A row's icon from the index's icon field: [path, x, y, w, h] (a region of an atlas), or {"layers": [[path, x, y,
## w, h, ox, oy], …]} (a face, hair or skin drawn from stacked regions); null for none. Every icon is the same
## [constant ICON_SIZE] square: the art scaled down to fit (never up) and centered.
static func make_icon(spec: Variant) -> Texture2D:
	var image: Image = null
	if spec is Array and (spec as Array).size() >= 5:
		var region: Array = spec
		image = _compose([[region[0], region[1], region[2], region[3], region[4], 0, 0]])
	elif spec is Dictionary:
		image = _compose(((spec as Dictionary).get("layers", []) as Array))
	if image == null:
		return null
	var fit: float = minf(1.0, minf(float(ICON_SIZE.x) / image.get_width(), float(ICON_SIZE.y) / image.get_height()))
	var scaled := Vector2i(maxi(1, roundi(image.get_width() * fit)), maxi(1, roundi(image.get_height() * fit)))
	if scaled != image.get_size():
		image.resize(scaled.x, scaled.y, Image.INTERPOLATE_BILINEAR)
	var square := Image.create_empty(ICON_SIZE.x, ICON_SIZE.y, false, Image.FORMAT_RGBA8)
	@warning_ignore("integer_division")
	square.blit_rect(image, Rect2i(Vector2i.ZERO, scaled), (ICON_SIZE - scaled) / 2)
	return ImageTexture.create_from_image(square)


## The stacked layers as one image: each region at its offset, in order (later on top).
static func _compose(layers: Array) -> Image:
	var bounds := Rect2i()
	var first: bool = true
	for layer: Array in layers:
		var at := Rect2i(int(layer[5]), int(layer[6]), int(layer[3]), int(layer[4]))
		bounds = at if first else bounds.merge(at)
		first = false
	if first or bounds.size.x <= 0 or bounds.size.y <= 0:
		return null
	var image := Image.create_empty(bounds.size.x, bounds.size.y, false, Image.FORMAT_RGBA8)
	for layer: Array in layers:
		var sheet: Texture2D = _get_sheet(str(layer[0]))
		if sheet == null:
			continue
		var source: Image = sheet.get_image()
		if source == null:
			continue
		if source.is_compressed():
			source.decompress()
		source.convert(Image.FORMAT_RGBA8)
		var region := Rect2i(int(layer[1]), int(layer[2]), int(layer[3]), int(layer[4]))
		image.blend_rect(source, region, Vector2i(int(layer[5]), int(layer[6])) - bounds.position)
	return image


static func _get_sheet(path: String) -> Texture2D:
	if not _sheets.has(path):
		_sheets[path] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _sheets[path]


func _pick(index: int) -> void:
	if index < 0 or index >= _shown.size():
		return
	var row: Array = _shown[index]
	var edit: LineEdit = get_node(^"Edit")
	edit.text = "%s (%d)" % [row[1], row[0]]
	edit.caret_column = edit.text.length()
	selected_id = int(row[0])
	_hide_list()
	picked.emit(selected_id, str(row[1]))


func _hide_list() -> void:
	(get_node(^"Matches") as ItemList).visible = false
	set_process(false)


func _load_rows() -> void:
	if _loaded:
		return
	_loaded = true
	for category: String in categories:
		_rows.append_array(load_index(category))


## The [id, name, icon] rows of asset index [param category] (empty when it isn't there).
static func load_index(category: String) -> Array[Array]:
	var rows: Array[Array] = []
	var file := FileAccess.open(Assets.root.path_join("index").path_join(category + ".json"), FileAccess.READ)
	if file == null:
		return rows
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if parsed is Dictionary:
		for row: Variant in (parsed as Dictionary).get("rows", []):
			if row is Dictionary:
				rows.append([int(row.get("id", 0)), str(row.get("name", "")), row.get("icon")])
	return rows
