## The user list's Blacklist tab (social.md Buddy 8; ui-windows.md 52; UI/UserList.img/Blacklist), in window
## coordinates (v2.0.0 layout, ui-drawing.md "User List"): its bottom panel "layer:back_blacklist" (308 × 34) at
## (2, 353) under add (194, 366) and delete (251, 366), 54 × 16 (delete with a selection, no confirmation); the list
## (8, 57)–(289, 327) (its VScr4 bar at (292, 57), 292 long):
## "title_blacklist", "[n/100]" right-aligned at (272, 5), "list_head", then rows of 18 in two columns (entries 2k at
## x 2 and 2k + 1 at x 141), each over "list_body", the highlight "Member/selected" (136 × 18) on the selected entry
## and its name at (column + 7, y + 2) cut to 130 px, then "list_tail". A right-click opens MEMO. Assumed: rows start
## under the head at y 51. Hovering an entry shows the "Blacklist Information" tooltip (SP 953) with its name and
## memo. The list's nodes are saved on its "Rows" layer (made by [method build_extras]) and filled per refresh; only
## the rows the list's height shows have nodes (the list doesn't scroll).
class_name BlacklistTab
extends Control

## A right-click menu of [param items] ([art name, Callable] each) at the window point [param at].
signal context_menu_wanted(items: Array[Array], at: Vector2)
## A modal dialog to show (the memo).
signal dialog_wanted(dialog: Control)
## The add button: the blacklist add dialog.
signal add_wanted

const ROOT: String = "Blacklist/"
const LIST_RECT := Rect2(8, 57, 281, 270)
const COUNT_RIGHT := Vector2(272, 5)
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
const PANEL: String = "layer:back_blacklist"
const SCROLL_LENGTH: int = 292
const SCROLL: NodePath = ^"ScrollBar"
## The count's glyphs: "[", up to three digits, "slash", the capacity's three and "]".
const COUNT_GLYPHS: int = 9

var _tool_tip: TextToolTip
var buddy_client: BuddyClient
## The selected entry's index (−1 for none).
var selected: int = -1
## The Rows layer's nodes, in drawing order: the title, the count's glyphs, the head, a body per row in sight, the
## tail, then per entry in sight its highlight and its name.
var _title: TextureRect
var _count_glyphs: Array[TextureRect] = []
var _head: TextureRect
var _bodies: Array[TextureRect] = []
var _tail: TextureRect
var _highlights: Array[TextureRect] = []
var _names: Array[UiText] = []


func build_extras(layout: UiLayoutData) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = get_parent_control().size
	# The page's own bottom panel, under its buttons.
	var panel: TextureRect = UiSceneBuilder.make_canvas(layout, ROOT + PANEL)
	panel.name = "Panel"
	panel.position = -Vector2(layout.get_canvas(ROOT + PANEL).origin)
	add_child(panel)
	var rows := Control.new()
	rows.name = String(ROWS)
	rows.position = LIST_RECT.position
	rows.size = LIST_RECT.size
	rows.clip_contents = true
	add_child(rows)
	UiNodeCanvas.pooled_texture(rows).name = "Title"
	for index: int in COUNT_GLYPHS:
		UiNodeCanvas.pooled_texture(rows).name = "Count%d" % index
	UiNodeCanvas.pooled_texture(rows).name = "Head"
	# The rows whose top is inside the list (the rest are clipped away).
	var shown_rows: int = ceili((LIST_RECT.size.y - ROWS_TOP) / ROW_HEIGHT)
	for row: int in shown_rows:
		UiNodeCanvas.pooled_texture(rows).name = "Body%d" % row
	UiNodeCanvas.pooled_texture(rows).name = "Tail"
	for index: int in shown_rows * COLUMNS.size():
		UiNodeCanvas.pooled_texture(rows).name = "Highlight%d" % index
		UiNodeCanvas.pooled_text(rows).name = "Name%d" % index
	var scroll := UiScrollBar.new()
	scroll.name = String(SCROLL)
	scroll.pieces = "VScr4"
	scroll.position = Vector2(layout.get_vector(ROOT + "scroll:list_scroll/lt"))
	scroll.size = Vector2(15, int(layout.get_value(ROOT + "scroll:list_scroll/length", SCROLL_LENGTH)))
	add_child(scroll)
	for button_name: String in BUTTONS:
		var button: TextureButton = UiSceneBuilder.make_button(layout, ROOT + "button:" + button_name)
		button.name = button_name.capitalize()
		add_child(button)


