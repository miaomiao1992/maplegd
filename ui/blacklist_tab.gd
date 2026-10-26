## The user list's Blacklist tab (social.md Buddy 8; ui-windows.md 52; UI/UserList.img/Blacklist), in window
## coordinates: add (89, 353) and delete (178, 353) (delete with a selection, no confirmation); "layer:backgrnd2" under
## the buttons (the window shows it on this tab); the list (8, 57)–(289, 327) (its VScr4 bar at (292, 57), 270 long):
## "title_blacklist", "[n/100]" right-aligned at (272, 10), "list_head", then rows of 18 in two columns (entries 2k at
## x 2 and 2k + 1 at x 141), each over "list_body", the highlight "Member/selected" (136 × 18) on the selected entry
## and its name at (column + 7, y + 2) cut to 130 px, then "list_tail". A right-click opens MEMO. Assumed: rows start
## under the head at y 51. Hovering an entry shows the "Blacklist Information" tooltip (SP 953) with its name and
## memo.
class_name BlacklistTab
extends Control

const ROOT: String = "Blacklist/"
const LIST_RECT := Rect2(8, 57, 281, 270)
const COUNT_RIGHT := Vector2(272, 10)
const HEAD_TOP: float = 30.0
const ROWS_TOP: float = 51.0
const ROW_HEIGHT: float = 18.0
const COLUMNS: Array[float] = [2.0, 141.0]
const NAME_X: float = 7.0
const NAME_TOP: float = 2.0
const NAME_WIDTH: float = 130.0
## SP 953, over the hovered entry's name and memo (social.md 8; the line order is assumed, M).
const TIP_TITLE: String = "Blacklist Information"
const FONT_SIZE: int = 12
const BUTTONS: Array[String] = ["add", "delete"]
const ROWS: NodePath = ^"Rows"
const SCROLL: NodePath = ^"ScrollBar"

var _tool_tip: TextToolTip
var buddy_client: BuddyClient
var hud: Hud
## The selected entry's index (−1 for none).
var selected: int = -1


func build_extras(layout: UiLayoutData) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(314, 390)
	var rows := Control.new()
	rows.name = String(ROWS)
	rows.position = LIST_RECT.position
	rows.size = LIST_RECT.size
	rows.clip_contents = true
	add_child(rows)
	var scroll := UiScrollBar.new()
	scroll.name = String(SCROLL)
	scroll.pieces = "VScr4"
	scroll.position = Vector2(layout.get_vector(ROOT + "scroll:list_scroll/lt"))
	scroll.size = Vector2(15, int(layout.get_value(ROOT + "scroll:list_scroll/length", 270)))
	add_child(scroll)
	for button_name: String in BUTTONS:
		var button: TextureButton = UiSceneBuilder.make_button(layout, ROOT + "button:" + button_name)
		button.name = button_name.capitalize()
		add_child(button)


func _ready() -> void:
	var rows: Control = get_node(ROWS)
	rows.gui_input.connect(_on_rows_input)
	rows.mouse_exited.connect(
		func() -> void:
			_update_tool_tip(-1, Vector2.ZERO),
	)
	for button_name: String in BUTTONS:
		var button: TextureButton = get_node(button_name.capitalize())
		Hud.add_button_sounds(button)
		button.pressed.connect(_on_button.bind(button_name))


func refresh() -> void:
	if not is_inside_tree() or buddy_client == null:
		return
	if selected >= buddy_client.blacklist.size():
		selected = -1
	(get_node("Delete") as TextureButton).disabled = selected < 0
	_show_rows()


