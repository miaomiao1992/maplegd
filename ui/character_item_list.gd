## The Character Info window's item list (UI/CharacterInfo.img/ItemList; ui-windows.md 35): 246 × 160, docked at
## the info window's x 317. It lists the character's equipped items, 3 rows at a time from (9, 31), 38 apart
## ("ItemListEntry/backgrnd" 211 × 35 + "entryMargin" 3). A row has the icon centered on x 18 with its base at y 33,
## the name at (43, 1) and "ReqLv" (#4A6AAF, Arial 11) at (43, 19) with the required level at (79, 19), Arial 12. The
## VScr4 bar sits at (225, 31), 115 long; "button:hide" closes the list. The order is the equip slot order
## (assumed, matching the live screenshots), and the wheel scrolls one row (assumed).
class_name CharacterItemList
extends Control

const UI_NAME: String = "CharacterInfo"
const ROOT: String = "ItemList/"
const ENTRY: String = "ItemListEntry/"
const ICON_HALF_WIDTH: float = 16.0
const FONT_SIZE: int = 12
const LABEL_FONT_SIZE: int = 11
const LEVEL_LABEL: String = "ReqLv"
const LEVEL_LABEL_COLOR := Color8(0x4A, 0x6A, 0xAF)

## Equipped item ids, in slot order.
var items: Array = []
var _first: int = 0
var _layout: UiLayoutData
var _scroll: UiScrollBar
var _list: Control


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_layout = Assets.ui_layout(UI_NAME)
	if _layout == null:
		return
	var background: TextureRect = UiSceneBuilder.make_canvas(_layout, ROOT + "backgrnd")
	add_child(background)
	size = background.size
	_list = Control.new()
	_list.size = size
	_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list.draw.connect(_draw_entries)
	add_child(_list)
	var hide_button: TextureButton = UiSceneBuilder.make_button(_layout, ROOT + "button:hide")
	hide_button.name = "hide"
	Hud.add_button_sounds(hide_button)
	hide_button.pressed.connect(func() -> void: visible = false)
	add_child(hide_button)
	_scroll = UiScrollBar.new()
	_scroll.pieces = str(_layout.get_value(ROOT + "scroll:entryScroll/path", "UI/Basic.img/VScr4")).get_file()
	_scroll.position = Vector2(_layout.get_vector(ROOT + "scroll:entryScroll/lt"))
	_scroll.size = Vector2(15, int(_layout.get_value(ROOT + "scroll:entryScroll/length", 115)))
	_scroll.scrolled.connect(func(first: int) -> void:
		_first = first
		_list.queue_redraw())
	add_child(_scroll)
	set_items(items)


## Lists [param item_ids] from the top.
func set_items(item_ids: Array) -> void:
	items = item_ids
	_first = 0
	if _scroll != null:
		_scroll.set_range(items.size(), _get_count(), 0)
		_list.queue_redraw()


func _get_count() -> int:
	return int(_layout.get_value(ROOT + "entryCount", 3))


func _draw_entries() -> void:
	var entry_back: SpriteData = _layout.get_canvas(ENTRY + "backgrnd")
	var font: Font = Assets.ui_font(FONT_SIZE)
	if entry_back == null or font == null:
		return
	var pitch: float = entry_back.texture.get_height() + int(_layout.get_value(ROOT + "entryMargin", 3))
	var top_left := Vector2(_layout.get_vector(ROOT + "vector:entryList_lt"))
	var icon_at := Vector2(_layout.get_vector(ENTRY + "posIcon")) - Vector2(ICON_HALF_WIDTH, 0)
	var name_at := Vector2(_layout.get_vector(ENTRY + "posName"))
	var label_at := Vector2(_layout.get_vector(ENTRY + "posLevelLabel"))
	var level_at := Vector2(_layout.get_vector(ENTRY + "posLevel"))
	var ascent: float = font.get_ascent(FONT_SIZE)
	var label_font: Font = Assets.ui_font(LABEL_FONT_SIZE)
	if label_font == null:
		label_font = font
	for row: int in mini(_get_count(), items.size() - _first):
		var item_id: int = int(items[_first + row])
		var at: Vector2 = top_left + Vector2(0, pitch * row)
		_list.draw_texture(entry_back.texture, at)
		var icon: SpriteData = ItemSlot.get_icon(item_id)
		if icon != null:
			_list.draw_texture(icon.texture, at + icon_at - Vector2(icon.origin))
		var item: ItemData = Assets.item(item_id)
		var item_name: String = item.item_name if item != null else ""
		var required: int = int(item.info.get("reqLevel", 0)) if item != null else 0
		_list.draw_string(font, at + name_at + Vector2(0, ascent), item_name, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE,
				Color.BLACK)
		_list.draw_string(label_font, at + label_at + Vector2(0, label_font.get_ascent(LABEL_FONT_SIZE)), LEVEL_LABEL,
				HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_FONT_SIZE, LEVEL_LABEL_COLOR)
		_list.draw_string(font, at + level_at + Vector2(0, ascent), str(required), HORIZONTAL_ALIGNMENT_LEFT, -1,
				FONT_SIZE, Color.BLACK)


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var step: int = -1 if click.button_index == MOUSE_BUTTON_WHEEL_UP else 1
		_scroll.set_range(items.size(), _get_count(), _first + step)
		_first = _scroll.first
		_list.queue_redraw()
	if click != null:
		accept_event()
