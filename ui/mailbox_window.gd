## The Mailbox window ("Maple Home Delivery"; ui-windows.md 77-79, ui-drawing.md "Mailbox"; UI/Mailbox.img, 558 × 357).
## The list: 8 rows 39 px apart ("canvas:list", "canvas:select" for the selected one) with the item's icon at (9, 33),
## or the meso / letter icon, the title at (50, 34) (cut to 150 px) and the time left at (50, 51) ("%dday(s) %dhour(s)
## left" or "Expired"), in #24476B / #4B82BA, white when selected. The detail: the icon drawn 2× in the box at
## (264, 38) with an outlined count (Arial 17 bold) for stacks, the name at (339, 43) (Arial 14 bold white, cut to
## 203 px with an ellipsis; "%s (%d)" for stacks, "%s Meso(s)"), SENDER / RECEIVED (Arial 10 white) centered on
## (367, 66) / (367, 85), the sender and "MM/DD/YYYY hh:mm UTC" at (408, 65) / (408, 84), and the body from (255, 117),
## 280 wide, 7 rows. Claim works on every mail but letters; Delete only on letters (in Refuse's place); Refuse is never
## enabled. Empty: the notice layer covers the list, the detail, their scroll bars and the buttons, with "The mailbox
## is empty." (Arial 12 black) centered on x 279, its top at y 208 (live). Its scene
## (res://ui/<client>/MailboxWindow.tscn, made by [method build_extras]) holds the art, the 8 rows (back, item slot,
## meso and letter icons, title, time), the detail's icon, texts and body holder, the scroll bars, the buttons and
## the empty notice; the body's text pieces are made per mail.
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
const SCENE_NAME: String = "MailboxWindow"
const BUTTONS: Array[String] = ["exit", "claim", "refuse", "delete"]
const LIST_NODE: NodePath = ^"List"
const DETAIL_NODE: NodePath = ^"Detail"
const BODY: NodePath = ^"Detail/Body"
const EMPTY: NodePath = ^"Empty"

var mails: Array = []
var selected: int = 0
var _layout: UiLayoutData
var _list_scroll: UiScrollBar
var _body_scroll: UiScrollBar
var _body: Array = []
var _body_first: int = 0
var _empty_layer: TextureRect
var _grab: Variant = null


static func create() -> MailboxWindow:
	var path: String = UiSceneBuilder.get_scene_path(Assets.root, SCENE_NAME)
	if ResourceLoader.exists(path):
		return load(path).instantiate() as MailboxWindow
	var window := MailboxWindow.new()
	window.build_extras()
	return window


