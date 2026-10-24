## The trade window (social.md "Trade"; ui-windows.md 64-67; UI/Trade.img/TradingRoom, 567 × 422 in one piece with the
## chat and warning panels; the part right of the warning, x ≥ 271 and y ≥ 294, lets clicks through). The partner is
## on the left: avatar at (67, 101), name (Arial 11 white, cut to 83 px) centered on x 63 at y 108, items from
## (8, 164), mesos (with commas) right-aligned at x 101 on y 245. You are on the right: (229, 101), x 228, items from
## (171, 164), mesos at x 280. Items sit in 3 × 3 grids of 39 × 37 cells, each icon's bottom-left on the cell's anchor
## like an inventory slot; a side that pressed Trade gets a #80FFFFFF overlay on its grid. The chat log fills
## (297, 26)-(537, 242) (16 px rows, 13 of them, wrapped at 222 px) with the scroll bar at (543, 23), 214 long, and
## the edit (Arial 12 #555555) at (298, 250)-(495, 269). The warning (SP 474) is laid out in (20, 294)-(272, 400) in
## colorWarningNormal with highlights in colorWarningHighlight, 12 px lines and 20 px between paragraphs (measured
## from live screenshots). Buttons: trade (116, 48), reset = cancel (116, 70), coin (your mesos; trade and coin are
## disabled while alone or after your press), enter (send), claim (Report; nothing yet). Opens centered; dragged by
## its top 20 px (assumed).
class_name TradeWindow
extends Control

signal trade_pressed
signal cancel_pressed
signal mesos_wanted
signal chat_requested(text: String)

const UI_NAME: String = "Trade"
const ROOT: String = "TradingRoom/"
const ITEM_UI: String = "Item"
const ITEM_SHADOW: String = "canvas:shadow"
const CELLS: int = 9
const COLUMNS: int = 3
const FONT_SIZE: int = 12
const INPUT_LIMIT: int = 70
const DRAG_HEIGHT: float = 20.0
## The chat lines: 16 px apart, wrapped rows starting 2 spaces in (measured from live screenshots).
const CHAT_PITCH: float = 16.0
const CHAT_WRAP_PREFIX: String = "  "
## The text's offset inside chat_lt (measured from live screenshots).
const CHAT_INSET := Vector2(2, 2)
const CHAT_WRAP_WIDTH: float = 222.0
const EDIT_COLOR := Color8(0x55, 0x55, 0x55)
const NAME_FONT_SIZE: int = 11
const NAME_WIDTH: float = 83.0
const LOCK_COLOR := Color(1, 1, 1, 0x80 / 255.0)
## Your lines and the partner's (assumed the MapleChat colors of positions 0 and 1; they match the screenshots).
const OWN_COLOR := Color8(0x21, 0x37, 0x54)
const PARTNER_COLOR := Color8(0x00, 0x66, 0x99)
const SYSTEM_COLOR := Color.BLACK
const WARNING: String = "#fUI/Trade.img/TradeWarning/icon# When trading mesos, beware of #rfraud#k.\r\n\r\n" \
		+ "#fUI/Trade.img/TradeWarning/icon# Exchanging in-game assets or services for #rcash, gift cards or physical" \
		+ " goods#k violates the EULA and may result in a permanent ban. Resulting losses #rcannot be restored#k." \
		+ "\r\n\r\n#fUI/Trade.img/TradeWarning/icon# Please be aware that a #r5% fee will be deducted#k from meso" \
		+ " transactions."
## The warning's lines: the first cap line 4 px below warning_lt, 12 px apart, 20 between paragraphs; icons sit on
## the cap line (measured from live screenshots; DialogText's wrapping matches live, its line heights don't).
const WARNING_TOP: int = 4
const WARNING_PITCH: int = 12
const WARNING_PARAGRAPH: int = 20
const CAP_HEIGHT: int = 9
## Marks DialogText's empty lines so they can be told from wrapped ones.
const EMPTY_MARK: int = 1000
const SIDE_OTHER: int = 0
const SIDE_OWN: int = 1

