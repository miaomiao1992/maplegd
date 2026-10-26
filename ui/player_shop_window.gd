## The player shop window (social.md "Player shops" 6-10; ui-drawing.md "Player shop"; UI/PlayerShop.img/Store,
## 527 × 468): the title at (21, 9); four seats (0 the owner) with "canvas:nameTag%d" or "emptyTag" at nameTagPos0-3,
## the names (Arial 12 white) centered on them 2 px down and the avatars at avatar0-3; your mesos right-aligned to x 221
## at y 136; the fee line (SP 5968 with 3) in (35, 421), 191 wide; the listings from (6, 157), 6 rows 40 apart (the
## selected art, the icon bottom-centered on (19, 34), the count at (1, 24), the name at (42, 3) and "%d for %s
## mesos" at (42, 20), both cut to 150 px, "soldout" over an empty listing) with their scroll bar at (211, 157); the
## chat log (244, 165)-(492, 367) (16 px rows, wrapped 18 px short of the width) with its bar at (503, 158) and the
## edit (240, 387)-(451, 400). The owner gets sold items / open / close and the ban buttons over occupied seats;
## visitors buy / leave. Dragged by its top 20 px (assumed). Its scene (res://ui/<client>/PlayerShopWindow.tscn,
## made by [method build_extras]) holds the art, the 6 listing rows (selected art, icon, count digits holder, name,
## price, sold-out art), the avatars, tags, names, title, mesos and fee texts, the scroll bars, the chat log, the edit
## and the buttons.
class_name PlayerShopWindow
extends Control

signal button_pressed(button_name: String)
signal chat_requested(text: String)
## A listing was double-clicked.
signal listing_activated(index: int)

const UI_NAME: String = "PlayerShop"
const ROOT: String = "Store/"
const FONT_SIZE: int = 12
const SEATS: int = 4
const ROWS: int = 6
const ROW_PITCH: float = 40.0
const TEXT_WIDTH: float = 150.0
const MESO_RIGHT: float = 221.0
const PRICE_TEXT: String = "%d for %s mesos"
const FEE_NORMAL := Color8(0x2D, 0x3D, 0x4F)
const FEE_HIGHLIGHT := Color8(0xAA, 0x11, 0x00)
## The fee line's runs (SP 5968 with 3 %): [text, highlighted].
const FEE_RUNS: Array[Array] = [
	["Please be aware that a ", false],
	["3% fee  will be deducted", true],
	[" from sales.", false],
]
const FEE_LINE_PITCH: float = 14.0
const FEE_SPLIT_SLACK: float = 10.0
const CHAT_PITCH: float = 16.0
const CHAT_WRAP_SHORT: float = 18.0
const OWN_COLOR := Color8(0x21, 0x37, 0x54)
const OTHER_COLOR := Color8(0x00, 0x66, 0x99)
const INPUT_LIMIT: int = 70
const DRAG_HEIGHT: float = 20.0
const DOUBLE_CLICK_MS: int = 500
const SCENE_NAME: String = "PlayerShopWindow"
const BUTTONS: Array[String] = [
	"sellerinfo",
	"buy",
	"leave",
	"sold",
	"storeclose",
	"storeopen",
	"claim",
	"enter",
	"ban1",
	"ban2",
	"ban3",
]
const LIST: NodePath = ^"List"
const LOG: NodePath = ^"Log"
const INPUT: NodePath = ^"Input"

var title: String = ""
## Your seat (0 = the owner) and the shop's state (1 setting up, 2 open).
var own_seat: int = 0
var state: int = ServerPlayerShops.SETUP
var mesos: int = 0
## Per seat: {"name", "look"} or {}.
var users: Array = [{ }, { }, { }, { }]
## {"item": [item id, per bundle, stats?], "bundles", "price"}.
var listings: Array = []
var selected: int = -1
var _layout: UiLayoutData
var _avatars: Array[Avatar] = []
var _list_scroll: UiScrollBar
var _log: RoomChatLog
var _input: LineEdit
var _grab: Variant = null
var _last_click_ms: int = 0
var _last_click_row: int = -1


static func create() -> PlayerShopWindow:
	var path: String = UiSceneBuilder.get_scene_path(Assets.root, SCENE_NAME)
	if ResourceLoader.exists(path):
		return load(path).instantiate() as PlayerShopWindow
	var window := PlayerShopWindow.new()
	window.build_extras()
	return window


