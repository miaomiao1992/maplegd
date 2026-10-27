## A dev-tools search box ([DevToolsWindow]): a text edit whose matches show in a list under it as you type (by
## name, any case, or by id), from the asset index [member categories] (res://<asset root>/index/<name>.json, the
## data browser's). Picking a match (click, or Enter on the first) fills the box and sets [member selected_id].
class_name DevSearchBox
extends VBoxContainer

## A match was picked: its id and name.
signal picked(id: int, entry_name: String)

const MAX_MATCHES: int = 12
const LIST_HEIGHT: float = 160.0

## The index files searched ("maps", "mobs", "npcs", "items", "equips", …), in order.
## An Array[String], not a PackedStringArray: Godot 4.8-beta1's export drops PackedStringArray properties saved on
## scene nodes.
@export var categories: Array[String] = []
@export var placeholder: String = ""
## The picked entry's id, -1 for none (the typed text may also be a bare id).
var selected_id: int = -1
## [id, name] rows of the categories, loaded on first use.
var _rows: Array[Array] = []
var _loaded: bool = false
var _shown: Array[Array] = []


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
	add_child(list)


func _ready() -> void:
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
	if not query.is_empty():
		for row: Array in _rows:
			if str(row[0]).begins_with(query) or str(row[1]).to_lower().contains(query):
				_shown.append(row)
				if _shown.size() >= MAX_MATCHES:
					break
	var list: ItemList = get_node(^"Matches")
	list.clear()
	for row: Array in _shown:
		list.add_item("%s  (%d)" % [row[1], row[0]])
	list.visible = not _shown.is_empty()
	if list.visible:
		var edit: LineEdit = get_node(^"Edit")
		list.global_position = edit.global_position + Vector2(0, edit.size.y)
		list.size = Vector2(edit.size.x, minf(LIST_HEIGHT, 22.0 * _shown.size() + 8.0))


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


func _load_rows() -> void:
	if _loaded:
		return
	_loaded = true
	for category: String in categories:
		_rows.append_array(load_index(category))


## The [id, name] rows of asset index [param category] (empty when it isn't there).
static func load_index(category: String) -> Array[Array]:
	var rows: Array[Array] = []
	var file := FileAccess.open(Assets.root.path_join("index").path_join(category + ".json"), FileAccess.READ)
	if file == null:
		return rows
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if parsed is Dictionary:
		for row: Variant in (parsed as Dictionary).get("rows", []):
			if row is Dictionary:
				rows.append([int(row.get("id", 0)), str(row.get("name", ""))])
	return rows
