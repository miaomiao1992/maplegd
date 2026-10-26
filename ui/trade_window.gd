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
## its top 20 px (assumed). Its scene (res://ui/<client>/TradeWindow.tscn, made by [method build_extras]) holds
## every part; the names, mesos, locks, items and chat are filled at run time.
class_name TradeWindow
extends Control

signal trade_pressed
signal cancel_pressed
signal mesos_wanted
signal chat_requested(text: String)
## claim: the Report window on the room's chat.
signal report_requested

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
const WARNING: String = (
	"#fUI/Trade.img/TradeWarning/icon# When trading mesos, beware of #rfraud#k.\r\n\r\n"
	+ "#fUI/Trade.img/TradeWarning/icon# Exchanging in-game assets or services for #rcash, gift cards or physical"
	+ " goods#k violates the EULA and may result in a permanent ban. Resulting losses #rcannot be restored#k."
	+ "\r\n\r\n#fUI/Trade.img/TradeWarning/icon# Please be aware that a #r5% fee will be deducted#k from meso"
	+ " transactions."
)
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

const SIDE_NODES: Array[String] = ["Other", "Own"]
const SCENE_NAME: String = "TradeWindow"
const WARNING_NODE: NodePath = ^"Warning"
const LOG: NodePath = ^"Log"
const INPUT: NodePath = ^"Input"

var _layout: UiLayoutData
var _names: Array[String] = ["", ""]
## Whether each side pressed Trade.
var _locked: Array[bool] = [false, false]
var _mesos: Array[int] = [0, 0]
var _avatars: Array[Avatar] = [null, null]
var _slots: Array[Array] = [[], []]
var _log: RoomChatLog
var _input: LineEdit
var _grab: Variant = null


static func create() -> TradeWindow:
	var path: String = UiSceneBuilder.get_scene_path(Assets.root, SCENE_NAME)
	if ResourceLoader.exists(path):
		return load(path).instantiate() as TradeWindow
	var window := TradeWindow.new()
	window.build_extras()
	return window


