@tool
## The Data screen (a main-screen tab beside 2D / 3D / Script): browses the converted client data (equips, items,
## mobs, NPCs, skills, maps, quests) from the index the converter writes (tools/wz_converter/index.py,
## [code]<asset root>/index/<category>.json[/code]) in YARD's table (addons/data_browser/yard).
## Filter buttons narrow a category by its type, job, area…; the search matches names fuzzily or ids by digits, and
## [code]column<op>value[/code] tokens filter ([code]lv>=30[/code], [code]job:archer[/code]). Column titles sort
## (their arrow), resize (their edge), filter (double-click) and hide or freeze (right-click). Selecting a row
## inspects its resource; double-clicking opens its scene (or shows its file); clicking a sound plays it. A drop's
## right-click menu removes it from the drop table (and lists it in removed_drops.tsv, so rebuilds leave it out);
## a drop's chance, counts or meso values edited in the Inspector are saved and listed in edited_drops.tsv the same way.
extends MarginContainer

const Namespace := preload("res://addons/data_browser/yard/namespace.gd")
const DataTable := Namespace.DataTable
const ColumnConfig := Namespace.ColumnConfig
const IconCellType := preload("res://addons/data_browser/cells/icon_cell_type.gd")
const TagCellType := preload("res://addons/data_browser/cells/tag_cell_type.gd")
const AudioCellType := preload("res://addons/data_browser/cells/audio_cell_type.gd")
const FACET_ROW_SCENE: PackedScene = preload("res://addons/data_browser/facet_row.tscn")
const FACET_BUTTON_SCENE: PackedScene = preload("res://addons/data_browser/facet_button.tscn")

## Sidebar order of the categories (the index file names).
const CATEGORIES: Array[String] = ["equips", "items", "mobs", "npcs", "reactors", "skills", "maps", "music",
		"quests", "drops", "crafting", "hair", "faces", "skins"]
## Editor icons for the categories whose index has no icon.
const CATEGORY_EDITOR_ICONS: Dictionary[String, StringName] = {"maps": &"TileMapLayer", "quests": &"FileList",
		"music": &"AudioStreamPlayer"}
## Color swatches on filter buttons (the hair and face colors) are this big.
const SWATCH_SIZE: int = 16
const ROOT_PREFIX: String = "assets_"
const DEFAULT_ROOT: String = "res://assets_cw"
const INDEX_FOLDER: String = "index"
const METADATA_SECTION: String = "data_browser"
const ICON_COLUMN: StringName = &"icon"
## Icon cells fit twice the icons' size: 32 px item and skill icons at 64.
const ICON_SIZE: int = 64
const MAP_ICON_WIDTH: int = 136
const ROW_PADDING: int = 6
## Columns fit their longest cell, within these limits.
const MIN_COLUMN_WIDTH: int = 40
const MAX_COLUMN_WIDTH: int = 360
const CELL_MARGIN: int = 12
## Room for the sort arrow beside a column title.
const SORT_ICON_ROOM: int = 24
## Frozen (always visible on the left) unless the user changes it.
const DEFAULT_FROZEN: PackedStringArray = ["id", "icon", "name"]
## Text columns drawn as colored tags (besides every column with filter buttons).
const TAG_COLUMNS: PackedStringArray = ["element", "flags", "jobs", "kind", "repeat", "town", "event"]
## The filter buttons scroll past this height.
const MAX_FACETS_HEIGHT: int = 200
## Filter buttons shown per row at most (the most common values).
const MAX_FACET_VALUES: int = 40
## A filter token: a column key or title, an operator, a value.
const FILTER_PATTERN: String = "^([A-Za-z_.%]+)(>=|<=|!=|=|:|>|<)(.+)$"

enum MenuId { INSPECT, OPEN_SCENE, SHOW_FILE, COPY_ID, COPY_NAME, COPY_PATH, REMOVE_DROP = 7, SHOW_DROPS = 9 }

## The Drops page filter that "Show Drops" / "Show Who Drops This" types, by the row's category.
const RELATED_DROPS_FILTERS: Dictionary[String, String] = {
	"mobs": "from=mob ownerid=%d", "reactors": "from=reactor ownerid=%d", "equips": "itemid=%d",
	"items": "itemid=%d",
}

## The drops removed by hand, beside the data tools/build_drop_table.py builds the drop table from (it skips them);
## relative to the project folder.
const REMOVED_DROPS_FILE: String = "../docs/roadmap/data/drops/removed_drops.tsv"
const REMOVED_DROPS_HEADER: String = "kind\towner_id\titem_id\towner\titem\tremoved"
## The drop values edited by hand in the Inspector (tools/build_drop_table.py applies them over the built ones).
const EDITED_DROPS_FILE: String = "../docs/roadmap/data/drops/edited_drops.tsv"
const EDITED_DROPS_HEADER: String = "kind\towner_id\titem_id\tfield\tvalue\towner\titem\tedited"
const DROP_TABLE_PATH: String = "res://server/data/drop_table_cw.tres"
## The fields whose edits the builder keeps: a drop's, and a mob's or reactor's mesos (item id 0).
const KEPT_ITEM_FIELDS: PackedStringArray = ["chance", "min_count", "max_count", "observed"]
const KEPT_MESO_FIELDS: PackedStringArray = ["meso_chance", "meso_min", "meso_max"]
enum HeaderMenuId { HIDE, FREEZE, RESET_WIDTHS }

@onready var _columns_menu: MenuButton = %Columns
@onready var _reload: Button = %Reload
@onready var _clear_filters: Button = %ClearFilters
@onready var _roots: OptionButton = %Roots
@onready var _search: LineEdit = %Search
@onready var _count: Label = %Count
@onready var _categories: ItemList = %Categories
@onready var _facets: VBoxContainer = %Facets
@onready var _facet_scroll: ScrollContainer = %FacetScroll
@onready var _table: DataTable = %Table
@onready var _message: Label = %Message
@onready var _menu: PopupMenu = %RowMenu
@onready var _header_menu: PopupMenu = %HeaderMenu
@onready var _search_delay: Timer = %SearchDelay
@onready var _player: AudioStreamPlayer = %Player
@onready var _remove_dialog: ConfirmationDialog = %RemoveDialog
@onready var _edit_delay: Timer = %EditDelay

