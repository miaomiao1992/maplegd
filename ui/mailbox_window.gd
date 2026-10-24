## The Mailbox window ("Maple Home Delivery"; ui-windows.md 77-79, ui-drawing.md "Mailbox"; UI/Mailbox.img, 558 × 357).
## The list: 8 rows 39 px apart ("canvas:list", "canvas:select" for the selected one) with the item's icon at (9, 33),
## or the meso / letter icon, the title at (50, 34) (cut to 150 px) and the time left at (50, 51) ("%dday(s) %dhour(s)
## left" or "Expired"), in #24476B / #4B82BA, white when selected. The detail: the icon drawn 2× in the box at
## (264, 38) with an outlined count (Arial 17 bold) for stacks, the name at (339, 43) (Arial 14 bold white, cut to
## 203 px with an ellipsis; "%s (%d)" for stacks, "%s Meso(s)"), SENDER / RECEIVED (Arial 10 white) centered on
## (367, 66) / (367, 85), the sender and "MM/DD/YYYY hh:mm UTC" at (408, 65) / (408, 84), and the body from (255, 117),
## 280 wide, 7 rows. Claim works on every mail but letters; Delete only on letters (in Refuse's place); Refuse is never
## enabled. Empty: the notice layer covers the list, the detail, their scroll bars and the buttons, with "The mailbox
## is empty." (Arial 12 black) centered on x 279, its top at y 208 (live).
class_name MailboxWindow
extends Control

signal claim_requested(mail: Dictionary)
signal delete_requested(mail: Dictionary)
signal close_requested

const UI_NAME: String = "Mailbox"
const LIST: String = "itemList/"
const DETAIL: String = "detail/"
const ROWS: int = 8
const ROW_PITCH: float = 39.0
const TITLE_WIDTH: float = 150.0
const FONT_SIZE: int = 12
const NAME_SIZE: int = 14
const COUNT_SIZE: int = 17
const LABEL_SIZE: int = 10
const TITLE_COLOR := Color8(0x24, 0x47, 0x6B)
const TIME_COLOR := Color8(0x4B, 0x82, 0xBA)
const COUNT_COLOR := Color8(0xF5, 0xF6, 0xF7)
const ICON_BOX: float = 33.0
const ICON_SCALE: float = 2.0
const MESO_ICON_ITEM: int = 9000001
const EMPTY_TEXT: String = "The mailbox is empty."
const TIME_LEFT: String = "%dday(s) %dhour(s) left"
const EXPIRED: String = "Expired"
const SENDER: String = "SENDER"
const RECEIVED: String = "RECEIVED"
const STACK_NAME: String = "%s (%d)"
const MESO_NAME: String = "%s Meso(s)"
const ELLIPSIS: String = "..."
const DRAG_HEIGHT: float = 20.0

var mails: Array = []
var selected: int = 0
var _layout: UiLayoutData
var _list: Control
var _detail: Control
var _list_scroll: UiScrollBar
var _body_scroll: UiScrollBar
var _body: Array = []
var _body_first: int = 0
var _empty_layer: TextureRect
var _grab: Variant = null


static func create() -> MailboxWindow:
	return MailboxWindow.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_layout = Assets.ui_layout(UI_NAME)
	if _layout == null:
		return
	var background: TextureRect = UiSceneBuilder.make_canvas(_layout, "base/backgrnd")
	add_child(background)
	size = background.size
	_empty_layer = _place_canvas("empty/layer:notice")
	_empty_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	var empty_text := Control.new()
	empty_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	empty_text.position = -_empty_layer.position
	empty_text.size = size
	empty_text.draw.connect(func() -> void: _draw_empty_text(empty_text))
	_empty_layer.add_child(empty_text)
	_list = Control.new()
	_list.size = size
	_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list.draw.connect(_draw_list)
	add_child(_list)
	_detail = Control.new()
	_detail.size = size
	_detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_detail.draw.connect(_draw_detail)
	add_child(_detail)
	_list_scroll = _make_scroll(LIST + "scroll:itemList")
	_list_scroll.scrolled.connect(func(_first: int) -> void: _list.queue_redraw())
	_body_scroll = _make_scroll(DETAIL + "scroll:detailBody")
	_body_scroll.scrolled.connect(func(first: int) -> void:
		_body_first = first
		_detail.queue_redraw())
	for button_name: String in ["exit", "claim", "refuse", "delete"]:
		var button: TextureButton = UiSceneBuilder.make_button(_layout, "base/button:" + button_name)
		button.name = button_name
		Hud.add_button_sounds(button)
		button.pressed.connect(_on_button.bind(button_name))
		add_child(button)
	# The empty notice covers everything below the title bar, the exit button aside.
	add_child(_empty_layer)
	move_child(get_node(^"exit"), -1)
	refresh()