var _layout: UiLayoutData
var _names: Array[String] = ["", ""]
## Whether each side pressed Trade (its grid is overlaid).
var _locked: Array[bool] = [false, false]
var _mesos: Array[int] = [0, 0]
var _avatars: Array[Avatar] = [null, null]
var _slots: Array[Array] = [[], []]
var _text_layer: Control
var _warning: Array = []
var _log: RoomChatLog
var _input: LineEdit
var _grab: Variant = null


static func create() -> TradeWindow:
	return TradeWindow.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_layout = Assets.ui_layout(UI_NAME)
	if _layout == null:
		return
	var background: TextureRect = UiSceneBuilder.make_canvas(_layout, ROOT + "backgrnd")
	add_child(background)
	size = background.size
	var item_layout: UiLayoutData = Assets.ui_layout(ITEM_UI)
	var shadow: SpriteData = item_layout.get_canvas(ITEM_SHADOW) if item_layout != null else null
	for side: int in 2:
		var avatar := Avatar.new()
		avatar.position = Vector2(_layout.get_vector(ROOT + ("vector:otherAvatar" if side == SIDE_OTHER else "vector:myAvatar")))
		add_child(avatar)
		_avatars[side] = avatar
		var base := Vector2(_layout.get_vector(ROOT + ("vector:otherItem" if side == SIDE_OTHER else "vector:myItem")))
		for index: int in CELLS:
			var slot := ItemSlot.new()
			if shadow != null:
				slot.shadow = shadow.texture
			slot.position = base + _get_cell_offset(index) - ItemSlot.ICON_BASE
			slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(slot)
			_slots[side].append(slot)
	_text_layer = Control.new()
	_text_layer.size = size
	_text_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text_layer.draw.connect(_draw_texts)
	add_child(_text_layer)
	_log = RoomChatLog.new()
	_log.name = "Log"
	_log.line_pitch = CHAT_PITCH
	_log.wrap_prefix = CHAT_WRAP_PREFIX
	var chat_lt := Vector2(_layout.get_vector(ROOT + "vector:chat_lt")) + CHAT_INSET
	_log.position = chat_lt
	add_child(_log)
	_log.resize_to(Vector2(CHAT_WRAP_WIDTH, Vector2(_layout.get_vector(ROOT + "vector:chat_rb")).y - chat_lt.y))
	var scroll := UiScrollBar.new()
	scroll.pieces = "VScr4"
	scroll.position = Vector2(_layout.get_vector(ROOT + "vector:scrollBar_lt"))
	scroll.size = Vector2(15, int(_layout.get_value(ROOT + "scrollBarLength", 214)))
	add_child(scroll)
	_log.attach_scroll(scroll)
	_input = RoomChatLog.make_input(INPUT_LIMIT)
	_input.add_theme_color_override(&"font_color", EDIT_COLOR)
	var edit_lt := Vector2(_layout.get_vector(ROOT + "vector:editChat_lt"))
	_input.position = edit_lt
	_input.custom_minimum_size = Vector2.ZERO
	add_child(_input)
	_input.size = Vector2(_layout.get_vector(ROOT + "vector:editChat_rb")) - edit_lt
	_input.text_submitted.connect(_on_submitted)
	_input.gui_input.connect(func(event: InputEvent) -> void:
		if event.is_action_pressed(&"ui_cancel") and _input.has_focus():
			_input.release_focus()
			_input.accept_event())
	for button_name: String in ["trade", "reset", "coin", "enter", "claim"]:
		var button: TextureButton = UiSceneBuilder.make_button(_layout, ROOT + "button:" + button_name)
		button.name = button_name
		Hud.add_button_sounds(button)
		button.pressed.connect(_on_button.bind(button_name))
		add_child(button)
	_lay_out_warning()
	_refresh_buttons()