## Adds the window's nodes (saved with its scene), in drawing order.
func build_extras() -> void:
	_layout = Assets.ui_layout(UI_NAME)
	if _layout == null:
		return
	var background: TextureRect = UiSceneBuilder.make_canvas(_layout, ROOT + "backgrnd")
	background.name = "Background"
	add_child(background)
	size = background.size
	add_child(_place_canvas("Textbox", ROOT + "canvas:textbox", Vector2.ZERO))
	var list := Control.new()
	list.name = String(LIST)
	list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	list.position = _vector("vector:entitylist_lt")
	add_child(list)
	for row: int in ROWS:
		list.add_child(_build_row(row))
	for seat: int in SEATS:
		var avatar := Avatar.new()
		avatar.name = "Avatar%d" % seat
		avatar.position = _vector("vector:avatar%d" % seat)
		avatar.visible = false
		add_child(avatar)
	add_child(_make_text("Title", Color.BLACK, _vector("vector:title")))
	for seat: int in SEATS:
		var tag_at: Vector2 = _vector("vector:nameTagPos%d" % seat)
		add_child(_place_canvas("Tag%d" % seat, ROOT + "canvas:nameTag%d" % seat, tag_at))
		add_child(_place_canvas("EmptyTag%d" % seat, ROOT + "canvas:emptyTag", tag_at))
		add_child(_make_text("Name%d" % seat, Color.WHITE, tag_at + Vector2(0, 2)))
	add_child(_make_text("Meso", Color.BLACK, Vector2(MESO_RIGHT, _vector("vector:mesoText").y)))
	_add_fee()
	var list_scroll := UiScrollBar.new()
	list_scroll.name = "ListScroll"
	list_scroll.pieces = "VScr4"
	list_scroll.position = _vector("scroll:itemListScroll/lt")
	list_scroll.size = Vector2(15, int(_layout.get_value(ROOT + "scroll:itemListScroll/length", 237)))
	add_child(list_scroll)
	var chat_log := RoomChatLog.new()
	chat_log.name = String(LOG)
	var log_lt: Vector2 = _vector("vector:chatlog_lt")
	chat_log.position = log_lt
	chat_log.size = _vector("vector:chatlog_rb") - log_lt - Vector2(CHAT_WRAP_SHORT, 0)
	add_child(chat_log)
	var chat_scroll := UiScrollBar.new()
	chat_scroll.name = "ChatScroll"
	chat_scroll.pieces = "VScr4"
	chat_scroll.position = _vector("vector:chatscroll_lt")
	chat_scroll.size = Vector2(15, _vector("vector:chatscroll_rb").y - _vector("vector:chatscroll_lt").y)
	add_child(chat_scroll)
	var input: LineEdit = RoomChatLog.make_plain_input(INPUT_LIMIT)
	input.name = String(INPUT)
	var edit_lt: Vector2 = _vector("edit:chatinput/lt")
	input.position = edit_lt
	input.custom_minimum_size = Vector2.ZERO
	input.size = _vector("edit:chatinput/rb") - edit_lt
	add_child(input)
	for button_name: String in BUTTONS:
		var button: TextureButton = UiSceneBuilder.make_button(_layout, ROOT + "button:" + button_name)
		button.name = button_name
		add_child(button)


## Listing row [param row]: the selected art, the icon, the count's digits holder, the name, the price and the
## sold-out art.
func _build_row(row: int) -> Control:
	var holder := Control.new()
	holder.name = "Row%d" % row
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.position.y = ROW_PITCH * row
	holder.add_child(_place_canvas("Selected", ROOT + "ItemEntry/selected", Vector2.ZERO))
	var icon := TextureRect.new()
	icon.name = "Icon"
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(icon)
	var count := Control.new()
	count.name = "Count"
	count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	count.position = Vector2(1, 24)
	holder.add_child(count)
	holder.add_child(_make_text("Name", Color.BLACK, _vector("ItemEntry/posItemName")))
	holder.add_child(_make_text("Price", Color.BLACK, _vector("ItemEntry/posPrice")))
	holder.add_child(_place_canvas("Soldout", ROOT + "ItemEntry/soldout", Vector2.ZERO))
	return holder


## Canvas [param path] at [param at] − its origin.
func _place_canvas(piece_name: String, path: String, at: Vector2) -> TextureRect:
	var rect: TextureRect = UiSceneBuilder.make_canvas(_layout, path)
	rect.name = piece_name
	var sprite: SpriteData = _layout.get_canvas(path)
	if sprite != null:
		rect.position = at - Vector2(sprite.origin)
	return rect