## Set by the plugin before adding the screen; the scene opened for editing stays an empty layout.
var plugin_owned: bool = false
var _asset_root: String = DEFAULT_ROOT
var _category: String = CATEGORIES[0]
## Parsed index files by category, and the modification time each was read at.
var _indexes: Dictionary[String, Dictionary] = {}
var _index_times: Dictionary[String, int] = {}
## The index rows of the current category by row id (their id as text).
var _rows_by_id: Dictionary[StringName, Dictionary] = {}
## The facets of the current category by column key, and the values each has pressed.
var _facet_specs: Dictionary[String, Dictionary] = {}
var _active_facets: Dictionary[String, Dictionary] = {}
var _pages: Dictionary[String, Texture2D] = {}
var _icons: Dictionary[String, Texture2D] = {}
## Atlas pages as images, for stacking avatar layers into one icon.
var _page_images: Dictionary[String, Image] = {}
var _swatches: Dictionary[String, Texture2D] = {}
var _base_row_height: float = 0.0
var _menu_row: Dictionary = {}
## The drop row the remove dialog asks about.
var _removing_row: Dictionary = {}
## Inspector edits to the drop table waiting to be saved: "kind|owner|item|field" -> [kind, owner id, item id, field].
var _pending_edits: Dictionary = {}
var _table_edited: bool = false
var _header_column: StringName = &""
## Settings kept outside the editor (screenshot tests), where there is no project metadata.
var _local_settings: Dictionary = {}
var _filter_regex: RegEx = RegEx.create_from_string(FILTER_PATTERN)
## Godot's editor fuzzy search (the Quick Open dialog's).
var _fuzzy: FuzzySearch = FuzzySearch.new()


func _ready() -> void:
	if not plugin_owned:
		return
	if Engine.is_editor_hint():
		_reload.icon = get_theme_icon(&"Reload", &"EditorIcons")
		_columns_menu.icon = get_theme_icon(&"Grid", &"EditorIcons")
		_clear_filters.icon = get_theme_icon(&"Clear", &"EditorIcons")
		_search.right_icon = get_theme_icon(&"Search", &"EditorIcons")
		EditorInterface.get_resource_filesystem().filesystem_changed.connect(_on_filesystem_changed)
		EditorInterface.get_inspector().property_edited.connect(_on_inspector_property_edited)
	IconCellType.loader = _icon
	_table.editable = false
	_base_row_height = _table.row_height
	var columns_popup: PopupMenu = _columns_menu.get_popup()
	columns_popup.hide_on_checkable_item_selection = false
	columns_popup.about_to_popup.connect(_fill_columns_menu)
	columns_popup.id_pressed.connect(_on_columns_menu_id_pressed)
	_category = str(_setting("category", CATEGORIES[0]))
	if _category not in CATEGORIES:
		_category = CATEGORIES[0]
	_fill_roots()
	_fill_categories()
	_show_category()


#region Settings

func _setting(key: String, default: Variant) -> Variant:
	if Engine.is_editor_hint():
		return EditorInterface.get_editor_settings().get_project_metadata(METADATA_SECTION, key, default)
	return _local_settings.get(key, default)


func _set_setting(key: String, value: Variant) -> void:
	if Engine.is_editor_hint():
		EditorInterface.get_editor_settings().set_project_metadata(METADATA_SECTION, key, value)
	else:
		_local_settings[key] = value

#endregion


#region Index

## The asset roots that have an index, the default one first.
func _fill_roots() -> void:
	_roots.clear()
	var roots: Array[String] = []
	for folder: String in DirAccess.get_directories_at("res://"):
		var path: String = "res://" + folder
		if folder.begins_with(ROOT_PREFIX) and DirAccess.dir_exists_absolute(path.path_join(INDEX_FOLDER)):
			roots.append(path)
	if DEFAULT_ROOT in roots:
		roots.erase(DEFAULT_ROOT)
		roots.push_front(DEFAULT_ROOT)
	for root: String in roots:
		_roots.add_item(root.trim_prefix("res://"))
		_roots.set_item_metadata(_roots.item_count - 1, root)
	_roots.visible = roots.size() > 1
	if not roots.is_empty() and _asset_root not in roots:
		_asset_root = roots[0]
	for index: int in _roots.item_count:
		if _roots.get_item_metadata(index) == _asset_root:
			_roots.select(index)


func _index_path(category: String) -> String:
	return _asset_root.path_join(INDEX_FOLDER).path_join(category + ".json")


## The category's parsed index (read once, again after it changes on disk), or an empty dictionary.
func _load_index(category: String) -> Dictionary:
	var path: String = _index_path(category)
	if not FileAccess.file_exists(path):
		return {}
	var modified: int = FileAccess.get_modified_time(path)
	if _indexes.has(category) and _index_times.get(category, -1) == modified:
		return _indexes[category]
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary or not (parsed as Dictionary).has("rows"):
		push_warning("Data screen: can't read %s" % path)
		return {}
	_indexes[category] = parsed
	_index_times[category] = modified
	return parsed


## The sidebar: each category with its icon and size.
func _fill_categories() -> void:
	_categories.clear()
	for category: String in CATEGORIES:
		var index: Dictionary = _load_index(category)
		var title: String = index.get("title", category.capitalize())
		var item: int = _categories.add_item("%s (%d)" % [title, (index.get("rows", []) as Array).size()])
		_categories.set_item_metadata(item, category)
		var icon: Texture2D = _icon(index["icon"]) if index.get("icon") != null else null
		if icon == null and Engine.is_editor_hint():
			icon = get_theme_icon(CATEGORY_EDITOR_ICONS.get(category, &"Object"), &"EditorIcons")
		_categories.set_item_icon(item, icon)
		if category == _category:
			_categories.select(item)
	_fit_categories()


## The sidebar is as wide as its longest label (with the icon and margins), so no count is cut off.
func _fit_categories() -> void:
	var font: Font = _categories.get_theme_font(&"font")
	var font_size: int = _categories.get_theme_font_size(&"font_size")
	var widest: float = 0.0
	for item: int in _categories.item_count:
		widest = maxf(widest, font.get_string_size(_categories.get_item_text(item), HORIZONTAL_ALIGNMENT_LEFT, -1,
				font_size).x)
	var panel: StyleBox = _categories.get_theme_stylebox(&"panel")
	var extra: float = (_categories.fixed_icon_size.x + _categories.get_theme_constant(&"h_separation") * 2
			+ panel.get_margin(SIDE_LEFT) + panel.get_margin(SIDE_RIGHT) + _categories.get_v_scroll_bar().size.x)
	_categories.custom_minimum_size.x = ceilf(widest + extra)


