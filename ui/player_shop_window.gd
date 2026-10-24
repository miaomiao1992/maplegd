## The player shop window (social.md "Player shops" 6-10; ui-drawing.md "Player shop"; UI/PlayerShop.img/Store,
## 527 × 468): the title at (21, 9); four seats (0 the owner) with "canvas:nameTag%d" or "emptyTag" at nameTagPos0-3,
## the names (Arial 12 white) centered on them 2 px down and the avatars at avatar0-3; your mesos right-aligned to x 221
## at y 136; the fee line (SP 5968 with 3) in (35, 421), 191 wide; the listings from (6, 157), 6 rows 40 apart (the
## selected art, the icon bottom-centered on (19, 34), the count at (1, 24), the name at (42, 3) and "%d for %s
## mesos" at (42, 20), both cut to 150 px, "soldout" over an empty listing) with their scroll bar at (211, 157); the
## chat log (244, 165)-(492, 367) (16 px rows, wrapped 18 px short of the width) with its bar at (503, 158) and the
## edit (240, 387)-(451, 400). The owner gets sold items / open / close and the ban buttons over occupied seats;
## visitors buy / leave. Dragged by its top 20 px (assumed).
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
const FEE_RUNS: Array[Array] = [["Please be aware that a ", false], ["3% fee  will be deducted", true],
	[" from sales.", false]]
const FEE_LINE_PITCH: float = 14.0
const FEE_SPLIT_SLACK: float = 10.0
const CHAT_PITCH: float = 16.0
const CHAT_WRAP_SHORT: float = 18.0
const OWN_COLOR := Color8(0x21, 0x37, 0x54)
const OTHER_COLOR := Color8(0x00, 0x66, 0x99)
const INPUT_LIMIT: int = 70
const DRAG_HEIGHT: float = 20.0
const DOUBLE_CLICK_MS: int = 500

var title: String = ""
## Your seat (0 = the owner) and the shop's state (1 setting up, 2 open).
var own_seat: int = 0
var state: int = ServerPlayerShops.SETUP
var mesos: int = 0
## Per seat: {"name", "look"} or {}.
var users: Array = [{}, {}, {}, {}]
## {"item": [item id, per bundle, stats?], "bundles", "price"}.
var listings: Array = []
var selected: int = -1
var _layout: UiLayoutData
var _avatars: Array[Avatar] = []
var _text_layer: Control
var _list_layer: Control
var _list_scroll: UiScrollBar
var _log: RoomChatLog
var _input: LineEdit
var _fee_rows: Array[Array] = []
var _grab: Variant = null
var _last_click_ms: int = 0
var _last_click_row: int = -1


