## The Character Info window's item list (UI/CharacterInfo.img/ItemList; ui-windows.md 35): 246 × 160, docked at
## the info window's x 317. It lists the character's equipped items, 3 rows at a time from (9, 31), 38 apart
## ("ItemListEntry/backgrnd" 211 × 35 + "entryMargin" 3). A row has the icon centered on x 18 with its base at y 33,
## the name at (43, 1) and "ReqLv" (#4A6AAF, Arial 11) at (43, 19) with the required level at (79, 19), Arial 12. The
## VScr4 bar sits at (225, 31), 115 long; "button:hide" closes the list. The order is the equip slot order
## (assumed, matching the live screenshots), and the wheel scrolls one row (assumed). Its scene
## (res://ui/<client>/CharacterItemList.tscn, made by [method build_extras]) holds the art, the rows (back, icon,
## name, label, level), the hide button and the scroll bar.
class_name CharacterItemList
extends Control

const UI_NAME: String = "CharacterInfo"
const SCENE_NAME: String = "CharacterItemList"
const ROOT: String = "ItemList/"
const ENTRY: String = "ItemListEntry/"
const ICON_HALF_WIDTH: float = 16.0
const FONT_SIZE: int = 12
const LABEL_FONT_SIZE: int = 11
const LEVEL_LABEL: String = "ReqLv"
const LEVEL_LABEL_COLOR := Color8(0x4A, 0x6A, 0xAF)
const ROWS: NodePath = ^"Rows"
const SCROLL: NodePath = ^"Scroll"

## The equipped items in slot order: inventory entries ([item id, 1, its own stats]; a bare id is the template).
var items: Array = []
## Where the hovered row's item tooltip goes (the HUD's popups; none: no tooltips).
var tool_tip_layer: Control
## The viewer's own stats: the tooltip's requirements turn red only where these fall short.
var stats: CharacterStats
var _tool_tips: Array[ItemToolTip] = []
var _tool_tip_key: String = ""
var _first: int = 0
var _layout: UiLayoutData
var _scroll: UiScrollBar


static func create() -> CharacterItemList:
	var list := UiSceneBuilder.instantiate(SCENE_NAME) as CharacterItemList
	if list != null:
		return list
	list = CharacterItemList.new()
	list.build_extras()
	return list


## Adds the list's nodes (saved with its scene): the background, one row per visible entry, the hide button and the
## scroll bar.
func build_extras() -> void:
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	if layout == null:
		return
	var background: TextureRect = UiSceneBuilder.make_canvas(layout, ROOT + "backgrnd")
	background.name = "Background"
	add_child(background)
	size = background.size
	var holder := Control.new()
	holder.name = String(ROWS)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)
	var entry_back: SpriteData = layout.get_canvas(ENTRY + "backgrnd")
	var pitch: float = (float(entry_back.texture.get_height()) if entry_back != null else 35.0) + int(
		layout.get_value(ROOT + "entryMargin", 3)
	)
	var top_left := Vector2(layout.get_vector(ROOT + "vector:entryList_lt"))
	for index: int in int(layout.get_value(ROOT + "entryCount", 3)):
		var row := Control.new()
		row.name = "Row%d" % index
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.position = top_left + Vector2(0, pitch * index)
		holder.add_child(row)
		var back: TextureRect = UiSceneBuilder.make_canvas(layout, ENTRY + "backgrnd")
		back.name = "Back"
		back.position = Vector2.ZERO
		row.add_child(back)
		var icon := TextureRect.new()
		icon.name = "Icon"
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(icon)
		row.add_child(_make_text("Name", FONT_SIZE, Color.BLACK, Vector2(layout.get_vector(ENTRY + "posName"))))
		var label: UiText = _make_text(
			"Label",
			LABEL_FONT_SIZE,
			LEVEL_LABEL_COLOR,
			Vector2(layout.get_vector(ENTRY + "posLevelLabel")),
		)
		label.text = LEVEL_LABEL
		row.add_child(label)
		row.add_child(_make_text("Level", FONT_SIZE, Color.BLACK, Vector2(layout.get_vector(ENTRY + "posLevel"))))
	var hide_button: TextureButton = UiSceneBuilder.make_button(layout, ROOT + "button:hide")
	hide_button.name = "hide"
	add_child(hide_button)
	var scroll := UiScrollBar.new()
	scroll.name = String(SCROLL)
	scroll.pieces = str(layout.get_value(ROOT + "scroll:entryScroll/path", "UI/Basic.img/VScr4")).get_file()
	scroll.position = Vector2(layout.get_vector(ROOT + "scroll:entryScroll/lt"))
	scroll.size = Vector2(15, int(layout.get_value(ROOT + "scroll:entryScroll/length", 115)))
	add_child(scroll)


