## The player shop's sold-items window (social.md "Player shops" 10; UI/PlayerShop.img/SoldItems, 235 × 278), opened
## beside the store by "sold items": one entry per sale in (5, 31)-(207, 264), 58 px apart (4 at once), the item's icon
## bottom-centered on (20, 49) and three lines at (44, 4) / (44, 21) / (44, 39) (Arial 12 black, cut to 160 px): the
## item, "Buyer: %s", "Number purchased: %d"; the last entry is the meso icon with "Total Sales / Total Received" and
## both totals ("%s mesos"). The scroll bar sits at (210, 30), 230 long. Its scene
## (res://ui/<client>/PlayerShopSoldWindow.tscn, made by [method build_extras]) holds the art, the 4 entry rows (icon
## and three lines), the scroll bar and the close button.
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
const SCENE_NAME: String = "PlayerShopSoldWindow"
const ENTRIES: NodePath = ^"Entries"

## {"buyer", "item_id", "quantity", "price"}.
var sold: Array = []
var total_sales: int = 0
var total_received: int = 0
var _layout: UiLayoutData
var _scroll: UiScrollBar
var _grab: Variant = null


static func create() -> PlayerShopSoldWindow:
	var path: String = UiSceneBuilder.get_scene_path(Assets.root, SCENE_NAME)
	if ResourceLoader.exists(path):
		return load(path).instantiate() as PlayerShopSoldWindow
	var window := PlayerShopSoldWindow.new()
	window.build_extras()
	return window


## Adds the window's nodes (saved with its scene): the art, the entry rows, the scroll bar and the close button.
func build_extras() -> void:
	_layout = Assets.ui_layout(UI_NAME)
	if _layout == null:
		return
	var background: TextureRect = UiSceneBuilder.make_canvas(_layout, ROOT + "backgrnd")
	background.name = "Background"
	add_child(background)
	size = background.size
	var entries := Control.new()
	entries.name = String(ENTRIES)
	entries.mouse_filter = Control.MOUSE_FILTER_IGNORE
	entries.position = Vector2(_layout.get_vector(ROOT + "vector:log_lt"))
	add_child(entries)
	for row: int in ROWS:
		var holder := Control.new()
		holder.name = "Row%d" % row
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.position.y = ENTRY_PITCH * row
		entries.add_child(holder)
		var icon := TextureRect.new()
		icon.name = "Icon"
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(icon)
		for line: int in 3:
			var text := UiText.new()
			text.name = "Line%d" % line
			text.font = Assets.ui_font(FONT_SIZE)
			text.font_size = FONT_SIZE
			text.color = Color.BLACK
			text.position = Vector2(_layout.get_vector(ROOT + "entity/line%d" % line))
			holder.add_child(text)
	var scroll := UiScrollBar.new()
	scroll.name = "Scroll"
	scroll.pieces = "VScr4"
	scroll.position = Vector2(_layout.get_vector(ROOT + "scroll:itemListScroll/lt"))
	scroll.size = Vector2(15, int(_layout.get_value(ROOT + "scroll:itemListScroll/length", 230)))
	add_child(scroll)
	var basic: UiLayoutData = Assets.ui_layout("Basic")
	if basic != null:
		var close: TextureButton = UiSceneBuilder.make_state_button(basic, "BtClose")
		close.name = "BtClose"
		close.position = Vector2(size.x - 19, 7)
		add_child(close)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_layout = Assets.ui_layout(UI_NAME)
	if _layout == null or not has_node(ENTRIES):
		return
	_scroll = get_node(^"Scroll")
	_scroll.scrolled.connect(
		func(_first: int) -> void:
			_show_entries(),
	)
	var close: TextureButton = get_node_or_null(^"BtClose")
	if close != null:
		Hud.add_button_sounds(close)
		close.pressed.connect(
			func() -> void:
				close_requested.emit(),
		)
	refresh()


func set_sold(sold_log: Dictionary) -> void:
	sold = sold_log.get("sold", [])
	total_sales = int(sold_log.get("total_sales", 0))
	total_received = int(sold_log.get("total_received", 0))
	if is_inside_tree():
		refresh()


func refresh() -> void:
	_scroll.set_range(sold.size() + 1, ROWS, _scroll.first)
	_show_entries()


## Fills the rows from the scroll's first: a sale's icon, item, buyer and count, or the meso icon and the totals.
func _show_entries() -> void:
	var font: Font = Assets.ui_font(FONT_SIZE)
	if font == null:
		return
	var icon_at := Vector2(_layout.get_vector(ROOT + "entity/icon"))
	var first: int = _scroll.first
	var entries: Control = get_node(ENTRIES)
	for row: int in ROWS:
		var holder: Control = entries.get_child(row)
		var index: int = first + row
		holder.visible = index < sold.size() + 1
		if not holder.visible:
			continue
		var texts: Array[String] = []
		var picture: Texture2D = null
		if index < sold.size():
			var sale: Dictionary = sold[index]
			var item: ItemData = Assets.item(int(sale["item_id"]))
			var sprite: SpriteData = ItemSlot.get_icon(int(sale["item_id"]))
			picture = sprite.texture if sprite != null else null
			texts = [item.item_name if item != null else "", BUYER % sale["buyer"], PURCHASED % int(sale["quantity"])]
		else:
			var meso: SpriteData = _layout.get_canvas(ROOT + "canvas:meso")
			picture = meso.texture if meso != null else null
			texts = [TOTALS, MESOS % UiFormat.group_digits(total_sales), MESOS % UiFormat.group_digits(total_received)]
		var icon: TextureRect = holder.get_node(^"Icon")
		icon.texture = picture
		if picture != null:
			icon.size = picture.get_size()
			icon.position = icon_at - Vector2(picture.get_width() / 2.0, picture.get_height()).floor()
		for line: int in 3:
			var shown: String = texts[line]
			while (
				shown.length() > 1
				and font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x > LINE_WIDTH
			):
				shown = shown.left(-1)
			(holder.get_node("Line%d" % line) as UiText).text = shown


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