func _ready() -> void:
	var rows: Control = get_node(ROWS)
	_title = rows.get_node(^"Title")
	for index: int in COUNT_GLYPHS:
		_count_glyphs.append(rows.get_node("Count%d" % index))
	_head = rows.get_node(^"Head")
	var shown_rows: int = ceili((LIST_RECT.size.y - ROWS_TOP) / ROW_HEIGHT)
	for row: int in shown_rows:
		_bodies.append(rows.get_node("Body%d" % row))
	_tail = rows.get_node(^"Tail")
	for index: int in shown_rows * COLUMNS.size():
		_highlights.append(rows.get_node("Highlight%d" % index))
		_names.append(rows.get_node("Name%d" % index))
	rows.gui_input.connect(_on_rows_input)
	rows.mouse_exited.connect(
		func() -> void:
			_update_tool_tip(-1, Vector2.ZERO),
	)
	for button_name: String in BUTTONS:
		var button: TextureButton = get_node(button_name.capitalize())
		button.pressed.connect(_on_button.bind(button_name))


func refresh() -> void:
	if not is_inside_tree() or buddy_client == null:
		return
	if selected >= buddy_client.blacklist.size():
		selected = -1
	(get_node("Delete") as TextureButton).disabled = selected < 0
	_show_rows()


## Fills the list's nodes: the title, the count, the head, the bodies, the tail and the names in sight.
func _show_rows() -> void:
	var rows: Control = get_node(ROWS)
	UiNodeCanvas.hide_from(rows, 0)
	var layout: UiLayoutData = Assets.ui_layout("UserList")
	var font: Font = Assets.ui_font(FONT_SIZE)
	if layout == null or font == null:
		return
	_show_canvas(_title, layout, ROOT + "title_blacklist", Vector2.ZERO)
	_show_count(layout, buddy_client.blacklist.size(), Buddies.BLACKLIST_CAPACITY)
	_show_canvas(_head, layout, ROOT + "list_head", Vector2(0, HEAD_TOP))
	@warning_ignore("integer_division")
	var row_count: int = maxi((buddy_client.blacklist.size() + 1) / 2, 1)
	for row: int in mini(row_count, _bodies.size()):
		_show_canvas(_bodies[row], layout, ROOT + "list_body", Vector2(0, ROWS_TOP + row * ROW_HEIGHT))
	_show_canvas(_tail, layout, ROOT + "list_tail", Vector2(0, ROWS_TOP + row_count * ROW_HEIGHT))
	for index: int in mini(buddy_client.blacklist.size(), _names.size()):
		@warning_ignore("integer_division")
		var at := Vector2(COLUMNS[index % 2], ROWS_TOP + (index / 2) * ROW_HEIGHT)
		if index == selected:
			_show_canvas(_highlights[index], layout, ROOT + "Member/selected", at)
		var color: Color = Color.WHITE if index == selected else Color.BLACK
		var shown: String = TextFormat.cut_to_width(
			str(buddy_client.blacklist[index]["name"]),
			font,
			FONT_SIZE,
			NAME_WIDTH,
		)
		UiNodeCanvas.show_text(
			_names[index],
			font,
			at + Vector2(NAME_X, NAME_TOP + font.get_ascent(FONT_SIZE)),
			shown,
			FONT_SIZE,
			color,
		)


func _show_canvas(shown_rect: TextureRect, layout: UiLayoutData, path: String, at: Vector2) -> void:
	var canvas: SpriteData = layout.get_canvas(path)
	if canvas != null:
		UiNodeCanvas.show_texture(shown_rect, canvas.texture, at)


func _show_count(layout: UiLayoutData, count: int, capacity: int) -> void:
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
	for index: int in mini(textures.size(), _count_glyphs.size()):
		UiNodeCanvas.show_texture(_count_glyphs[index], textures[index], Vector2(x, COUNT_RIGHT.y))
		x += textures[index].get_width()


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
		_update_tool_tip(_index_at(motion.position), TextToolTip.get_cursor(self, motion.global_position))
		return
	var click := event as InputEventMouseButton
	if click == null or not click.pressed:
		return
	selected = _index_at(click.position)
	refresh()
	if click.button_index == MOUSE_BUTTON_RIGHT and selected >= 0:
		var entry: Dictionary = buddy_client.blacklist[selected]
		context_menu_wanted.emit(
			[
				[
					"BtMemo",
					func() -> void:
						var dialog := BuddyDialog.open(BuddyDialog.Kind.MEMO, [], str(entry["name"]))
						dialog.confirmed.connect(
							func(memo: String, _unused: String) -> void:
								buddy_client.request(
									BuddyPackets.BLACKLIST_MEMO,
									{ "name": entry["name"], "memo": memo },
								),
						)
						dialog_wanted.emit(dialog),
				]
			]
			as Array[Array],
			click.global_position,
		)


func _on_button(button_name: String) -> void:
	match button_name:
		"add":
			add_wanted.emit()
		"delete":
			if selected >= 0:
				buddy_client.request(
					BuddyPackets.BLACKLIST_DELETE,
					{ "name": buddy_client.blacklist[selected]["name"] },
				)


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