static func _make_text(text_name: String, font_size: int, color: Color, at: Vector2) -> UiText:
	var text := UiText.new()
	text.name = text_name
	text.font = Assets.ui_font(font_size)
	text.font_size = font_size
	text.color = color
	text.position = at
	return text


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_layout = Assets.ui_layout(UI_NAME)
	if _layout == null or not has_node(SCROLL):
		return
	var hide_button: TextureButton = get_node(^"hide")
	hide_button.pressed.connect(
		func() -> void:
			visible = false,
	)
	_scroll = get_node(SCROLL)
	_scroll.scrolled.connect(
		func(first: int) -> void:
			_first = first
			_show_rows(),
	)
	set_items(items)


## Lists [param item_ids] from the top.
func set_items(item_ids: Array) -> void:
	items = item_ids
	_first = 0
	if _scroll != null:
		_scroll.set_range(items.size(), _get_count(), 0)
		_show_rows()


func _get_count() -> int:
	return int(_layout.get_value(ROOT + "entryCount", 3))


## Fills the rows from [member _first]: the icon centered on posIcon's x with its base at its y, the name and the
## required level.
func _show_rows() -> void:
	var icon_at := Vector2(_layout.get_vector(ENTRY + "posIcon")) - Vector2(ICON_HALF_WIDTH, 0)
	var holder: Control = get_node(ROWS)
	for row: int in holder.get_child_count():
		var row_node: Control = holder.get_child(row)
		row_node.visible = _first + row < items.size()
		if not row_node.visible:
			continue
		var item_id: int = int(get_entry(_first + row)[0])
		var icon_art: SpriteData = ItemSlot.get_icon(item_id)
		var icon: TextureRect = row_node.get_node(^"Icon")
		icon.texture = icon_art.texture if icon_art != null else null
		if icon_art != null:
			icon.position = icon_at - Vector2(icon_art.origin)
			icon.size = icon_art.texture.get_size()
		var item: ItemData = Assets.item(item_id)
		(row_node.get_node(^"Name") as UiText).text = item.item_name if item != null else ""
		(row_node.get_node(^"Level") as UiText).text = str(int(item.info.get("reqLevel", 0)) if item != null else 0)


## The hovered row's item tooltip at the cursor, with the equip's own stats (the user, 2026-10-28: live shows the
## character's real equips here).
func _process(_delta: float) -> void:
	if tool_tip_layer == null or _layout == null:
		return
	var entry: Array = []
	if visible and get_viewport().gui_get_hovered_control() == self:
		entry = get_entry_at(get_local_mouse_position())
	_tool_tip_key = ItemToolTip.update_hover(
		tool_tip_layer,
		_tool_tips,
		_tool_tip_key,
		str(entry),
		entry,
		{ },
		stats,
		false,
	)


## The item entry of the shown row under the list point [param at] (its entry background), empty for none.
func get_entry_at(at: Vector2) -> Array:
	var holder: Control = get_node(ROWS)
	for row: int in holder.get_child_count():
		var row_node: Control = holder.get_child(row)
		var back: Control = row_node.get_node(^"Back")
		if row_node.visible and Rect2(row_node.position, back.size).has_point(at):
			return get_entry(_first + row)
	return []


## Item [param index]'s entry ([item id, count, stats]; a bare id becomes [id, 1]).
func get_entry(index: int) -> Array:
	var item: Variant = items[index]
	return item if item is Array else [int(item), 1]


func _exit_tree() -> void:
	for tip: ItemToolTip in _tool_tips:
		tip.queue_free()
	_tool_tips.clear()


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var step: int = -1 if click.button_index == MOUSE_BUTTON_WHEEL_UP else 1
		_scroll.set_range(items.size(), _get_count(), _first + step)
		_first = _scroll.first
		_show_rows()
	if click != null:
		accept_event()