static func _make_text(text_name: String, color: Color, at: Vector2) -> UiText:
	var text := UiText.new()
	text.name = text_name
	text.font = Assets.ui_font(FONT_SIZE)
	text.font_size = FONT_SIZE
	text.color = color
	text.position = at
	return text


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_layout = Assets.ui_layout(UI_NAME)
	if _layout == null or not has_node(LOG):
		return
	_avatars.clear()
	for seat: int in SEATS:
		_avatars.append(get_node("Avatar%d" % seat))
	_list_scroll = get_node(^"ListScroll")
	_list_scroll.scrolled.connect(
		func(_first: int) -> void:
			_show_list(),
	)
	_log = get_node(LOG)
	# Not saved with the scene: the log's pitch and wrap indent.
	_log.line_pitch = CHAT_PITCH
	_log.wrap_prefix = "  "
	_log.resize_to(_log.size)
	_log.attach_scroll(get_node(^"ChatScroll"))
	_input = get_node(INPUT)
	LoginArt.ascii_only(_input)
	_input.text_submitted.connect(_on_submitted)
	for button_name: String in BUTTONS:
		var button: TextureButton = get_node(button_name)
		Hud.add_button_sounds(button)
		button.pressed.connect(_on_button.bind(button_name))
	refresh()


func _vector(key: String) -> Vector2:
	return Vector2(_layout.get_vector(ROOT + key))


func set_users(new_users: Array) -> void:
	users = new_users
	for seat: int in SEATS:
		var user: Dictionary = users[seat] if seat < users.size() else { }
		_avatars[seat].visible = not user.is_empty()
		if not user.is_empty():
			_avatars[seat].wear(user.get("look", []))
			_avatars[seat].show_action(_avatars[seat].stand_action, false)
	refresh()


func set_listings(new_listings: Array) -> void:
	listings = new_listings
	selected = clampi(selected, -1, listings.size() - 1)
	refresh()


func add_chat_line(seat: int, sender: String, text: String) -> void:
	_log.add_line("%s : %s" % [sender, text], OWN_COLOR if seat == own_seat else OTHER_COLOR)


func add_system_line(text: String) -> void:
	_log.add_line(text, Color.BLACK)


func refresh() -> void:
	if _layout == null:
		return
	var is_owner: bool = own_seat == 0
	for button_name: String in ["sold", "storeclose", "storeopen"]:
		(get_node(button_name) as Control).visible = is_owner
	for button_name: String in ["sellerinfo", "buy", "leave"]:
		(get_node(button_name) as Control).visible = not is_owner
	(get_node(^"storeopen") as TextureButton).disabled = state != ServerPlayerShops.SETUP or listings.is_empty()
	(get_node(^"buy") as TextureButton).disabled = state != ServerPlayerShops.OPEN or selected < 0
	(get_node(^"sellerinfo") as TextureButton).disabled = true
	for seat: int in range(1, SEATS):
		var occupied: bool = seat < users.size() and not (users[seat] as Dictionary).is_empty()
		(get_node("ban%d" % seat) as Control).visible = is_owner and occupied
	_list_scroll.set_range(listings.size(), ROWS, _list_scroll.first)
	_show_list()
	_show_texts()