## The texture of an index icon ([atlas page, x, y, width, height], or {"layers": …} for an avatar part), loaded once.
func _icon(region: Variant) -> Texture2D:
	if region is Dictionary:
		var layers_key: String = str(region)
		if not _icons.has(layers_key):
			_icons[layers_key] = _stacked_icon((region as Dictionary).get("layers", []))
		return _icons[layers_key]
	if not region is Array or (region as Array).size() < 5:
		return null
	var key: String = str(region)
	if _icons.has(key):
		return _icons[key]
	var page_path: String = region[0]
	if not _pages.has(page_path):
		_pages[page_path] = load(page_path) as Texture2D if ResourceLoader.exists(page_path) else null
	var page: Texture2D = _pages[page_path]
	var icon: AtlasTexture = null
	if page != null:
		icon = AtlasTexture.new()
		icon.atlas = page
		icon.region = Rect2(region[1], region[2], region[3], region[4])
	_icons[key] = icon
	return icon


## Avatar layers ([page, x, y, width, height, dx, dy], dx / dy from the shared brow point) stacked into one image.
func _stacked_icon(layers: Array) -> Texture2D:
	var bounds := Rect2i()
	for layer: Array in layers:
		var rect := Rect2i(int(layer[5]), int(layer[6]), int(layer[3]), int(layer[4]))
		bounds = rect if bounds.size == Vector2i.ZERO else bounds.merge(rect)
	if bounds.size.x <= 0 or bounds.size.y <= 0:
		return null
	var image := Image.create_empty(bounds.size.x, bounds.size.y, false, Image.FORMAT_RGBA8)
	for layer: Array in layers:
		var page: Image = _page_image(layer[0])
		if page == null:
			continue
		var source := Rect2i(int(layer[1]), int(layer[2]), int(layer[3]), int(layer[4]))
		image.blend_rect(page, source, Vector2i(int(layer[5]), int(layer[6])) - bounds.position)
	return ImageTexture.create_from_image(image)


func _page_image(page_path: String) -> Image:
	if not _page_images.has(page_path):
		var texture: Texture2D = load(page_path) as Texture2D if ResourceLoader.exists(page_path) else null
		var image: Image = texture.get_image() if texture != null else null
		if image != null:
			if image.is_compressed():
				image.decompress()
			image.convert(Image.FORMAT_RGBA8)
		_page_images[page_path] = image
	return _page_images[page_path]


## A small square of [param color_text] ("#c0392b"), for the color filter buttons.
func _swatch(color_text: String) -> Texture2D:
	if not _swatches.has(color_text):
		var image := Image.create_empty(SWATCH_SIZE, SWATCH_SIZE, false, Image.FORMAT_RGBA8)
		image.fill(Color(color_text))
		_swatches[color_text] = ImageTexture.create_from_image(image)
	return _swatches[color_text]

#endregion


#region Table

## Shows the current category: its filter buttons, columns and rows.
func _show_category() -> void:
	var index: Dictionary = _load_index(_category)
	if index.is_empty():
		_table.visible = false
		_facet_scroll.visible = false
		_message.visible = true
		_message.text = ("No index at %s. Build it from the tools folder:\n"
				+ "python -m wz_converter.index --asset-root %s") % [_index_path(_category),
				_asset_root.trim_prefix("res://")]
		_count.text = ""
		return
	_table.visible = true
	_facet_scroll.visible = true
	_message.visible = false
	_build_facets(index)
	_apply_columns(index)
	_refresh_rows()


func _has_icons(index: Dictionary) -> bool:
	for row: Dictionary in index["rows"]:
		if row.get("icon") != null:
			return true
	return false


## The table's columns: the index's, an icon column after the id, minus the hidden ones.
func _apply_columns(index: Dictionary) -> void:
	var hidden: PackedStringArray = _setting("hidden/" + _category, PackedStringArray())
	var frozen: PackedStringArray = _setting("frozen/" + _category, DEFAULT_FROZEN)
	var saved_widths: Dictionary = _setting("widths/" + _category, {})
	var measured: Dictionary = _measure_widths(index)
	var accent: Color = (EditorInterface.get_editor_theme().get_color(&"accent_color", &"Editor")
			if Engine.is_editor_hint() else Color("70bafa"))
	var configs: Array[ColumnConfig] = []
	for spec: Dictionary in _column_specs(index):
		var key: String = spec["key"]
		if key in hidden:
			continue
		var number: bool = spec["type"] in ["int", "float"]
		var variant_type: Variant.Type = TYPE_STRING
		if spec["type"] == "int":
			variant_type = TYPE_INT
		elif spec["type"] == "float":
			variant_type = TYPE_FLOAT
		var config := ColumnConfig.new(StringName(key), str(spec["title"]), variant_type)
		config.frozen = key in frozen
		if key == String(ICON_COLUMN):
			config.cell_type_override = IconCellType
		elif spec["type"] == "audio":
			config.cell_type_override = AudioCellType
		elif key == "name":
			config.custom_font_color = accent
		elif not number and (key in TAG_COLUMNS or _facet_specs.has(key)):
			config.cell_type_override = TagCellType
		configs.append(config)
	_table.set_columns(configs)
	for config: ColumnConfig in configs:
		var key: String = config.identifier
		config.minimum_width = MIN_COLUMN_WIDTH
		config.current_width = saved_widths.get(key, measured.get(key, MIN_COLUMN_WIDTH))
	_table.row_height = maxf(_base_row_height, ICON_SIZE + ROW_PADDING) if _has_icons(index) else _base_row_height
	_table.refresh_layout()


## The index's columns with the icon column after the id (when the category has icons).
func _column_specs(index: Dictionary) -> Array[Dictionary]:
	var specs: Array[Dictionary] = []
	for spec: Dictionary in index["columns"]:
		specs.append(spec)
		if spec["key"] == "id" and _has_icons(index):
			specs.append({"key": String(ICON_COLUMN), "title": "Icon", "type": "icon"})
	return specs