## Adds the window's nodes (saved with its scene): the background, per side the avatar, the 9 item slots, the lock
## overlay, the name and the mesos; the warning's texts and icons; the chat log, its scroll bar, the edit and the
## buttons.
func build_extras() -> void:
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	if layout == null:
		return
	_layout = layout
	var background: TextureRect = UiSceneBuilder.make_canvas(layout, ROOT + "backgrnd")
	background.name = "Background"
	add_child(background)
	size = background.size
	var item_layout: UiLayoutData = Assets.ui_layout(ITEM_UI)
	var shadow: SpriteData = item_layout.get_canvas(ITEM_SHADOW) if item_layout != null else null
	for side: int in 2:
		var prefix: String = SIDE_NODES[side]
		var key: String = "other" if side == SIDE_OTHER else "my"
		var avatar := Avatar.new()
		avatar.name = prefix + "Avatar"
		avatar.position = Vector2(layout.get_vector(ROOT + "vector:%sAvatar" % key))
		add_child(avatar)
		var base := Vector2(layout.get_vector(ROOT + "vector:%sItem" % key))
		for index: int in CELLS:
			var slot := ItemSlot.new()
			slot.name = "%sSlot%d" % [prefix, index]
			if shadow != null:
				slot.shadow = shadow.texture
			slot.position = base + _get_cell_offset(index) - ItemSlot.ICON_BASE
			slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(slot)
		var grid_lt := Vector2(layout.get_vector(ROOT + "vector:%sItemGrid_lt" % key))
		var lock := ColorRect.new()
		lock.name = prefix + "Lock"
		lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lock.color = LOCK_COLOR
		lock.position = grid_lt
		lock.size = Vector2(layout.get_vector(ROOT + "vector:%sItemGrid_rb" % key)) - grid_lt
		lock.visible = false
		add_child(lock)
	for side: int in 2:
		var prefix: String = SIDE_NODES[side]
		var key: String = "other" if side == SIDE_OTHER else "my"
		add_child(
			_make_text(
				prefix + "Name",
				NAME_FONT_SIZE,
				Color.WHITE,
				Vector2(layout.get_vector(ROOT + "vector:%sName" % key)),
			)
		)
		add_child(
			_make_text(
				prefix + "Meso",
				FONT_SIZE,
				Color.BLACK,
				Vector2(layout.get_vector(ROOT + "vector:%sMeso" % key)),
			)
		)
	_add_warning()
	var chat_log := RoomChatLog.new()
	chat_log.name = String(LOG)
	var chat_lt := Vector2(layout.get_vector(ROOT + "vector:chat_lt")) + CHAT_INSET
	chat_log.position = chat_lt
	chat_log.size = Vector2(CHAT_WRAP_WIDTH, Vector2(layout.get_vector(ROOT + "vector:chat_rb")).y - chat_lt.y)
	add_child(chat_log)
	var scroll := UiScrollBar.new()
	scroll.name = "Scroll"
	scroll.pieces = "VScr4"
	scroll.position = Vector2(layout.get_vector(ROOT + "vector:scrollBar_lt"))
	scroll.size = Vector2(15, int(layout.get_value(ROOT + "scrollBarLength", 214)))
	add_child(scroll)
	var input: LineEdit = RoomChatLog.make_input(INPUT_LIMIT)
	input.name = String(INPUT)
	input.add_theme_color_override(&"font_color", EDIT_COLOR)
	var edit_lt := Vector2(layout.get_vector(ROOT + "vector:editChat_lt"))
	input.position = edit_lt
	input.custom_minimum_size = Vector2.ZERO
	input.size = Vector2(layout.get_vector(ROOT + "vector:editChat_rb")) - edit_lt
	add_child(input)
	for button_name: String in ["trade", "reset", "coin", "enter", "claim"]:
		var button: TextureButton = UiSceneBuilder.make_button(layout, ROOT + "button:" + button_name)
		button.name = button_name
		add_child(button)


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
	if _layout == null or not has_node(LOG):
		return
	for side: int in 2:
		_avatars[side] = get_node(SIDE_NODES[side] + "Avatar")
		_slots[side] = []
		for index: int in CELLS:
			_slots[side].append(get_node("%sSlot%d" % [SIDE_NODES[side], index]))
	_log = get_node(LOG)
	# Not saved with the scene: the log's pitch and wrap indent.
	_log.line_pitch = CHAT_PITCH
	_log.wrap_prefix = CHAT_WRAP_PREFIX
	_log.resize_to(_log.size)
	_log.attach_scroll(get_node(^"Scroll"))
	_input = get_node(INPUT)
	_input.text_submitted.connect(_on_submitted)
	_input.gui_input.connect(
		func(event: InputEvent) -> void:
			if event.is_action_pressed(&"ui_cancel") and _input.has_focus():
				_input.release_focus()
				_input.accept_event(),
	)
	for button_name: String in ["trade", "reset", "coin", "enter", "claim"]:
		var button: TextureButton = get_node(button_name)
		Hud.add_button_sounds(button)
		button.pressed.connect(_on_button.bind(button_name))
	for side: int in 2:
		_show_side(side)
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
	_show_side(side)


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
	_show_side(side)


## [param side] pressed Trade: its grid gets the overlay; your own press also disables Trade and coin.
func set_locked(side: int) -> void:
	_locked[side] = true
	_refresh_buttons()
	_show_side(side)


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