## The fee line wrapped to its box (191 px, less the split slack) by words, each piece a text node in its color.
func _add_fee() -> void:
	var font: Font = Assets.ui_font(FONT_SIZE)
	if font == null:
		return
	# The rich-text layout splits a run that doesn't fit whole 10 px short of the box (as DialogText; live breaks the
	# line after "3% fee").
	var width: float = _vector("vector:feeText_rb").x - _vector("vector:feeText_lt").x - FEE_SPLIT_SLACK
	var holder := Control.new()
	holder.name = "Fee"
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.position = _vector("vector:feeText_lt")
	add_child(holder)
	var row: int = 0
	var x: float = 0.0
	for run: Array in FEE_RUNS:
		var color: Color = FEE_HIGHLIGHT if bool(run[1]) else FEE_NORMAL
		var words: PackedStringArray = str(run[0]).split(" ")
		for index: int in words.size():
			var word: String = words[index] + (" " if index < words.size() - 1 else "")
			var word_width: float = font.get_string_size(word.strip_edges(false, true), HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
			if x > 0.0 and x + word_width > width:
				row += 1
				x = 0.0
			var piece: UiText = _make_text(
				"Piece%d" % holder.get_child_count(),
				color,
				Vector2(x, FEE_LINE_PITCH * row),
			)
			piece.text = word
			holder.add_child(piece)
			x += font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x


## Fills the listing rows from the list scroll's first.
func _show_list() -> void:
	var font: Font = Assets.ui_font(FONT_SIZE)
	if font == null:
		return
	var first: int = _list_scroll.first
	var list: Control = get_node(LIST)
	for row: int in ROWS:
		var holder: Control = list.get_child(row)
		var index: int = first + row
		holder.visible = index < listings.size()
		if not holder.visible:
			continue
		var listing: Dictionary = listings[index]
		(holder.get_node(^"Selected") as CanvasItem).visible = index == selected
		var item: Array = listing["item"]
		var icon_art: SpriteData = ItemSlot.get_icon(int(item[0]))
		var icon: TextureRect = holder.get_node(^"Icon")
		icon.texture = icon_art.texture if icon_art != null else null
		if icon_art != null:
			icon.size = icon_art.texture.get_size()
			icon.position = _vector("ItemEntry/posItemIcon") - Vector2(
				icon_art.texture.get_width() / 2.0,
				icon_art.texture.get_height(),
			).floor()
		var count: int = int(listing["bundles"]) * int(item[1])
		_show_count(holder.get_node(^"Count"), count)
		var data: ItemData = Assets.item(int(item[0]))
		(holder.get_node(^"Name") as UiText).text = _cut(data.item_name if data != null else "", font)
		(holder.get_node(^"Price") as UiText).text = _cut(
			PRICE_TEXT % [int(item[1]), UiFormat.group_digits(int(listing["price"]))],
			font,
		)
		(holder.get_node(^"Soldout") as CanvasItem).visible = int(listing["bundles"]) <= 0


## [param count] in Basic's ItemNo digits (none for 0), one TextureRect a digit.
static func _show_count(holder: Control, count: int) -> void:
	for child: Node in holder.get_children():
		holder.remove_child(child)
		child.queue_free()
	var basic: UiLayoutData = Assets.ui_layout(ItemSlot.BASIC_UI)
	if basic == null or count <= 0:
		return
	var x: float = 0.0
	for digit: String in str(count):
		var sprite: SpriteData = basic.get_canvas("%s/%s" % [ItemSlot.COUNT_DIGITS, digit])
		if sprite != null:
			var rect := TextureRect.new()
			rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rect.texture = sprite.texture
			rect.size = sprite.texture.get_size()
			rect.position = Vector2(x, 0) - Vector2(sprite.origin)
			holder.add_child(rect)
			x += sprite.texture.get_width()


static func _cut(text: String, font: Font) -> String:
	var shown: String = text
	while shown.length() > 1 and font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x > TEXT_WIDTH:
		shown = shown.left(-1)
	return shown


## The title, the seats' tags and names (centered on their tag, 2 px down) and your mesos (right-aligned).
func _show_texts() -> void:
	var font: Font = Assets.ui_font(FONT_SIZE)
	if font == null:
		return
	(get_node(^"Title") as UiText).text = title
	for seat: int in SEATS:
		var user: Dictionary = users[seat] if seat < users.size() else { }
		var tag: TextureRect = get_node("Tag%d" % seat)
		tag.visible = not user.is_empty()
		(get_node("EmptyTag%d" % seat) as CanvasItem).visible = user.is_empty()
		var name_text: UiText = get_node("Name%d" % seat)
		name_text.visible = not user.is_empty() and tag.texture != null
		if not name_text.visible:
			continue
		var shown: String = str(user.get("name", ""))
		name_text.text = shown
		var tag_at: Vector2 = _vector("vector:nameTagPos%d" % seat)
		name_text.position.x = floorf(
			tag_at.x
			+ (tag.texture.get_width() - font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x) / 2.0
		)
	var meso: UiText = get_node(^"Meso")
	meso.text = UiFormat.group_digits(mesos)
	meso.position.x = MESO_RIGHT - font.get_string_size(meso.text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x


func _on_button(button_name: String) -> void:
	if button_name == "enter":
		_on_submitted(_input.text)
	else:
		button_pressed.emit(button_name)


func _on_submitted(text: String) -> void:
	if text.strip_edges().is_empty():
		_input.release_focus()
		return
	chat_requested.emit(text)
	_input.clear()


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		_grab = null
		var top_left: Vector2 = _vector("vector:entitylist_lt")
		var bottom_right: Vector2 = _vector("vector:entitylist_rb")
		if Rect2(top_left, bottom_right - top_left).has_point(click.position):
			var row: int = floori((click.position.y - top_left.y) / ROW_PITCH)
			var index: int = _list_scroll.first + row
			if index < listings.size():
				var now: int = Time.get_ticks_msec()
				if index == _last_click_row and now - _last_click_ms < DOUBLE_CLICK_MS:
					listing_activated.emit(index)
				_last_click_row = index
				_last_click_ms = now
				selected = index
				refresh()
		elif click.position.y < DRAG_HEIGHT:
			_grab = click.position
	elif click != null and click.button_index == MOUSE_BUTTON_LEFT:
		_grab = null
	if click != null:
		accept_event()
	var motion := event as InputEventMouseMotion
	if motion != null and _grab != null:
		position = WindowPlacement.drag(self, motion, _grab)
		accept_event()