static func create() -> PlayerShopWindow:
	return PlayerShopWindow.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_layout = Assets.ui_layout(UI_NAME)
	if _layout == null:
		return
	var background: TextureRect = UiSceneBuilder.make_canvas(_layout, ROOT + "backgrnd")
	add_child(background)
	size = background.size
	var textbox: TextureRect = UiSceneBuilder.make_canvas(_layout, ROOT + "canvas:textbox")
	var box: SpriteData = _layout.get_canvas(ROOT + "canvas:textbox")
	if box != null:
		textbox.position = -Vector2(box.origin)
	add_child(textbox)
	_list_layer = Control.new()
	_list_layer.size = size
	_list_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list_layer.draw.connect(_draw_list)
	add_child(_list_layer)
	for seat: int in SEATS:
		var avatar := Avatar.new()
		avatar.position = _vector("vector:avatar%d" % seat)
		avatar.visible = false
		add_child(avatar)
		_avatars.append(avatar)
	_text_layer = Control.new()
	_text_layer.size = size
	_text_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text_layer.draw.connect(_draw_texts)
	add_child(_text_layer)
	_list_scroll = UiScrollBar.new()
	_list_scroll.pieces = "VScr4"
	_list_scroll.position = _vector("scroll:itemListScroll/lt")
	_list_scroll.size = Vector2(15, int(_layout.get_value(ROOT + "scroll:itemListScroll/length", 237)))
	_list_scroll.scrolled.connect(func(_first: int) -> void: _list_layer.queue_redraw())
	add_child(_list_scroll)
	_log = RoomChatLog.new()
	_log.line_pitch = CHAT_PITCH
	_log.wrap_prefix = "  "
	var log_lt: Vector2 = _vector("vector:chatlog_lt")
	_log.position = log_lt
	add_child(_log)
	_log.resize_to(_vector("vector:chatlog_rb") - log_lt - Vector2(CHAT_WRAP_SHORT, 0))
	var chat_scroll := UiScrollBar.new()
	chat_scroll.pieces = "VScr4"
	chat_scroll.position = _vector("vector:chatscroll_lt")
	chat_scroll.size = Vector2(15, _vector("vector:chatscroll_rb").y - _vector("vector:chatscroll_lt").y)
	add_child(chat_scroll)
	_log.attach_scroll(chat_scroll)
	_input = RoomChatLog.make_input(INPUT_LIMIT)
	var edit_lt: Vector2 = _vector("edit:chatinput/lt")
	_input.position = edit_lt
	_input.custom_minimum_size = Vector2.ZERO
	add_child(_input)
	_input.size = _vector("edit:chatinput/rb") - edit_lt
	_input.text_submitted.connect(_on_submitted)
	for button_name: String in ["sellerinfo", "buy", "leave", "sold", "storeclose", "storeopen", "claim", "enter",
			"ban1", "ban2", "ban3"]:
		var button: TextureButton = UiSceneBuilder.make_button(_layout, ROOT + "button:" + button_name)
		button.name = button_name
		Hud.add_button_sounds(button)
		button.pressed.connect(_on_button.bind(button_name))
		add_child(button)
	_lay_out_fee()
	refresh()


func _vector(key: String) -> Vector2:
	return Vector2(_layout.get_vector(ROOT + key))


func set_users(new_users: Array) -> void:
	users = new_users
	for seat: int in SEATS:
		var user: Dictionary = users[seat] if seat < users.size() else {}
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
	(get_node(^"claim") as TextureButton).disabled = true
	(get_node(^"sellerinfo") as TextureButton).disabled = true
	for seat: int in range(1, SEATS):
		var occupied: bool = seat < users.size() and not (users[seat] as Dictionary).is_empty()
		(get_node("ban%d" % seat) as Control).visible = is_owner and occupied
	_list_scroll.set_range(listings.size(), ROWS, _list_scroll.first)
	_list_layer.queue_redraw()
	_text_layer.queue_redraw()


## The fee line wrapped to its box (191 px, less the split slack) by words, each piece in its color.
func _lay_out_fee() -> void:
	var font: Font = Assets.ui_font(FONT_SIZE)
	if font == null:
		return
	# The rich-text layout splits a run that doesn't fit whole 10 px short of the box (as DialogText; live breaks the
	# line after "3% fee").
	var width: float = _vector("vector:feeText_rb").x - _vector("vector:feeText_lt").x - FEE_SPLIT_SLACK
	_fee_rows = [[]]
	var x: float = 0.0
	for run: Array in FEE_RUNS:
		var color: Color = FEE_HIGHLIGHT if bool(run[1]) else FEE_NORMAL
		var words: PackedStringArray = str(run[0]).split(" ")
		for index: int in words.size():
			var word: String = words[index] + (" " if index < words.size() - 1 else "")
			var word_width: float = font.get_string_size(word.strip_edges(false, true), HORIZONTAL_ALIGNMENT_LEFT, -1,
					FONT_SIZE).x
			if x > 0.0 and x + word_width > width:
				_fee_rows.append([])
				x = 0.0
			(_fee_rows[-1] as Array).append([word, color, x])
			x += font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x