## Each column's width: its title or longest cell, clamped.
func _measure_widths(index: Dictionary) -> Dictionary:
	var font: Font = _table.font
	var font_size: int = _table.font_size
	var widths: Dictionary = {}
	var columns: Array = index["columns"]
	for column: int in columns.size():
		var spec: Dictionary = columns[column]
		var longest: float = font.get_string_size(str(spec["title"]), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x \
				+ SORT_ICON_ROOM
		var number: bool = spec["type"] == "int"
		for row: Dictionary in index["rows"]:
			var value: Variant = row["values"][column]
			if value != null:
				var text: String = (AudioCellType.PLAY + AudioCellType.label_of(str(value)) if spec["type"] == "audio"
						else _format(value, number))
				longest = maxf(longest, font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
		widths[spec["key"]] = clampi(ceili(longest) + CELL_MARGIN, MIN_COLUMN_WIDTH, MAX_COLUMN_WIDTH)
	widths[String(ICON_COLUMN)] = (MAP_ICON_WIDTH if _category == "maps" else ICON_SIZE) + CELL_MARGIN
	return widths


func _format(value: Variant, number: bool) -> String:
	if value == null:
		return ""
	if number and (value is float or value is int):
		return str(int(value))
	return str(value)


## Fills the table with the rows the filters keep (ranked by the search, or in the table's sort).
func _refresh_rows() -> void:
	var index: Dictionary = _load_index(_category)
	if index.is_empty():
		return
	var columns: Array = index["columns"]
	var rows: Array = _filtered_rows(index)
	var cells: Array[Dictionary] = []
	var ids: Array[StringName] = []
	_rows_by_id.clear()
	for row: Dictionary in rows:
		var row_id := StringName(str(int(row["id"])))
		var cell: Dictionary[StringName, Variant] = {}
		var values: Array = row["values"]
		for column: int in columns.size():
			var value: Variant = values[column] if column < values.size() else null
			if value is float and columns[column]["type"] == "int":
				value = int(value)
			cell[StringName(columns[column]["key"])] = value
		cell[ICON_COLUMN] = row.get("icon")
		cells.append(cell)
		ids.append(row_id)
		_rows_by_id[row_id] = row
	_table.set_data(cells, ids)
	if _table.sort_column != &"" and _table.get_column(_table.sort_column) != null:
		_table.ordering_data(_table.sort_column, _table.sort_ascending)
	_count.text = "%d / %d" % [rows.size(), (index["rows"] as Array).size()]


## The index rows the filter buttons and the search keep, ranked by the search when it has a name.
func _filtered_rows(index: Dictionary) -> Array:
	var columns: Array = index["columns"]
	var filters: Array[Array] = []
	var words: PackedStringArray = []
	for token: String in _search.text.strip_edges().split(" ", false):
		var filter: Array = _parse_filter(token, columns)
		if filter.is_empty():
			words.append(token)
		else:
			filters.append(filter)
	var column_of: Dictionary = {}
	for column: int in columns.size():
		column_of[columns[column]["key"]] = column
	var rows: Array = (index["rows"] as Array).filter(func(row: Dictionary) -> bool:
		return _passes_facets(row, column_of) and _passes(row, filters))
	var text: String = " ".join(words)
	if text.is_valid_int():
		var digits: String = text.lstrip("0")
		rows = rows.filter(func(row: Dictionary) -> bool: return str(int(row["id"])).contains(digits))
	elif text != "":
		var names: PackedStringArray = []
		for row: Dictionary in rows:
			names.append(str(row["name"]))
		_fuzzy.max_results = maxi(rows.size(), 1)
		var matched: Array = []
		for result: FuzzySearchMatch in _fuzzy.search_all(text, names):
			matched.append(rows[result.original_index])
		rows = matched
	return rows


## [column, operator, value, numeric] for a filter token naming a column, or [] for a plain word.
func _parse_filter(token: String, columns: Array) -> Array:
	var found: RegExMatch = _filter_regex.search(token)
	if found == null:
		return []
	var wanted: String = found.get_string(1).to_lower()
	for column: int in columns.size():
		var spec: Dictionary = columns[column]
		var title_key: String = str(spec["title"]).to_lower().replace(" ", "")
		if wanted == str(spec["key"]).to_lower() or wanted == title_key:
			return [column, found.get_string(2), found.get_string(3).to_lower(), spec["type"] == "int"]
	return []


func _passes(row: Dictionary, filters: Array[Array]) -> bool:
	for filter: Array in filters:
		var values: Array = row["values"]
		var column: int = filter[0]
		var value: Variant = values[column] if column < values.size() else null
		var operator: String = filter[1]
		var wanted: String = filter[2]
		if filter[3] and wanted.is_valid_float():
			if value == null:
				return false
			var number: float = float(value)
			var target: float = wanted.to_float()
			var kept: bool = false
			match operator:
				":", "=":
					kept = number == target
				"!=":
					kept = number != target
				">":
					kept = number > target
				"<":
					kept = number < target
				">=":
					kept = number >= target
				"<=":
					kept = number <= target
			if not kept:
				return false
			continue
		var text: String = _format(value, filter[3]).to_lower()
		match operator:
			":", ">=", "<=", ">", "<":
				if not text.contains(wanted):
					return false
			"=":
				if text != wanted:
					return false
			"!=":
				if text.contains(wanted):
					return false
	return true

#endregion


#region Filter buttons

## The filter values of a row for a facet: its value, its listed values, or its number's band.
func _facet_values(row: Dictionary, spec: Dictionary, column: int) -> Array:
	var value: Variant = row["values"][column] if column < (row["values"] as Array).size() else null
	if value == null:
		return []
	var bands: int = int(spec.get("bands", 0))
	if bands > 0:
		return [int(float(value)) / bands * bands]
	var split: String = spec.get("split", "")
	if split != "":
		return Array(str(value).split(split, false))
	return [str(value)]


func _facet_label(spec: Dictionary, value: Variant) -> String:
	var bands: int = int(spec.get("bands", 0))
	if bands > 0:
		return "%d-%d" % [int(value), int(value) + bands - 1]
	return str(value)


## One row of toggle buttons per facet: each value with its count and icon (the facet's, else an entry's).
func _build_facets(index: Dictionary) -> void:
	for child: Node in _facets.get_children():
		child.queue_free()
	_facet_specs.clear()
	var column_of: Dictionary = {}
	var columns: Array = index["columns"]
	for column: int in columns.size():
		column_of[columns[column]["key"]] = column
	var stored: Dictionary = _setting("facets/" + _category, {})
	_active_facets.clear()
	for spec: Dictionary in index.get("facets", []):
		var key: String = spec["key"]
		if not column_of.has(key):
			continue
		_facet_specs[key] = spec
		var counts: Dictionary = {}
		var icons: Dictionary = {}
		for row: Dictionary in index["rows"]:
			for value: Variant in _facet_values(row, spec, column_of[key]):
				counts[value] = int(counts.get(value, 0)) + 1
				if not icons.has(value) and row.get("icon") != null:
					icons[value] = row["icon"]
		var values: Array = counts.keys()
		if int(spec.get("bands", 0)) > 0:
			values.sort()
		else:
			values.sort_custom(func(a: Variant, b: Variant) -> bool:
				return counts[a] > counts[b] or (counts[a] == counts[b] and str(a) < str(b)))
		values = values.slice(0, MAX_FACET_VALUES)
		var active: Dictionary = {}
		for value: Variant in stored.get(key, []):
			if counts.has(value):
				active[value] = true
		_active_facets[key] = active
		var row_node: HBoxContainer = FACET_ROW_SCENE.instantiate()
		_facets.add_child(row_node)
		(row_node.get_node(^"%Title") as Label).text = str(spec["title"])
		var buttons: HFlowContainer = row_node.get_node(^"%Buttons")
		var colors: Dictionary = spec.get("colors", {})
		for value: Variant in values:
			var button: Button = FACET_BUTTON_SCENE.instantiate()
			button.text = "%s (%d)" % [_facet_label(spec, value), counts[value]]
			if colors.has(str(value)):
				button.icon = _swatch(colors[str(value)])
			elif int(spec.get("bands", 0)) == 0:
				button.icon = _icon(icons.get(value))
			button.button_pressed = active.has(value)
			button.toggled.connect(_on_facet_toggled.bind(key, value))
			buttons.add_child(button)
	_fit_facets.call_deferred()


## The filter rows take their height (once laid out at the screen's width), scrolling past MAX_FACETS_HEIGHT.
func _fit_facets() -> void:
	await get_tree().process_frame
	_facet_scroll.custom_minimum_size.y = minf(_facets.get_combined_minimum_size().y, MAX_FACETS_HEIGHT)


func _passes_facets(row: Dictionary, column_of: Dictionary) -> bool:
	for key: String in _active_facets:
		var active: Dictionary = _active_facets[key]
		if active.is_empty():
			continue
		var matched: bool = false
		for value: Variant in _facet_values(row, _facet_specs[key], column_of[key]):
			if active.has(value):
				matched = true
				break
		if not matched:
			return false
	return true


func _store_facets() -> void:
	var stored: Dictionary = {}
	for key: String in _active_facets:
		if not _active_facets[key].is_empty():
			stored[key] = _active_facets[key].keys()
	_set_setting("facets/" + _category, stored)

#endregion


#region Actions

func _selected_row() -> Dictionary:
	return _rows_by_id.get(_table.focused_row, {})


func _inspect(row: Dictionary) -> void:
	if row.is_empty() or not Engine.is_editor_hint() or not ResourceLoader.exists(row["path"]):
		return
	var resource: Resource = load(row["path"])
	var focused: Resource = _follow(resource, row.get("focus", []))
	EditorInterface.edit_resource(focused if focused != null else resource)


## The resource at [param path] inside [param resource] (property names, dictionary keys and array indices, e.g.
## ["mobs", 2, "items", 5] for one drop of a drop table), or null when the path doesn't lead to one.
func _follow(resource: Resource, path: Array) -> Resource:
	var current: Variant = resource
	for step: Variant in path:
		# JSON numbers come back as floats; the table's keys and indices are ints.
		if step is float:
			step = int(step)
		if current is Object and (step is String or step is StringName):
			current = (current as Object).get(StringName(step))
		elif current is Dictionary:
			current = (current as Dictionary).get(step)
		elif current is Array and step is int and step < (current as Array).size():
			current = (current as Array)[step]
		else:
			return null
	return current as Resource if current is Resource else null


## Opens the row's scene when it has one, else shows its resource in the FileSystem dock.
func _open(row: Dictionary) -> void:
	if row.is_empty() or not Engine.is_editor_hint():
		return
	var scene: String = row.get("scene", "")
	if scene != "" and ResourceLoader.exists(scene):
		EditorInterface.open_scene_from_path(scene)
	else:
		EditorInterface.select_file(row["path"])


func _popup_at_mouse(menu: PopupMenu) -> void:
	menu.reset_size()
	menu.popup(Rect2i(DisplayServer.mouse_get_position(), Vector2i.ZERO))


## The Columns menu: one check per column.
func _fill_columns_menu() -> void:
	var popup: PopupMenu = _columns_menu.get_popup()
	popup.clear()
	var index: Dictionary = _load_index(_category)
	if index.is_empty():
		return
	var hidden: PackedStringArray = _setting("hidden/" + _category, PackedStringArray())
	var specs: Array[Dictionary] = _column_specs(index)
	for number: int in specs.size():
		var spec: Dictionary = specs[number]
		popup.add_check_item(str(spec["title"]), number)
		popup.set_item_checked(number, spec["key"] not in hidden)
		popup.set_item_metadata(number, spec["key"])
		# The name stays: rows need something to read.
		popup.set_item_disabled(number, spec["key"] == "name")


func _set_column_hidden(key: String, hidden_now: bool) -> void:
	var hidden: PackedStringArray = _setting("hidden/" + _category, PackedStringArray())
	if hidden_now and key not in hidden:
		hidden.append(key)
	elif not hidden_now and key in hidden:
		hidden.remove_at(hidden.find(key))
	_set_setting("hidden/" + _category, hidden)
	_apply_columns(_load_index(_category))
	_refresh_rows()

#endregion


#region Signals

## Opens the Drops page filtered to a mob's or reactor's drops, or to the drops of an item.
func _show_related_drops(row: Dictionary) -> void:
	if row.is_empty() or not RELATED_DROPS_FILTERS.has(_category):
		return
	_search.text = RELATED_DROPS_FILTERS[_category] % int(row["id"])
	# The Drops page's own filter buttons would hide rows the filter asks for.
	_set_setting("facets/drops", {})
	for item: int in _categories.item_count:
		if _categories.get_item_metadata(item) == "drops":
			_categories.select(item)
			_on_categories_item_selected(item)
			return


func _on_categories_item_selected(item: int) -> void:
	_player.stop()
	AudioCellType.playing = ""
	_category = _categories.get_item_metadata(item)
	_set_setting("category", _category)
	_table.sort_column = &""
	_table.clear_filter()
	_show_category()


func _on_facet_toggled(pressed: bool, key: String, value: Variant) -> void:
	if pressed:
		_active_facets[key][value] = true
	else:
		_active_facets[key].erase(value)
	_store_facets()
	_refresh_rows()


func _on_search_text_changed(_text: String) -> void:
	_search_delay.start()


func _on_search_text_submitted(_text: String) -> void:
	_search_delay.stop()
	_refresh_rows()


func _on_search_delay_timeout() -> void:
	_refresh_rows()


func _on_clear_filters_pressed() -> void:
	_search.text = ""
	_table.clear_filter()
	_set_setting("facets/" + _category, {})
	_show_category()


func _on_reload_pressed() -> void:
	_indexes.clear()
	_index_times.clear()
	_pages.clear()
	_icons.clear()
	_fill_roots()
	_fill_categories()
	_show_category()


func _on_roots_item_selected(index: int) -> void:
	_asset_root = _roots.get_item_metadata(index)
	_on_reload_pressed()


## Shows the index again when the converter rewrote it while the editor was open.
func _on_filesystem_changed() -> void:
	var path: String = _index_path(_category)
	if FileAccess.file_exists(path) and _index_times.get(_category, -1) != FileAccess.get_modified_time(path):
		_on_reload_pressed()


func _on_table_cell_selected(row_id: StringName, col: StringName) -> void:
	if row_id == &"":
		return
	var config: ColumnConfig = _table.get_column(col)
	if config != null and config.cell_type_override == AudioCellType:
		_toggle_sound(_table.get_cell_value(row_id, col))
		return
	_inspect(_rows_by_id.get(row_id, {}))


## Plays [param path] (a sound's res:// path), or stops it when it is the one playing.
func _toggle_sound(path: Variant) -> void:
	if not path is String or not (path as String).begins_with("res://"):
		return
	if AudioCellType.playing == path and _player.playing:
		_player.stop()
		AudioCellType.playing = ""
	else:
		var stream: AudioStream = load(path) as AudioStream
		if stream == null:
			return
		if stream is AudioStreamMP3:
			(stream as AudioStreamMP3).loop = false
		elif stream is AudioStreamOggVorbis:
			(stream as AudioStreamOggVorbis).loop = false
		_player.stream = stream
		_player.play()
		AudioCellType.playing = path
	_table.queue_redraw()


func _on_player_finished() -> void:
	AudioCellType.playing = ""
	_table.queue_redraw()


func _on_table_cell_activated(row_id: StringName, _col: StringName) -> void:
	_open(_rows_by_id.get(row_id, {}))


func _on_table_cell_right_selected(row_id: StringName, _col: StringName, _mouse_position: Vector2) -> void:
	_menu_row = _rows_by_id.get(row_id, {})
	if _menu_row.is_empty():
		return
	var scene: String = _menu_row.get("scene", "")
	_menu.set_item_disabled(_menu.get_item_index(MenuId.OPEN_SCENE), scene == "" or not ResourceLoader.exists(scene))
	_menu.set_item_disabled(_menu.get_item_index(MenuId.REMOVE_DROP), not _can_remove(_menu_row))
	var show_drops: int = _menu.get_item_index(MenuId.SHOW_DROPS)
	_menu.set_item_text(show_drops, "Show Who Drops This" if _category in ["equips", "items"] else "Show Drops")
	_menu.set_item_disabled(show_drops, not RELATED_DROPS_FILTERS.has(_category))
	_popup_at_mouse(_menu)


func _on_row_menu_id_pressed(id: int) -> void:
	match id:
		MenuId.INSPECT:
			_inspect(_menu_row)
		MenuId.OPEN_SCENE:
			_open(_menu_row)
		MenuId.SHOW_FILE:
			if Engine.is_editor_hint():
				EditorInterface.select_file(_menu_row["path"])
		MenuId.COPY_ID:
			DisplayServer.clipboard_set(str(int(_menu_row["id"])))
		MenuId.COPY_NAME:
			DisplayServer.clipboard_set(str(_menu_row["name"]))
		MenuId.COPY_PATH:
			DisplayServer.clipboard_set(str(_menu_row["path"]))
		MenuId.SHOW_DROPS:
			_show_related_drops(_menu_row)
		MenuId.REMOVE_DROP:
			_ask_remove(_menu_row)


#region Removing drops

## Drop rows can be removed (they know where they sit in the drop table).
func _can_remove(row: Dictionary) -> bool:
	return _category == "drops" and (row.get("focus", []) as Array).size() >= 2


## The value of a row's column [param key], or null.
func _row_value(row: Dictionary, key: String) -> Variant:
	var columns: Array = _load_index(_category).get("columns", [])
	for column: int in columns.size():
		if columns[column]["key"] == key:
			return row["values"][column]
	return null


func _ask_remove(row: Dictionary) -> void:
	if not _can_remove(row):
		return
	_removing_row = row
	_remove_dialog.dialog_text = ("Remove %s from %s's drops?\n\nThis saves %s and lists the drop in %s, "
			+ "so rebuilding the table leaves it out. Delete that line and rebuild to bring it back.") % [
			row["name"], _row_value(row, "owner"), str(row["path"]).get_file(), REMOVED_DROPS_FILE.get_file()]
	_remove_dialog.popup_centered()


func _on_remove_dialog_confirmed() -> void:
	_remove_drop(_removing_row)
	_removing_row = {}


## Removes a drop row's entry from the drop table and saves it, lists it in removed_drops.tsv, and updates the index.
func _remove_drop(row: Dictionary) -> void:
	var focus: Array = row.get("focus", [])
	var table: Resource = load(row["path"])
	var group: Resource = _follow(table, focus.slice(0, 2)) if table != null else null
	if group == null:
		push_error("Data screen: %s has no drops at %s" % [row["path"], focus.slice(0, 2)])
		return
	var item_id: int = 0
	if focus.size() >= 4:
		var number: int = int(focus[3])
		var items: Array = group.get(&"items")
		var expected: Variant = _row_value(row, "item")
		if number >= items.size() or expected == null or int(items[number].get(&"item_id")) != int(expected):
			push_error("Data screen: the drop table changed since the index was built; reload and try again")
			return
		item_id = int(expected)
		items.remove_at(number)
		group.set(&"items", items)
	else:
		# The mesos row: the group drops no mesos any more.
		group.set(&"meso_chance", 0.0)
		group.set(&"meso_min", 0)
		group.set(&"meso_max", 0)
		group.set(&"meso_source", "")
	var error: Error = ResourceSaver.save(table)
	if error != OK:
		push_error("Data screen: can't save %s (%s)" % [row["path"], error_string(error)])
		return
	if Engine.is_editor_hint():
		EditorInterface.get_resource_filesystem().update_file(row["path"])
	var kind: String = "reactor" if str(focus[0]) == "reactors" else "mob"
	_record_removed(kind, int(focus[1]), item_id, str(_row_value(row, "owner")), str(row["name"]))
	_drop_index_row(row, focus)
	if Engine.is_editor_hint():
		EditorInterface.edit_resource(group)


## Appends the drop to removed_drops.tsv (with its header when the file is new).
func _record_removed(kind: String, owner_id: int, item_id: int, owner: String, item: String) -> void:
	var path: String = ProjectSettings.globalize_path("res://").path_join(REMOVED_DROPS_FILE).simplify_path()
	var is_new: bool = not FileAccess.file_exists(path)
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE if is_new else FileAccess.READ_WRITE)
	if file == null:
		push_error("Data screen: can't write %s (%s)" % [path, error_string(FileAccess.get_open_error())])
		return
	if is_new:
		file.store_line(REMOVED_DROPS_HEADER)
	file.seek_end()
	var fields: PackedStringArray = [kind, str(owner_id), str(item_id), owner.replace("\t", " "),
			item.replace("\t", " "), Time.get_date_string_from_system()]
	file.store_line("\t".join(fields))


## Takes the row out of the loaded index (and the file), shifting the later entries of the same group down one.
func _drop_index_row(row: Dictionary, focus: Array) -> void:
	var index: Dictionary = _load_index(_category)
	var rows: Array = index["rows"]
	rows.erase(row)
	if focus.size() >= 4:
		for other: Dictionary in rows:
			var other_focus: Array = other.get("focus", [])
			if (other_focus.size() >= 4 and str(other_focus[0]) == str(focus[0])
					and int(other_focus[1]) == int(focus[1]) and int(other_focus[3]) > int(focus[3])):
				other_focus[3] = int(other_focus[3]) - 1
	var path: String = _index_path(_category)
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(index))
		file.close()
		_index_times[_category] = FileAccess.get_modified_time(path)
	_fill_categories()
	_show_category()