## Adds the warning (SP 474) as scene nodes: its text pieces and icons, the first cap line WARNING_TOP below
## warning_lt, then 12 px per line and 20 after an empty line.
func _add_warning() -> void:
	var normal: Color = _argb(int(_layout.get_value(ROOT + "colorWarningNormal", -13812401)))
	var highlight: Color = _argb(int(_layout.get_value(ROOT + "colorWarningHighlight", -5631744)))
	var colors: Array = DialogText.COLORS.duplicate()
	colors[0] = normal
	colors[1] = highlight
	var top_left := Vector2(_layout.get_vector(ROOT + "vector:warning_lt"))
	var width: int = int(Vector2(_layout.get_vector(ROOT + "vector:warning_rb")).x - top_left.x)
	var laid: Dictionary = DialogText.layout(
		WARNING,
		width,
		0,
		DialogText.DEFAULT_COLOR,
		{ "colors": colors, "empty_line_height": EMPTY_MARK },
	)
	var pieces: Array = laid["pieces"]
	# A new line starts where x goes back to the left.
	var top: int = WARNING_TOP
	var previous_x: int = -1
	var previous_y: int = -1
	for piece: DialogText.Piece in pieces:
		var line_y: int = piece.rect.position.y
		if previous_x >= 0 and piece.rect.position.x <= previous_x:
			top += WARNING_PARAGRAPH if line_y - previous_y > EMPTY_MARK else WARNING_PITCH
		if previous_x < 0 or piece.rect.position.x <= previous_x:
			previous_y = line_y
		previous_x = piece.rect.position.x
		piece.rect.position.y = top
	var holder := Control.new()
	holder.name = String(WARNING_NODE)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.position = top_left
	add_child(holder)
	var font: Font = Assets.ui_font(FONT_SIZE)
	for index: int in pieces.size():
		var piece: DialogText.Piece = pieces[index]
		if piece.kind == DialogText.Kind.TEXT and font != null:
			# Drawn on the cap line: the text's top is its baseline less the ascent.
			var text: UiText = _make_text(
				"Text%d" % index,
				FONT_SIZE,
				piece.color,
				Vector2(piece.rect.position) + Vector2(0, CAP_HEIGHT - font.get_ascent(FONT_SIZE)),
			)
			text.text = piece.text
			holder.add_child(text)
		elif piece.kind == DialogText.Kind.IMAGE:
			var icon := TextureRect.new()
			icon.name = "Icon%d" % index
			icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			icon.texture = piece.texture
			icon.position = Vector2(piece.rect.position)
			icon.size = piece.texture.get_size()
			holder.add_child(icon)


## An ARGB color stored as a signed 32-bit int.
static func _argb(value: int) -> Color:
	return Color.hex(((value & 0xFFFFFF) << 8) | ((value >> 24) & 0xFF))


## [param side]'s lock overlay, its name (cut to 83 px, centered on its name point) and its mesos (with commas,
## right-aligned at its meso point).
func _show_side(side: int) -> void:
	if not is_node_ready() or _layout == null:
		return
	var prefix: String = SIDE_NODES[side]
	var key: String = "other" if side == SIDE_OTHER else "my"
	(get_node(prefix + "Lock") as CanvasItem).visible = _locked[side]
	var name_text: UiText = get_node(prefix + "Name")
	var name_font: Font = name_text.font
	if name_font != null:
		var shown: String = _names[side]
		while (
			shown.length() > 1
			and name_font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_FONT_SIZE).x > NAME_WIDTH
		):
			shown = shown.left(-1)
		name_text.text = shown
		var center := Vector2(_layout.get_vector(ROOT + "vector:%sName" % key))
		name_text.position.x = floorf(
			center.x - name_font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_FONT_SIZE).x / 2.0
		)
	var meso: UiText = get_node(prefix + "Meso")
	if meso.font != null:
		meso.text = UiFormat.group_digits(_mesos[side])
		var meso_at := Vector2(_layout.get_vector(ROOT + "vector:%sMeso" % key))
		meso.position.x = meso_at.x - meso.font.get_string_size(meso.text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x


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
			report_requested.emit()


## Puts [param text] back into the edit (a line sent too soon after the last).
func restore_input(text: String) -> void:
	_input.text = text
	_input.caret_column = text.length()


func _on_submitted(text: String) -> void:
	if text.strip_edges().is_empty():
		_input.release_focus()
		return
	# Cleared first: a too-early line is put back by the handler.
	_input.clear()
	chat_requested.emit(text)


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