func _draw_list() -> void:
	var font: Font = Assets.ui_font(FONT_SIZE)
	if font == null:
		return
	var ascent: float = font.get_ascent(FONT_SIZE)
	var top_left: Vector2 = _vector("vector:entitylist_lt")
	var first: int = _list_scroll.first
	for row: int in mini(ROWS, listings.size() - first):
		var index: int = first + row
		var listing: Dictionary = listings[index]
		var at: Vector2 = top_left + Vector2(0, ROW_PITCH * row)
		if index == selected:
			_draw_canvas(_list_layer, ROOT + "ItemEntry/selected", at)
		var item: Array = listing["item"]
		var icon: SpriteData = ItemSlot.get_icon(int(item[0]))
		if icon != null:
			var icon_at: Vector2 = at + _vector("ItemEntry/posItemIcon")
			_list_layer.draw_texture(icon.texture, icon_at - Vector2(icon.texture.get_width() / 2.0,
					icon.texture.get_height()).floor())
		var count: int = int(listing["bundles"]) * int(item[1])
		if count > 0:
			_draw_count(count, at + Vector2(1, 24))
		var data: ItemData = Assets.item(int(item[0]))
		var item_name: String = _cut(data.item_name if data != null else "", font)
		_list_layer.draw_string(font, at + _vector("ItemEntry/posItemName") + Vector2(0, ascent), item_name,
				HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color.BLACK)
		var price: String = _cut(PRICE_TEXT % [int(item[1]), UiFormat.group_digits(int(listing["price"]))], font)
		_list_layer.draw_string(font, at + _vector("ItemEntry/posPrice") + Vector2(0, ascent), price,
				HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color.BLACK)
		if int(listing["bundles"]) <= 0:
			_draw_canvas(_list_layer, ROOT + "ItemEntry/soldout", at)


func _draw_canvas(canvas: Control, path: String, at: Vector2) -> void:
	var sprite: SpriteData = _layout.get_canvas(path)
	if sprite != null:
		canvas.draw_texture(sprite.texture, at - Vector2(sprite.origin))


func _draw_count(count: int, at: Vector2) -> void:
	var basic: UiLayoutData = Assets.ui_layout(ItemSlot.BASIC_UI)
	if basic == null:
		return
	var x: float = at.x
	for digit: String in str(count):
		var sprite: SpriteData = basic.get_canvas("%s/%s" % [ItemSlot.COUNT_DIGITS, digit])
		if sprite != null:
			_list_layer.draw_texture(sprite.texture, Vector2(x, at.y) - Vector2(sprite.origin))
			x += sprite.texture.get_width()


static func _cut(text: String, font: Font) -> String:
	var shown: String = text
	while shown.length() > 1 and font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x > TEXT_WIDTH:
		shown = shown.left(-1)
	return shown


func _draw_texts() -> void:
	var font: Font = Assets.ui_font(FONT_SIZE)
	if font == null:
		return
	var ascent: float = font.get_ascent(FONT_SIZE)
	_text_layer.draw_string(font, _vector("vector:title") + Vector2(0, ascent), title, HORIZONTAL_ALIGNMENT_LEFT, -1,
			FONT_SIZE, Color.BLACK)
	for seat: int in SEATS:
		var user: Dictionary = users[seat] if seat < users.size() else {}
		var tag_at: Vector2 = _vector("vector:nameTagPos%d" % seat)
		var tag_path: String = ROOT + ("canvas:nameTag%d" % seat if not user.is_empty() else "canvas:emptyTag")
		var tag: SpriteData = _layout.get_canvas(tag_path)
		if tag != null:
			_text_layer.draw_texture(tag.texture, tag_at - Vector2(tag.origin))
		if user.is_empty() or tag == null:
			continue
		var shown: String = str(user.get("name", ""))
		var width: float = font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
		_text_layer.draw_string(font, Vector2(floorf(tag_at.x + (tag.texture.get_width() - width) / 2.0),
				tag_at.y + 2 + ascent), shown, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color.WHITE)
	var meso_text: String = UiFormat.group_digits(mesos)
	var meso_width: float = font.get_string_size(meso_text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	_text_layer.draw_string(font, Vector2(MESO_RIGHT - meso_width, _vector("vector:mesoText").y + ascent), meso_text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color.BLACK)
	var fee_at: Vector2 = _vector("vector:feeText_lt")
	for row: int in _fee_rows.size():
		for piece: Array in _fee_rows[row]:
			_text_layer.draw_string(font, fee_at + Vector2(float(piece[2]), FEE_LINE_PITCH * row + ascent), piece[0],
					HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, piece[1])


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