#endregion


#region Editing drops

## Notes an Inspector edit to an entry of the drop table (saved, listed and shown once the edits pause).
func _on_inspector_property_edited(property: String) -> void:
	var edited: Object = EditorInterface.get_inspector().get_edited_object()
	if not edited is Resource or not (edited as Resource).resource_path.begins_with(DROP_TABLE_PATH + "::"):
		return
	var place: Dictionary = _drop_place(edited)
	if place.is_empty():
		return
	_table_edited = true
	_edit_delay.start()
	var kept: PackedStringArray = KEPT_MESO_FIELDS if place["item_id"] == 0 else KEPT_ITEM_FIELDS
	if property not in kept:
		push_warning("Data screen: the drop table is saved, but a rebuild resets %s (only %s are kept)"
				% [property, ", ".join(kept)])
		return
	var key: String = "%s|%d|%d|%s" % [place["kind"], place["owner_id"], place["item_id"], property]
	_pending_edits[key] = [place["kind"], place["owner_id"], place["item_id"], property]


## Where [param edited] sits in the drop table: kind ("mob" / "reactor"), owner_id, item_id (0 for a whole
## mob's or reactor's drops, which hold its mesos), group (its MobDropsData) and focus (its index path); or {}.
func _drop_place(edited: Object) -> Dictionary:
	var table: Resource = load(DROP_TABLE_PATH)
	for key: String in ["mobs", "reactors"]:
		var groups: Dictionary = table.get(key)
		for owner_id: int in groups:
			var group: Resource = groups[owner_id]
			var kind: String = "mob" if key == "mobs" else "reactor"
			if group == edited:
				return {"kind": kind, "owner_id": owner_id, "item_id": 0, "group": group, "focus": [key, owner_id]}
			if not edited is DropEntryData:
				continue
			var items: Array = group.get(&"items")
			var number: int = items.find(edited)
			if number >= 0:
				return {"kind": kind, "owner_id": owner_id, "item_id": int(edited.get(&"item_id")), "group": group,
						"focus": [key, owner_id, "items", number]}
	return {}


