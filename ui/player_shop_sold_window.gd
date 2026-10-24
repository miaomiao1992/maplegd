## The player shop's sold-items window (social.md "Player shops" 10; UI/PlayerShop.img/SoldItems, 235 × 278), opened
## beside the store by "sold items": one entry per sale in (5, 31)-(207, 264), 58 px apart (4 at once), the item's icon
## bottom-centered on (20, 49) and three lines at (44, 4) / (44, 21) / (44, 39) (Arial 12 black, cut to 160 px): the
## item, "Buyer: %s", "Number purchased: %d"; the last entry is the meso icon with "Total Sales / Total Received" and
## both totals ("%s mesos"). The scroll bar sits at (210, 30), 230 long.
class_name PlayerShopSoldWindow
extends Control

signal close_requested

const UI_NAME: String = "PlayerShop"
const ROOT: String = "SoldItems/"
const FONT_SIZE: int = 12
const ENTRY_PITCH: float = 58.0
const ROWS: int = 4
const LINE_WIDTH: float = 160.0
const BUYER: String = "Buyer: %s"
const PURCHASED: String = "Number purchased: %d"
const TOTALS: String = "Total Sales / Total Received"
const MESOS: String = "%s mesos"
const DRAG_HEIGHT: float = 20.0

## {"buyer", "item_id", "quantity", "price"}.
var sold: Array = []
var total_sales: int = 0
var total_received: int = 0
var _layout: UiLayoutData
var _scroll: UiScrollBar
var _layer: Control
var _grab: Variant = null


static func create() -> PlayerShopSoldWindow:
	return PlayerShopSoldWindow.new()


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
	_layer.draw.connect(_draw_entries)
	add_child(_layer)
	_scroll = UiScrollBar.new()
	_scroll.pieces = "VScr4"
	_scroll.position = Vector2(_layout.get_vector(ROOT + "scroll:itemListScroll/lt"))
	_scroll.size = Vector2(15, int(_layout.get_value(ROOT + "scroll:itemListScroll/length", 230)))
	_scroll.scrolled.connect(func(_first: int) -> void: _layer.queue_redraw())
	add_child(_scroll)
	var basic: UiLayoutData = Assets.ui_layout("Basic")
	if basic != null:
		var close: TextureButton = UiSceneBuilder.make_state_button(basic, "BtClose")
		close.position = Vector2(size.x - 19, 7)
		Hud.add_button_sounds(close)
		close.pressed.connect(func() -> void: close_requested.emit())
		add_child(close)
	refresh()


func set_sold(sold_log: Dictionary) -> void:
	sold = sold_log.get("sold", [])
	total_sales = int(sold_log.get("total_sales", 0))
	total_received = int(sold_log.get("total_received", 0))
	if is_inside_tree():
		refresh()


func refresh() -> void:
	_scroll.set_range(sold.size() + 1, ROWS, _scroll.first)
	_layer.queue_redraw()


func _draw_entries() -> void:
	var font: Font = Assets.ui_font(FONT_SIZE)
	if font == null:
		return
	var top_left := Vector2(_layout.get_vector(ROOT + "vector:log_lt"))
	var icon_at := Vector2(_layout.get_vector(ROOT + "entity/icon"))
	var lines: Array[Vector2] = []
	for index: int in 3:
		lines.append(Vector2(_layout.get_vector(ROOT + "entity/line%d" % index)))
	var first: int = _scroll.first
	for row: int in mini(ROWS, sold.size() + 1 - first):
		var index: int = first + row
		var at: Vector2 = top_left + Vector2(0, ENTRY_PITCH * row)
		var texts: Array[String] = []
		var icon: Texture2D = null
		if index < sold.size():
			var sale: Dictionary = sold[index]
			var item: ItemData = Assets.item(int(sale["item_id"]))
			var sprite: SpriteData = ItemSlot.get_icon(int(sale["item_id"]))
			icon = sprite.texture if sprite != null else null
			texts = [item.item_name if item != null else "", BUYER % sale["buyer"], PURCHASED % int(sale["quantity"])]
		else:
			var meso: SpriteData = _layout.get_canvas(ROOT + "canvas:meso")
			icon = meso.texture if meso != null else null
			texts = [TOTALS, MESOS % UiFormat.group_digits(total_sales), MESOS % UiFormat.group_digits(total_received)]
		if icon != null:
			_layer.draw_texture(icon, at + icon_at - Vector2(icon.get_width() / 2.0, icon.get_height()).floor())
		for line: int in 3:
			var shown: String = texts[line]
			while shown.length() > 1 and font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x > LINE_WIDTH:
				shown = shown.left(-1)
			_layer.draw_string(font, at + lines[line] + Vector2(0, font.get_ascent(FONT_SIZE)), shown,
					HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color.BLACK)


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.button_index == MOUSE_BUTTON_LEFT:
		_grab = null
		if click.pressed and click.position.y < DRAG_HEIGHT:
			_grab = click.position
		accept_event()
	var motion := event as InputEventMouseMotion
	if motion != null and _grab != null:
		position = WindowPlacement.drag(self, motion, _grab)
		accept_event()