## Adds the window's nodes (saved with its scene).
func build_extras() -> void:
	_layout = Assets.ui_layout(UI_NAME)
	if _layout == null:
		return
	var background: TextureRect = UiSceneBuilder.make_canvas(_layout, "base/backgrnd")
	background.name = "Background"
	add_child(background)
	size = background.size
	var list := Control.new()
	list.name = String(LIST_NODE)
	list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(list)
	for row: int in ROWS:
		list.add_child(_build_row(row))
	add_child(_build_detail())
	_make_scroll("ListScroll", LIST + "scroll:itemList")
	_make_scroll("BodyScroll", DETAIL + "scroll:detailBody")
	for button_name: String in BUTTONS:
		var button: TextureButton = UiSceneBuilder.make_button(_layout, "base/button:" + button_name)
		button.name = button_name
		add_child(button)
	# The empty notice covers everything below the title bar, the exit button aside.
	var empty_layer: TextureRect = _place_canvas("empty/layer:notice")
	empty_layer.name = String(EMPTY)
	empty_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	var font: Font = Assets.ui_font(FONT_SIZE)
	var empty_text: UiText = _make_text("Text", FONT_SIZE, Color.BLACK, Vector2.ZERO)
	empty_text.text = EMPTY_TEXT
	if font != null:
		var empty_at: Vector2 = _get_vector("empty/vector:empty")
		var width: float = font.get_string_size(EMPTY_TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
		empty_text.position = Vector2(floorf(empty_at.x - width / 2.0 + 0.5), empty_at.y) - empty_layer.position
	empty_layer.add_child(empty_text)
	add_child(empty_layer)
	move_child(get_node(^"exit"), -1)


## List row [param row]: both backs, the item slot (count always drawn), the meso and letter icons, title and time.
func _build_row(row: int) -> Control:
	var holder := Control.new()
	holder.name = "Row%d" % row
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.position.y = ROW_PITCH * row
	for back_name: String in ["canvas:list", "canvas:select"]:
		var back: TextureRect = _place_canvas(LIST + back_name)
		back.name = back_name.trim_prefix("canvas:").capitalize()
		holder.add_child(back)
	var slot := ItemSlot.new()
	slot.name = "Slot"
	slot.always_count = true
	slot.show_cash_badge = false
	slot.position = _get_vector(LIST + "pos/vector:itemIcon")
	holder.add_child(slot)
	var meso := TextureRect.new()
	meso.name = "Meso"
	meso.mouse_filter = Control.MOUSE_FILTER_IGNORE
	meso.texture = _get_meso_icon()
	meso.position = _get_vector(LIST + "pos/vector:mesoIcon")
	holder.add_child(meso)
	var letter: TextureRect = UiSceneBuilder.make_canvas(_layout, "base/letterIcon/canvas:closed")
	letter.name = "Letter"
	letter.position = _get_vector(LIST + "pos/vector:letterClosedIcon")
	holder.add_child(letter)
	holder.add_child(_make_text("Title", FONT_SIZE, TITLE_COLOR, _get_vector(LIST + "pos/vector:mailTitle")))
	holder.add_child(_make_text("Time", FONT_SIZE, TIME_COLOR, _get_vector(LIST + "pos/vector:remainTime")))
	return holder


## The detail: the 2× icon, the outlined count, the name, the SENDER / RECEIVED labels, the sender and date, and
## the body's holder.
func _build_detail() -> Control:
	var detail := Control.new()
	detail.name = String(DETAIL_NODE).get_file()
	detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon := TextureRect.new()
	icon.name = "Icon"
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_SCALE
	detail.add_child(icon)
	var count: UiText = _make_text(
		"Count",
		COUNT_SIZE,
		COUNT_COLOR,
		_get_vector(DETAIL + "pos/vector:detailItemCountNum"),
	)
	count.font = Assets.ui_font(COUNT_SIZE, true)
	count.outline_color = Color.BLACK
	detail.add_child(count)
	var item_name: UiText = _make_text(
		"Name",
		NAME_SIZE,
		Color.WHITE,
		_get_vector(DETAIL + "pos/vector:detailItemName"),
	)
	item_name.font = Assets.ui_font(NAME_SIZE, true)
	detail.add_child(item_name)
	var label_font: Font = Assets.ui_font(LABEL_SIZE)
	for entry: Array in [[SENDER, "detailSender"], [RECEIVED, "detailReceived"]]:
		var center: Vector2 = _get_vector(DETAIL + "pos/vector:" + str(entry[1]))
		var label: UiText = _make_text(str(entry[1]).trim_prefix("detail") + "Label", LABEL_SIZE, Color.WHITE, center)
		label.text = entry[0]
		if label_font != null:
			label.position.x = floorf(
				center.x - label_font.get_string_size(entry[0], HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_SIZE).x / 2.0
			)
		detail.add_child(label)
	detail.add_child(_make_text("Sender", FONT_SIZE, TITLE_COLOR, _get_vector(DETAIL + "pos/vector:detailSenderName")))
	detail.add_child(_make_text("Date", FONT_SIZE, TITLE_COLOR, _get_vector(DETAIL + "pos/vector:detailReceivedDate")))
	var body := Control.new()
	body.name = "Body"
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.position = _get_vector(DETAIL + "pos/vector:detailBody")
	detail.add_child(body)
	return detail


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
	if _layout == null or not has_node(EMPTY):
		return
	_empty_layer = get_node(EMPTY)
	_list_scroll = get_node(^"ListScroll")
	_list_scroll.scrolled.connect(
		func(_first: int) -> void:
			_show_list(),
	)
	_body_scroll = get_node(^"BodyScroll")
	_body_scroll.scrolled.connect(
		func(first: int) -> void:
			_body_first = first
			_show_body(),
	)
	for button_name: String in BUTTONS:
		var button: TextureButton = get_node(button_name)
		Hud.add_button_sounds(button)
		button.pressed.connect(_on_button.bind(button_name))
	refresh()


## Shows [param new_mails]; [param keep_selection] keeps the selected row (a new mail appended), else row 0.
func set_mails(new_mails: Array, keep_selection: bool) -> void:
	mails = new_mails
	if not keep_selection:
		selected = 0
	selected = clampi(selected, 0, maxi(mails.size() - 1, 0))
	if is_inside_tree():
		refresh()


func get_selected() -> Dictionary:
	return mails[selected] if selected < mails.size() else { }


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
	_show_list()
	_show_detail()


func _make_scroll(scroll_name: String, path: String) -> UiScrollBar:
	var scroll := UiScrollBar.new()
	scroll.name = scroll_name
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
	var laid: Dictionary = DialogText.layout(
		body,
		int(_layout.get_value(DETAIL + "detailBodyWidth", 280)),
		0,
		DialogText.DEFAULT_COLOR,
		{ "colors": colors },
	)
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


## Fills the rows from the list scroll's first: the back (select for the selected mail), the icon, title and time.
func _show_list() -> void:
	var font: Font = Assets.ui_font(FONT_SIZE)
	if font == null:
		return
	var first: int = _list_scroll.first
	var list: Control = get_node(LIST_NODE)
	for row: int in ROWS:
		var holder: Control = list.get_child(row)
		var index: int = first + row
		holder.visible = index < mails.size()
		if not holder.visible:
			continue
		var mail: Dictionary = mails[index]
		var is_selected: bool = index == selected
		(holder.get_node(^"List") as CanvasItem).visible = not is_selected
		(holder.get_node(^"Select") as CanvasItem).visible = is_selected
		var mail_type: int = int(mail["type"])
		var slot: ItemSlot = holder.get_node(^"Slot")
		slot.item_id = int(mail["item_id"]) if mail_type == ServerMail.TYPE_ITEM else 0
		slot.count = maxi(int(mail.get("count", 1)), 1)
		(holder.get_node(^"Meso") as CanvasItem).visible = mail_type == ServerMail.TYPE_MESOS
		(holder.get_node(^"Letter") as CanvasItem).visible = mail_type == ServerMail.TYPE_LETTER
		var title: UiText = holder.get_node(^"Title")
		title.text = _cut(str(mail.get("title", "")), font, FONT_SIZE, TITLE_WIDTH, false)
		title.color = Color.WHITE if is_selected else TITLE_COLOR
		var time: UiText = holder.get_node(^"Time")
		time.text = get_time_left(mail)
		time.color = Color.WHITE if is_selected else TIME_COLOR


## The meso icon (item 9000001's first raw icon frame: it has no plain icon).
static func _get_meso_icon() -> Texture2D:
	var item: ItemData = Assets.item(MESO_ICON_ITEM)
	if item == null:
		return null
	var icon: SpriteAnimationData = item.icon if item.icon != null else item.icon_raw
	return icon.frames[0].texture if icon != null and not icon.frames.is_empty() else null


## Fills the detail for the selected mail: the 2× picture centered in its box, the count for stacks, the name, the
## sender, the date and the body.
func _show_detail() -> void:
	var detail: Control = get_node(DETAIL_NODE)
	var mail: Dictionary = get_selected()
	detail.visible = not mail.is_empty()
	if mail.is_empty():
		return
	var mail_type: int = int(mail["type"])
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
	var icon: TextureRect = detail.get_node(^"Icon")
	icon.texture = picture
	icon.visible = picture != null
	if picture != null:
		var drawn: Vector2 = picture.get_size() * ICON_SCALE
		icon.position = _get_vector(DETAIL + "pos/vector:detailItemIcon") + Vector2(ICON_BOX, ICON_BOX) - drawn / 2.0
		icon.size = drawn
	var count: int = maxi(int(mail.get("count", 1)), 1)
	var count_text: UiText = detail.get_node(^"Count")
	count_text.visible = item != null and ItemData.get_tab(item.id) != ItemData.Tab.EQUIP
	count_text.text = str(count)
	var shown_name: String = str(mail.get("title", ""))
	if item != null:
		# Stackable items always show their count ("… (1)" live), equipment its name alone.
		shown_name = (
			item.item_name
			if ItemData.get_tab(item.id) == ItemData.Tab.EQUIP
			else STACK_NAME % [item.item_name, count]
		)
	elif mail_type == ServerMail.TYPE_MESOS:
		shown_name = MESO_NAME % UiFormat.group_digits(int(mail.get("mesos", 0)))
	var name_text: UiText = detail.get_node(^"Name")
	if name_text.font != null:
		name_text.text = _cut(
			shown_name,
			name_text.font,
			NAME_SIZE,
			float(_layout.get_value(DETAIL + "detailItemNameWidth", 203)),
			true,
		)
	(detail.get_node(^"Sender") as UiText).text = str(mail.get("sender", ""))
	var date: Dictionary = Time.get_datetime_dict_from_unix_time(int(mail.get("received", 0)))
	(detail.get_node(^"Date") as UiText).text = "%02d/%02d/%04d %02d:%02d UTC" % [
		date["month"],
		date["day"],
		date["year"],
		date["hour"],
		date["minute"],
	]
	_show_body()


## The body's visible rows (7 from the body scroll's first) as text piece nodes.
func _show_body() -> void:
	var body: Control = get_node(BODY)
	for child: Node in body.get_children():
		body.remove_child(child)
		child.queue_free()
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
		var text: UiText = _make_text(
			"Piece%d" % body.get_child_count(),
			FONT_SIZE,
			piece.color,
			Vector2(piece.rect.position.x, piece.rect.position.y - top),
		)
		text.text = piece.text
		body.add_child(text)


## [param text] cut to [param width] px (with "..." when [param ellipsis]).
static func _cut(text: String, font: Font, font_size: int, width: float, ellipsis: bool) -> String:
	if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= width:
		return text
	var tail: String = ELLIPSIS if ellipsis else ""
	var shown: String = text
	while shown.length() > 1 and font.get_string_size(shown + tail, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > width:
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
		var in_list: bool = (
			click.position.x >= row_origin.x and click.position.x < row_origin.x + 210 and row >= 0
			and row < ROWS and click.position.y - row_origin.y - row * ROW_PITCH < 35
		)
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