func _on_edit_delay_timeout() -> void:
	if not _table_edited:
		return
	_table_edited = false
	var table: Resource = load(DROP_TABLE_PATH)
	var error: Error = ResourceSaver.save(table)
	if error != OK:
		push_error("Data screen: can't save %s (%s)" % [DROP_TABLE_PATH, error_string(error)])
		return
	if Engine.is_editor_hint():
		EditorInterface.get_resource_filesystem().update_file(DROP_TABLE_PATH)
	var edits: Array = _pending_edits.values()
	_pending_edits.clear()
	if edits.is_empty():
		return
	_record_edits(table, edits)
	_update_drop_rows(table, edits)


## The value of a drop field as edited_drops.tsv keeps it.
func _value_text(value: Variant) -> String:
	if value is bool:
		return "true" if value else "false"
	return str(value)


## Writes [param edits] into edited_drops.tsv, each replacing an earlier line for the same drop and field.
func _record_edits(table: Resource, edits: Array) -> void:
	var path: String = ProjectSettings.globalize_path("res://").path_join(EDITED_DROPS_FILE).simplify_path()
	var lines: Dictionary = {}
	if FileAccess.file_exists(path):
		for line: String in FileAccess.get_file_as_string(path).split("\n", false):
			var fields: PackedStringArray = line.strip_edges(false, true).split("\t")
			if fields.size() >= 5 and fields[0] != "kind":
				lines["|".join(fields.slice(0, 4))] = line.strip_edges(false, true)
	var drops: Dictionary = _load_index("drops")
	for edit: Array in edits:
		var kind: String = edit[0]
		var owner_id: int = edit[1]
		var item_id: int = edit[2]
		var field: String = edit[3]
		var group: Resource = table.get("mobs" if kind == "mob" else "reactors").get(owner_id)
		var target: Resource = group
		if item_id != 0:
			target = null
			for entry: Resource in group.get(&"items"):
				if int(entry.get(&"item_id")) == item_id:
					target = entry
					break
		if target == null:
			continue
		var row: Dictionary = _find_drop_row(drops, "mobs" if kind == "mob" else "reactors", owner_id, item_id, group)
		var owner: String = str(_drop_row_value(drops, row, "owner")) if not row.is_empty() else str(owner_id)
		var item: String = str(row.get("name", "Mesos" if item_id == 0 else str(item_id)))
		var fields: PackedStringArray = [kind, str(owner_id), str(item_id), field, _value_text(target.get(field)),
				owner.replace("\t", " "), item.replace("\t", " "), Time.get_date_string_from_system()]
		lines["|".join(fields.slice(0, 4))] = "\t".join(fields)
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("Data screen: can't write %s (%s)" % [path, error_string(FileAccess.get_open_error())])
		return
	file.store_line(EDITED_DROPS_HEADER)
	for line: String in lines.values():
		file.store_line(line)