## The list as row nodes (rebuilt each refresh): the title, the count, the head, the bodies and the names.
func _show_rows() -> void:
	var rows: Control = get_node(ROWS)
	UiNodeCanvas.clear(rows)
	var layout: UiLayoutData = Assets.ui_layout("UserList")
	var font: Font = Assets.ui_font(FONT_SIZE)
	if layout == null or font == null:
		return
	_add_canvas(rows, layout, ROOT + "title_blacklist", Vector2.ZERO)
	_add_count(rows, layout, buddy_client.blacklist.size(), ServerBuddies.BLACKLIST_CAPACITY)
	_add_canvas(rows, layout, ROOT + "list_head", Vector2(0, HEAD_TOP))
	@warning_ignore("integer_division")
	var row_count: int = maxi((buddy_client.blacklist.size() + 1) / 2, 1)
	for row: int in row_count:
		_add_canvas(rows, layout, ROOT + "list_body", Vector2(0, ROWS_TOP + row * ROW_HEIGHT))
	_add_canvas(rows, layout, ROOT + "list_tail", Vector2(0, ROWS_TOP + row_count * ROW_HEIGHT))
	for index: int in buddy_client.blacklist.size():
		@warning_ignore("integer_division")
		var at := Vector2(COLUMNS[index % 2], ROWS_TOP + (index / 2) * ROW_HEIGHT)
		if index == selected:
			_add_canvas(rows, layout, ROOT + "Member/selected", at)
		var color: Color = Color.WHITE if index == selected else Color.BLACK
		var shown: String = str(buddy_client.blacklist[index]["name"])
		if font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x > NAME_WIDTH:
			while (
				shown.length() > 1
				and font.get_string_size(shown + "...", HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x > NAME_WIDTH
			):
				shown = shown.left(-1)
			shown += "..."
		UiNodeCanvas.text(
			rows,
			font,
			at + Vector2(NAME_X, NAME_TOP + font.get_ascent(FONT_SIZE)),
			shown,
			FONT_SIZE,
			color,
		)


func _add_canvas(rows: Control, layout: UiLayoutData, path: String, at: Vector2) -> void:
	var canvas: SpriteData = layout.get_canvas(path)
	if canvas != null:
		UiNodeCanvas.texture(rows, canvas.texture, at)


func _add_count(rows: Control, layout: UiLayoutData, count: int, capacity: int) -> void:
	var glyphs: Array[String] = ["["]
	for digit: String in str(count):
		glyphs.append(digit)
	glyphs.append("slash")
	for digit: String in str(capacity):
		glyphs.append(digit)
	glyphs.append("]")
	var width: float = 0.0
	var textures: Array[Texture2D] = []
	for glyph: String in glyphs:
		var canvas: SpriteData = layout.get_canvas("number/" + glyph)
		if canvas != null:
			textures.append(canvas.texture)
			width += canvas.texture.get_width()
	var x: float = COUNT_RIGHT.x - width
	for texture: Texture2D in textures:
		UiNodeCanvas.texture(rows, texture, Vector2(x, COUNT_RIGHT.y))
		x += texture.get_width()


func _index_at(local: Vector2) -> int:
	if local.y < ROWS_TOP:
		return -1
	var row: int = floori((local.y - ROWS_TOP) / ROW_HEIGHT)
	var column: int = 1 if local.x >= COLUMNS[1] else 0
	var index: int = row * 2 + column
	return index if index < buddy_client.blacklist.size() else -1


func _on_rows_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null:
		_update_tool_tip(_index_at(motion.position), motion.global_position)
		return
	var click := event as InputEventMouseButton
	if click == null or not click.pressed:
		return
	selected = _index_at(click.position)
	refresh()
	if click.button_index == MOUSE_BUTTON_RIGHT and selected >= 0:
		var entry: Dictionary = buddy_client.blacklist[selected]
		hud.show_context_menu(
			[
				[
					"BtMemo",
					func() -> void:
						var dialog := BuddyDialog.open(BuddyDialog.Kind.MEMO, [], str(entry["name"]))
						dialog.confirmed.connect(
							func(memo: String, _unused: String) -> void:
								buddy_client.request(Packet.BLACKLIST_MEMO, { "name": entry["name"], "memo": memo }),
						)
						hud.show_dialog(dialog),
				]
			]
			as Array[Array],
			click.global_position,
		)


func _on_button(button_name: String) -> void:
	match button_name:
		"add":
			hud.open_blacklist_add()
		"delete":
			if selected >= 0:
				buddy_client.request(Packet.BLACKLIST_DELETE, { "name": buddy_client.blacklist[selected]["name"] })


## The "Blacklist Information" tooltip of entry [param index] at the cursor [param at] (hidden for −1).
func _update_tool_tip(index: int, at: Vector2) -> void:
	if _tool_tip == null:
		_tool_tip = TextToolTip.new()
		_tool_tip.name = "ToolTip"
		add_child(_tool_tip)
	if index < 0 or buddy_client == null or index >= buddy_client.blacklist.size():
		_tool_tip.visible = false
		return
	var entry: Dictionary = buddy_client.blacklist[index]
	var text: String = TIP_TITLE + "\\n" + str(entry.get("name", ""))
	if not str(entry.get("memo", "")).is_empty():
		text += "\\n" + str(entry["memo"])
	_tool_tip.show_text(text, at)