## Shows [param side]'s character ([constant SIDE_OTHER] or [constant SIDE_OWN]): its name and look; an empty
## name clears the side (the partner left).
func set_character(side: int, character_name: String, look: Array) -> void:
	_names[side] = character_name
	var avatar: Avatar = _avatars[side]
	avatar.visible = not character_name.is_empty()
	if avatar.visible:
		avatar.wear(look)
		avatar.show_action(avatar.stand_action, false)
	_refresh_buttons()
	_text_layer.queue_redraw()


## Shows [param item_id] × [param count] in [param side]'s cell [param index] (0 clears it).
func set_item(side: int, index: int, item_id: int, count: int) -> void:
	var slot: ItemSlot = _slots[side][index]
	# Equipment shows no count here (live screenshots), unlike the inventory.
	slot.show_count = ItemData.get_tab(item_id) != ItemData.Tab.EQUIP
	slot.item_id = item_id
	slot.count = count


func get_item(side: int, index: int) -> int:
	return (_slots[side][index] as ItemSlot).item_id


## The first empty cell of [param side], −1 when full.
func get_free_cell(side: int) -> int:
	for index: int in CELLS:
		if get_item(side, index) == 0:
			return index
	return -1


func set_mesos(side: int, amount: int) -> void:
	_mesos[side] = amount
	_text_layer.queue_redraw()


## [param side] pressed Trade: its grid gets the overlay; your own press also disables Trade and coin.
func set_locked(side: int) -> void:
	_locked[side] = true
	_refresh_buttons()
	_text_layer.queue_redraw()


func is_locked(side: int) -> bool:
	return _locked[side]


## Whether you may add items or mesos: the partner is there and you haven't pressed Trade.
func can_offer() -> bool:
	return not _names[SIDE_OTHER].is_empty() and not _locked[SIDE_OWN]


func _refresh_buttons() -> void:
	for button_name: NodePath in [^"trade", ^"coin"]:
		(get_node(button_name) as TextureButton).disabled = not can_offer()


## Your cell under [param point] (window coordinates; the 32 × 32 hit box of each cell), −1 for none.
func get_own_cell_at(point: Vector2) -> int:
	var base := Vector2(_layout.get_vector(ROOT + "vector:myItemGrid_lt"))
	for index: int in CELLS:
		if Rect2(base + _get_cell_offset(index), ItemSlot.SLOT_SIZE).has_point(point):
			return index
	return -1


func _has_point(point: Vector2) -> bool:
	if _layout == null:
		return Rect2(Vector2.ZERO, size).has_point(point)
	var warning_rb := Vector2(_layout.get_vector(ROOT + "vector:warning_rb"))
	if point.x >= warning_rb.x - 1 and point.y >= Vector2(_layout.get_vector(ROOT + "vector:warning_lt")).y:
		return false
	return Rect2(Vector2.ZERO, size).has_point(point)


func add_chat_line(sender: String, text: String, own: bool) -> void:
	_log.add_line("%s : %s" % [sender, text], OWN_COLOR if own else PARTNER_COLOR)


func add_system_line(text: String) -> void:
	_log.add_line(text, SYSTEM_COLOR)


## The cell offset from a grid's base: 39 px per column, 37 per row.
func _get_cell_offset(index: int) -> Vector2:
	var width: float = float(_layout.get_value(ROOT + "itemGridWidth", 39))
	var height: float = float(_layout.get_value(ROOT + "itemGridHeight", 37))
	return Vector2(width * (index % COLUMNS), height * floorf(float(index) / COLUMNS))