## The drops index row of an owner's item (item id 0: its mesos row), or {}.
func _find_drop_row(drops: Dictionary, key: String, owner_id: int, item_id: int, group: Resource) -> Dictionary:
	var number: int = -1
	if item_id != 0:
		var items: Array = group.get(&"items")
		for position: int in items.size():
			if int(items[position].get(&"item_id")) == item_id:
				number = position
				break
	for row: Dictionary in drops.get("rows", []):
		var focus: Array = row.get("focus", [])
		if focus.size() < 2 or str(focus[0]) != key or int(focus[1]) != owner_id:
			continue
		if (item_id == 0 and focus.size() == 2) or (item_id != 0 and focus.size() >= 4 and int(focus[3]) == number):
			return row
	return {}


func _drop_row_value(drops: Dictionary, row: Dictionary, key: String) -> Variant:
	var columns: Array = drops.get("columns", [])
	for column: int in columns.size():
		if columns[column]["key"] == key:
			return row["values"][column]
	return null


func _set_drop_row_value(drops: Dictionary, row: Dictionary, key: String, value: Variant) -> void:
	var columns: Array = drops.get("columns", [])
	for column: int in columns.size():
		if columns[column]["key"] == key:
			row["values"][column] = value


## Shows the edited chances, counts and confirmations in the drops index (and its file).
func _update_drop_rows(table: Resource, edits: Array) -> void:
	var drops: Dictionary = _load_index("drops")
	if drops.is_empty():
		return
	for edit: Array in edits:
		var key: String = "mobs" if edit[0] == "mob" else "reactors"
		var group: Resource = table.get(key).get(edit[1])
		var row: Dictionary = _find_drop_row(drops, key, edit[1], edit[2], group)
		if row.is_empty():
			continue
		var chance: float
		var low: int
		var high: int
		if edit[2] == 0:
			chance = group.get(&"meso_chance")
			low = group.get(&"meso_min")
			high = group.get(&"meso_max")
		else:
			var entry: Resource = _follow(table, row["focus"])
			chance = entry.get(&"chance")
			low = entry.get(&"min_count")
			high = entry.get(&"max_count")
			var confirmed: bool = (entry.get(&"observed") or entry.get(&"in_msea_reference")
					or float(entry.get(&"community_up")) > float(entry.get(&"community_down")))
			_set_drop_row_value(drops, row, "confirmed", "Yes" if confirmed else "No")
		_set_drop_row_value(drops, row, "chance", snappedf(chance * 100.0, 0.0001))
		_set_drop_row_value(drops, row, "count", str(low) if low == high else "%d-%d" % [low, high])
	var path: String = _index_path("drops")
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(drops))
		file.close()
		_index_times["drops"] = FileAccess.get_modified_time(path)
	if _category == "drops":
		_refresh_rows()