## Shows [param new_mails]; [param keep_selection] keeps the selected row (a new mail appended), else row 0.
func set_mails(new_mails: Array, keep_selection: bool) -> void:
	mails = new_mails
	if not keep_selection:
		selected = 0
	selected = clampi(selected, 0, maxi(mails.size() - 1, 0))
	if is_inside_tree():
		refresh()


func _draw_empty_text(layer: Control) -> void:
	var font: Font = Assets.ui_font(FONT_SIZE)
	if font == null:
		return
	var empty_at: Vector2 = _get_vector("empty/vector:empty")
	var width: float = font.get_string_size(EMPTY_TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	layer.draw_string(font, Vector2(floorf(empty_at.x - width / 2.0 + 0.5), empty_at.y + font.get_ascent(FONT_SIZE)),
			EMPTY_TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color.BLACK)


func get_selected() -> Dictionary:
	return mails[selected] if selected < mails.size() else {}


func refresh() -> void:
	var empty: bool = mails.is_empty()
	_empty_layer.visible = empty
	_list_scroll.set_range(mails.size(), ROWS, _list_scroll.first)
	var mail: Dictionary = get_selected()
	var letter: bool = not mail.is_empty() and int(mail["type"]) == ServerMail.TYPE_LETTER
	(get_node(^"claim") as TextureButton).disabled = empty or letter
	(get_node(^"refuse") as TextureButton).disabled = true
	(get_node(^"refuse") as TextureButton).visible = not letter
	(get_node(^"delete") as TextureButton).visible = letter
	(get_node(^"delete") as TextureButton).disabled = not letter
	_lay_out_body(str(mail.get("body", "")))
	_list.queue_redraw()
	_detail.queue_redraw()


func _make_scroll(path: String) -> UiScrollBar:
	var scroll := UiScrollBar.new()
	scroll.pieces = str(_layout.get_value(path + "/path", "UI/Basic.img/VScr4")).get_file()
	scroll.position = Vector2(_layout.get_vector(path + "/lt"))
	scroll.size = Vector2(15, int(_layout.get_value(path + "/length", 200)))
	add_child(scroll)
	return scroll


## A canvas at −its origin.
func _place_canvas(path: String) -> TextureRect:
	var rect: TextureRect = UiSceneBuilder.make_canvas(_layout, path)
	var canvas: SpriteData = _layout.get_canvas(path)
	if canvas != null:
		rect.position = -Vector2(canvas.origin)
	return rect


func _lay_out_body(body: String) -> void:
	var colors: Array = DialogText.COLORS.duplicate()
	colors[0] = Color.BLACK
	var laid: Dictionary = DialogText.layout(body, int(_layout.get_value(DETAIL + "detailBodyWidth", 280)), 0,
			DialogText.DEFAULT_COLOR, {"colors": colors})
	_body = laid["pieces"]
	var lines: Array[int] = []
	for piece: DialogText.Piece in _body:
		if not piece.rect.position.y in lines:
			lines.append(piece.rect.position.y)
	_body_first = 0
	_body_scroll.set_range(lines.size(), int(_layout.get_value(DETAIL + "row", 7)), 0)


## The time left before [param mail] expires.
static func get_time_left(mail: Dictionary) -> String:
	var left: int = int(mail.get("expires", 0)) - int(Time.get_unix_time_from_system())
	if left <= 0:
		return EXPIRED
	@warning_ignore("integer_division")
	var hours: int = left / 3600
	@warning_ignore("integer_division")
	return TIME_LEFT % [hours / 24, hours % 24]


func _get_vector(path: String) -> Vector2:
	return Vector2(_layout.get_vector(path))


func _draw_list() -> void:
	var font: Font = Assets.ui_font(FONT_SIZE)
	if font == null:
		return
	var ascent: float = font.get_ascent(FONT_SIZE)
	var first: int = _list_scroll.first
	for row: int in mini(ROWS, mails.size() - first):
		var index: int = first + row
		var mail: Dictionary = mails[index]
		var row_y: float = ROW_PITCH * row
		var is_selected: bool = index == selected
		var back: SpriteData = _layout.get_canvas(LIST + ("canvas:select" if is_selected else "canvas:list"))
		if back != null:
			_list.draw_texture(back.texture, Vector2(0, row_y) - Vector2(back.origin))
		_draw_mail_icon(mail, row_y)
		var title: String = _cut(str(mail.get("title", "")), font, FONT_SIZE, TITLE_WIDTH, false)
		_list.draw_string(font, _get_vector(LIST + "pos/vector:mailTitle") + Vector2(0, row_y + ascent), title,
				HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color.WHITE if is_selected else TITLE_COLOR)
		_list.draw_string(font, _get_vector(LIST + "pos/vector:remainTime") + Vector2(0, row_y + ascent),
				get_time_left(mail), HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color.WHITE if is_selected else TIME_COLOR)


## The list's icon for a row [param row_y] down: the item's (with its count) at itemIcon, mesos' at mesoIcon or a
## closed letter's at letterClosedIcon (top-left corners).
func _draw_mail_icon(mail: Dictionary, row_y: float) -> void:
	var down := Vector2(0, row_y)
	match int(mail["type"]):
		ServerMail.TYPE_ITEM:
			var at: Vector2 = _get_vector(LIST + "pos/vector:itemIcon") + down
			var icon: SpriteData = ItemSlot.get_icon(int(mail["item_id"]))
			if icon != null:
				_list.draw_texture(icon.texture, at + ItemSlot.ICON_BASE - Vector2(icon.origin))
			_draw_count(maxi(int(mail.get("count", 1)), 1), at + ItemSlot.COUNT_OFFSET)
		ServerMail.TYPE_MESOS:
			var meso: Texture2D = _get_meso_icon()
			if meso != null:
				_list.draw_texture(meso, _get_vector(LIST + "pos/vector:mesoIcon") + down)
		ServerMail.TYPE_LETTER:
			var letter: SpriteData = _layout.get_canvas("base/letterIcon/canvas:closed")
			if letter != null:
				_list.draw_texture(letter.texture, _get_vector(LIST + "pos/vector:letterClosedIcon") + down)


## The meso icon (item 9000001's first raw icon frame: it has no plain icon).
static func _get_meso_icon() -> Texture2D:
	var item: ItemData = Assets.item(MESO_ICON_ITEM)
	if item == null:
		return null
	var icon: SpriteAnimationData = item.icon if item.icon != null else item.icon_raw
	return icon.frames[0].texture if icon != null and not icon.frames.is_empty() else null


## [param count] in Basic's ItemNo digits from [param at].
func _draw_count(count: int, at: Vector2) -> void:
	var basic: UiLayoutData = Assets.ui_layout(ItemSlot.BASIC_UI)
	if basic == null:
		return
	var x: float = at.x
	for digit: String in str(count):
		var sprite: SpriteData = basic.get_canvas("%s/%s" % [ItemSlot.COUNT_DIGITS, digit])
		if sprite != null:
			_list.draw_texture(sprite.texture, Vector2(x, at.y) - Vector2(sprite.origin))
			x += sprite.texture.get_width()


func _draw_detail() -> void:
	var mail: Dictionary = get_selected()
	var font: Font = Assets.ui_font(FONT_SIZE)
	if font == null:
		return
	if mail.is_empty():
		return
	var mail_type: int = int(mail["type"])
	var icon_at: Vector2 = _get_vector(DETAIL + "pos/vector:detailItemIcon")
	var picture: Texture2D = null
	var item: ItemData = Assets.item(int(mail.get("item_id", 0))) if mail_type == ServerMail.TYPE_ITEM else null
	if item != null:
		var raw: SpriteAnimationData = item.icon_raw if item.icon_raw != null else item.icon
		if raw != null and not raw.frames.is_empty():
			picture = raw.frames[0].texture
	elif mail_type == ServerMail.TYPE_MESOS:
		picture = _get_meso_icon()
	elif mail_type == ServerMail.TYPE_LETTER:
		var letter: SpriteData = _layout.get_canvas("base/letterIcon/canvas:open")
		picture = letter.texture if letter != null else null
	if picture != null:
		var drawn: Vector2 = picture.get_size() * ICON_SCALE
		_detail.draw_texture_rect(picture, Rect2(icon_at + Vector2(ICON_BOX, ICON_BOX) - drawn / 2.0, drawn), false)
	var count: int = maxi(int(mail.get("count", 1)), 1)
	if item != null and ItemData.get_tab(item.id) != ItemData.Tab.EQUIP:
		_draw_outlined(str(count), _get_vector(DETAIL + "pos/vector:detailItemCountNum"))
	var name_font: Font = Assets.ui_font(NAME_SIZE, true)
	var shown_name: String = str(mail.get("title", ""))
	if item != null:
		# Stackable items always show their count ("… (1)" live), equipment its name alone.
		shown_name = item.item_name if ItemData.get_tab(item.id) == ItemData.Tab.EQUIP \
				else STACK_NAME % [item.item_name, count]
	elif mail_type == ServerMail.TYPE_MESOS:
		shown_name = MESO_NAME % UiFormat.group_digits(int(mail.get("mesos", 0)))
	if name_font != null:
		shown_name = _cut(shown_name, name_font, NAME_SIZE, float(_layout.get_value(DETAIL + "detailItemNameWidth", 203)),
				true)
		_detail.draw_string(name_font, _get_vector(DETAIL + "pos/vector:detailItemName")
				+ Vector2(0, name_font.get_ascent(NAME_SIZE)), shown_name, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_SIZE,
				Color.WHITE)
	var label_font: Font = Assets.ui_font(LABEL_SIZE)
	if label_font != null:
		for entry: Array in [[SENDER, "detailSender"], [RECEIVED, "detailReceived"]]:
			var center: Vector2 = _get_vector(DETAIL + "pos/vector:" + str(entry[1]))
			var width: float = label_font.get_string_size(entry[0], HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_SIZE).x
			_detail.draw_string(label_font, Vector2(floorf(center.x - width / 2.0), center.y
					+ label_font.get_ascent(LABEL_SIZE)), entry[0], HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_SIZE, Color.WHITE)
	var ascent: float = font.get_ascent(FONT_SIZE)
	_detail.draw_string(font, _get_vector(DETAIL + "pos/vector:detailSenderName") + Vector2(0, ascent),
			str(mail.get("sender", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, TITLE_COLOR)
	var date: Dictionary = Time.get_datetime_dict_from_unix_time(int(mail.get("received", 0)))
	_detail.draw_string(font, _get_vector(DETAIL + "pos/vector:detailReceivedDate") + Vector2(0, ascent),
			"%02d/%02d/%04d %02d:%02d UTC" % [date["month"], date["day"], date["year"], date["hour"], date["minute"]],
			HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, TITLE_COLOR)
	_draw_body(font)


func _draw_body(font: Font) -> void:
	var body_at: Vector2 = _get_vector(DETAIL + "pos/vector:detailBody")
	var lines: Array[int] = []
	for piece: DialogText.Piece in _body:
		if not piece.rect.position.y in lines:
			lines.append(piece.rect.position.y)
	if lines.is_empty():
		return
	var rows: int = int(_layout.get_value(DETAIL + "row", 7))
	var top: int = lines[mini(_body_first, lines.size() - 1)]
	var last: int = _body_first + rows
	for piece: DialogText.Piece in _body:
		var line: int = lines.find(piece.rect.position.y)
		if line < _body_first or line >= last or piece.kind != DialogText.Kind.TEXT:
			continue
		_detail.draw_string(font, body_at + Vector2(piece.rect.position.x, piece.rect.position.y - top
				+ font.get_ascent(FONT_SIZE)), piece.text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, piece.color)


## [param text] in Arial 17 bold #F5F6F7 with a 1 px black outline.
func _draw_outlined(text: String, at: Vector2) -> void:
	var font: Font = Assets.ui_font(COUNT_SIZE, true)
	if font == null:
		return
	var base: Vector2 = at + Vector2(0, font.get_ascent(COUNT_SIZE))
	for offset: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
		_detail.draw_string(font, base + offset, text, HORIZONTAL_ALIGNMENT_LEFT, -1, COUNT_SIZE, Color.BLACK)
	_detail.draw_string(font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, COUNT_SIZE, COUNT_COLOR)


## [param text] cut to [param width] px (with "..." when [param ellipsis]).
static func _cut(text: String, font: Font, font_size: int, width: float, ellipsis: bool) -> String:
	if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= width:
		return text
	var tail: String = ELLIPSIS if ellipsis else ""
	var shown: String = text
	while shown.length() > 1 \
			and font.get_string_size(shown + tail, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > width:
		shown = shown.left(-1)
	return shown + tail


func _on_button(button_name: String) -> void:
	match button_name:
		"exit":
			close_requested.emit()
		"claim":
			if not get_selected().is_empty():
				claim_requested.emit(get_selected())
		"delete":
			if not get_selected().is_empty():
				delete_requested.emit(get_selected())


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		_grab = null
		var row_origin: Vector2 = _get_vector(LIST + "pos/vector:itemIcon") - Vector2(1, 1)
		var row: int = floori((click.position.y - row_origin.y) / ROW_PITCH)
		var in_list: bool = click.position.x >= row_origin.x and click.position.x < row_origin.x + 210 \
				and row >= 0 and row < ROWS and click.position.y - row_origin.y - row * ROW_PITCH < 35
		if in_list and _list_scroll.first + row < mails.size():
			selected = _list_scroll.first + row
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