func _lay_out_warning() -> void:
	var normal: Color = _argb(int(_layout.get_value(ROOT + "colorWarningNormal", -13812401)))
	var highlight: Color = _argb(int(_layout.get_value(ROOT + "colorWarningHighlight", -5631744)))
	var colors: Array = DialogText.COLORS.duplicate()
	colors[0] = normal
	colors[1] = highlight
	var top_left := Vector2(_layout.get_vector(ROOT + "vector:warning_lt"))
	var width: int = int(Vector2(_layout.get_vector(ROOT + "vector:warning_rb")).x - top_left.x)
	var laid: Dictionary = DialogText.layout(WARNING, width, 0, DialogText.DEFAULT_COLOR,
			{"colors": colors, "empty_line_height": EMPTY_MARK})
	_warning = laid["pieces"]
	# A new line starts where x goes back to the left. Each line's top: the first at WARNING_TOP, then 12 px per
	# line, 20 after an empty line.
	var top: int = WARNING_TOP
	var previous_x: int = -1
	var previous_y: int = -1
	for piece: DialogText.Piece in _warning:
		var line_y: int = piece.rect.position.y
		if previous_x >= 0 and piece.rect.position.x <= previous_x:
			top += WARNING_PARAGRAPH if line_y - previous_y > EMPTY_MARK else WARNING_PITCH
		if previous_x < 0 or piece.rect.position.x <= previous_x:
			previous_y = line_y
		previous_x = piece.rect.position.x
		piece.rect.position.y = top


## An ARGB color stored as a signed 32-bit int.
static func _argb(value: int) -> Color:
	return Color.hex(((value & 0xFFFFFF) << 8) | ((value >> 24) & 0xFF))


func _draw_texts() -> void:
	var font: Font = Assets.ui_font(FONT_SIZE)
	if font == null:
		return
	var ascent: float = font.get_ascent(FONT_SIZE)
	var name_font: Font = Assets.ui_font(NAME_FONT_SIZE)
	if name_font == null:
		name_font = font
	for side: int in 2:
		if _locked[side]:
			var grid_lt := Vector2(_layout.get_vector(ROOT + ("vector:otherItemGrid_lt" if side == SIDE_OTHER
					else "vector:myItemGrid_lt")))
			var grid_rb := Vector2(_layout.get_vector(ROOT + ("vector:otherItemGrid_rb" if side == SIDE_OTHER
					else "vector:myItemGrid_rb")))
			_text_layer.draw_rect(Rect2(grid_lt, grid_rb - grid_lt), LOCK_COLOR)
		var center: Vector2 = Vector2(_layout.get_vector(ROOT + ("vector:otherName" if side == SIDE_OTHER else "vector:myName")))
		var shown: String = _names[side]
		while shown.length() > 1 \
				and name_font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_FONT_SIZE).x > NAME_WIDTH:
			shown = shown.left(-1)
		var width: float = name_font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_FONT_SIZE).x
		_text_layer.draw_string(name_font, Vector2(floorf(center.x - width / 2.0),
				center.y + name_font.get_ascent(NAME_FONT_SIZE)), shown, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_FONT_SIZE,
				Color.WHITE)
		var meso_at := Vector2(_layout.get_vector(ROOT + ("vector:otherMeso" if side == SIDE_OTHER else "vector:myMeso")))
		var amount: String = UiFormat.group_digits(_mesos[side])
		var amount_width: float = font.get_string_size(amount, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
		_text_layer.draw_string(font, Vector2(meso_at.x - amount_width, meso_at.y + ascent), amount,
				HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color.BLACK)
	var top_left := Vector2(_layout.get_vector(ROOT + "vector:warning_lt"))
	for piece: DialogText.Piece in _warning:
		var at: Vector2 = top_left + Vector2(piece.rect.position)
		if piece.kind == DialogText.Kind.TEXT:
			_text_layer.draw_string(font, at + Vector2(0, CAP_HEIGHT), piece.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
					FONT_SIZE, piece.color)
		elif piece.kind == DialogText.Kind.IMAGE:
			_text_layer.draw_texture(piece.texture, at)


func _on_button(button_name: String) -> void:
	match button_name:
		"trade":
			trade_pressed.emit()
		"reset":
			cancel_pressed.emit()
		"coin":
			mesos_wanted.emit()
		"enter":
			_on_submitted(_input.text)
		"claim":
			# The Report window isn't built yet (Phase 6).
			pass


func _on_submitted(text: String) -> void:
	if text.strip_edges().is_empty():
		_input.release_focus()
		return
	chat_requested.emit(text)
	_input.clear()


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