#endregion


func _on_table_header_right_clicked(column: StringName) -> void:
	_header_column = column
	var config: ColumnConfig = _table.get_column(column)
	_header_menu.set_item_checked(_header_menu.get_item_index(HeaderMenuId.FREEZE), config != null and config.frozen)
	_header_menu.set_item_disabled(_header_menu.get_item_index(HeaderMenuId.HIDE), column == &"name")
	_popup_at_mouse(_header_menu)


func _on_header_menu_id_pressed(id: int) -> void:
	match id:
		HeaderMenuId.HIDE:
			_set_column_hidden(_header_column, true)
		HeaderMenuId.FREEZE:
			var config: ColumnConfig = _table.get_column(_header_column)
			if config == null:
				return
			var frozen: PackedStringArray = _setting("frozen/" + _category, DEFAULT_FROZEN)
			if config.frozen:
				frozen.remove_at(frozen.find(String(_header_column)))
			else:
				frozen.append(_header_column)
			_set_setting("frozen/" + _category, frozen)
			_table.set_column_frozen(_header_column, not config.frozen)
		HeaderMenuId.RESET_WIDTHS:
			_set_setting("widths/" + _category, {})
			_apply_columns(_load_index(_category))


func _on_columns_menu_id_pressed(id: int) -> void:
	var popup: PopupMenu = _columns_menu.get_popup()
	var item: int = popup.get_item_index(id)
	var shown: bool = not popup.is_item_checked(item)
	popup.set_item_checked(item, shown)
	_set_column_hidden(popup.get_item_metadata(item), not shown)


func _on_table_column_resized(column: StringName, new_width: float) -> void:
	var widths: Dictionary = _setting("widths/" + _category, {})
	widths[String(column)] = new_width
	_set_setting("widths/" + _category, widths)

#endregion
