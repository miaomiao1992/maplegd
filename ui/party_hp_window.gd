## The Party HP window (ui-windows.md 55; PartyHP.img): one row per party member in slot order (the character
## included), width max(150, the widest name in Arial 12 + 100), height members × 17 + 5 (CW lays it out with a
## font height of 12, so 17 px rows), kept at its top as rows come and go. A 9-slice frame (nw / n / ne, w / c / e,
## sw / s / se, the right column 144 px wide). Per row (rowY = r × 17):
## - the name at (22, rowY + 5), Arial 12, black for a member in the character's map, #404040 otherwise;
## - the leader's bossOn (in the map or online) / bossOff (offline) at (4, rowY + 4); others userOn (in the map) /
##   userOff (offline) at (8, rowY + 8), none for a member online elsewhere;
## - GaugeBar/bar at (W − 72, rowY + 8), filled with "gauge" columns from x W − 72 (64 px at full: the character's
##   own HP, a member in the map from its HP percent, 0 elsewhere), then "graduation" on top at (W − 75, rowY + 5).
## Canvases are placed without their origins. Opens at (W − 174, H − 218); the whole window drags (assumed). Its
## scene (res://ui/<client>/PartyHpWindow.tscn, made by [method build_extras]) holds the frame and six rows (icon,
## name, bar, fill, graduation); [method set_rows] fills and places them.
class_name PartyHpWindow
extends Control

const UI_NAME: String = "PartyHP"
const SCENE_NAME: String = "PartyHpWindow"
const MAX_ROWS: int = 6
const MIN_WIDTH: float = 150.0
const NAME_MARGIN: float = 100.0
## CW's layout font height (Arial 12 as 12 px) plus the 5 px gap.
const ROW_HEIGHT: float = 17.0
const ROW_GAP: float = 5.0
const NAME_AT := Vector2(22, 5)
const LEADER_AT := Vector2(4, 4)
const MEMBER_AT := Vector2(8, 8)
const BAR_RIGHT: float = 72.0
const BAR_TOP: float = 8.0
const GRADUATION_RIGHT: float = 75.0
const GRADUATION_TOP: float = 5.0
const FILL_WIDTH: int = 64
const FONT_SIZE: int = 12
const AWAY_COLOR := Color8(0x40, 0x40, 0x40)
## The default spot from the bottom-right corner (ui.md 11).
const DEFAULT_FROM_CORNER := Vector2(174, 218)
const FRAME_PIECES: Array[String] = ["nw", "n", "ne", "w", "c", "e", "sw", "s", "se"]
const ICONS: Array[String] = ["bossOn", "bossOff", "userOn", "userOff"]
const FRAME: NodePath = ^"Frame"
const ROWS: NodePath = ^"Rows"

## One row per member, in slot order: {"character_id", "name", "leader", "online", "in_map", "fill"}.
var rows: Array[Dictionary] = []
var _placed: bool = false
var _grab: Variant = null


static func create() -> PartyHpWindow:
	var path: String = UiSceneBuilder.get_scene_path(Assets.root, SCENE_NAME)
	if ResourceLoader.exists(path):
		return load(path).instantiate() as PartyHpWindow
	var window := PartyHpWindow.new()
	window.build_extras()
	return window


## Adds the window's nodes (saved with its scene): the nine frame pieces and the rows, each with its four icons
## (one shown), name, bar, fill and graduation.
func build_extras() -> void:
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	if layout == null:
		return
	var frame := Control.new()
	frame.name = String(FRAME)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(frame)
	for piece_name: String in FRAME_PIECES:
		var piece: TextureRect = _make_piece(layout, piece_name)
		piece.name = piece_name.to_upper()
		piece.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		piece.stretch_mode = TextureRect.STRETCH_SCALE
		frame.add_child(piece)
	var holder := Control.new()
	holder.name = String(ROWS)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)
	for index: int in MAX_ROWS:
		var row := Control.new()
		row.name = "Row%d" % index
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.position.y = index * ROW_HEIGHT
		holder.add_child(row)
		for icon_name: String in ICONS:
			var icon: TextureRect = _make_piece(layout, icon_name)
			icon.name = icon_name
			icon.position = LEADER_AT if icon_name.begins_with("boss") else MEMBER_AT
			row.add_child(icon)
		var member_name := UiText.new()
		member_name.name = "Name"
		member_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
		member_name.font = Assets.ui_font(FONT_SIZE)
		member_name.font_size = FONT_SIZE
		member_name.position = NAME_AT
		row.add_child(member_name)
		var bar: TextureRect = _make_piece(layout, "GaugeBar/bar")
		bar.name = "Bar"
		row.add_child(bar)
		var fill: TextureRect = _make_piece(layout, "GaugeBar/gauge")
		fill.name = "Fill"
		fill.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		fill.stretch_mode = TextureRect.STRETCH_SCALE
		row.add_child(fill)
		var graduation: TextureRect = _make_piece(layout, "GaugeBar/graduation")
		graduation.name = "Graduation"
		row.add_child(graduation)


## Canvas [param path] at its own size, placed without its origin.
static func _make_piece(layout: UiLayoutData, path: String) -> TextureRect:
	var piece := TextureRect.new()
	piece.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var canvas: SpriteData = layout.get_canvas(path)
	if canvas != null:
		piece.texture = canvas.texture
		piece.size = canvas.texture.get_size()
	return piece


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_resize()


## Shows [param new_rows] (see [member rows]); the window keeps its top.
func set_rows(new_rows: Array[Dictionary]) -> void:
	rows = new_rows
	_resize()


## The fill of a member's gauge: [param hp] of [param max_hp] for the character itself, through the HP percent for
## the others (social.md formulas; ui-windows.md 55).
static func get_fill(hp: int, max_hp: int, own: bool) -> int:
	if max_hp <= 0:
		return 0
	if own:
		@warning_ignore("integer_division")
		return FILL_WIDTH * clampi(hp, 0, max_hp) / max_hp
	@warning_ignore("integer_division")
	var percent: int = 100 * clampi(hp, 0, max_hp) / max_hp
	@warning_ignore("integer_division")
	return FILL_WIDTH * percent / 100


func _resize() -> void:
	var font: Font = Assets.ui_font(FONT_SIZE)
	if font == null or not has_node(ROWS):
		return
	var widest: float = 0.0
	for row: Dictionary in rows:
		widest = maxf(widest, font.get_string_size(str(row["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x)
	var shown: int = mini(rows.size(), MAX_ROWS)
	size = Vector2(maxf(MIN_WIDTH, ceilf(widest) + NAME_MARGIN), shown * ROW_HEIGHT + ROW_GAP)
	if not _placed and get_parent() is Control:
		_placed = true
		position = (get_parent() as Control).size - DEFAULT_FROM_CORNER
	_place_frame()
	var holder: Control = get_node(ROWS)
	for index: int in MAX_ROWS:
		var row_node: Control = holder.get_child(index)
		row_node.visible = index < shown
		if row_node.visible:
			_show_row(row_node, rows[index])


func _show_row(row_node: Control, row: Dictionary) -> void:
	var icon: String = ""
	if bool(row["leader"]):
		icon = "bossOn" if bool(row["in_map"]) or bool(row["online"]) else "bossOff"
	elif bool(row["in_map"]):
		icon = "userOn"
	elif not bool(row["online"]):
		icon = "userOff"
	for icon_name: String in ICONS:
		(row_node.get_node(icon_name) as CanvasItem).visible = icon_name == icon
	var member_name: UiText = row_node.get_node(^"Name")
	member_name.text = str(row["name"])
	member_name.color = Color.BLACK if bool(row["in_map"]) else AWAY_COLOR
	var bar_at := Vector2(size.x - BAR_RIGHT, BAR_TOP)
	(row_node.get_node(^"Bar") as Control).position = bar_at
	var fill: TextureRect = row_node.get_node(^"Fill")
	fill.position = bar_at
	fill.size.x = float(row["fill"])
	fill.visible = int(row["fill"]) > 0
	(row_node.get_node(^"Graduation") as Control).position = Vector2(size.x - GRADUATION_RIGHT, GRADUATION_TOP)


## The 9-slice frame: corners at the box's corners, edges stretched between them (the right column is ne / e / se).
func _place_frame() -> void:
	var frame: Control = get_node(FRAME)
	var nw: TextureRect = frame.get_node(^"NW")
	var ne: TextureRect = frame.get_node(^"NE")
	var sw: TextureRect = frame.get_node(^"SW")
	if nw.texture == null or ne.texture == null or sw.texture == null:
		return
	var left: float = nw.texture.get_width()
	var right: float = ne.texture.get_width()
	var top: float = nw.texture.get_height()
	var bottom: float = sw.texture.get_height()
	var middle := Vector2(size.x - left - right, size.y - top - bottom)
	var rects: Dictionary[String, Rect2] = {
		"NW": Rect2(0, 0, left, top),
		"N": Rect2(left, 0, middle.x, top),
		"NE": Rect2(size.x - right, 0, right, top),
		"W": Rect2(0, top, left, middle.y),
		"C": Rect2(Vector2(left, top), middle),
		"E": Rect2(size.x - right, top, right, middle.y),
		"SW": Rect2(0, size.y - bottom, left, bottom),
		"S": Rect2(left, size.y - bottom, middle.x, bottom),
		"SE": Rect2(size.x - right, size.y - bottom, right, bottom),
	}
	for piece_name: String in rects:
		var piece: TextureRect = frame.get_node(piece_name)
		piece.position = rects[piece_name].position
		piece.size = rects[piece_name].size.max(Vector2.ZERO)
		piece.visible = rects[piece_name].size.x > 0.0 and rects[piece_name].size.y > 0.0


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		_grab = null
		if button.pressed:
			_grab = button.position
		accept_event()
	var motion := event as InputEventMouseMotion
	if motion != null and _grab != null:
		position = WindowPlacement.drag(self, motion, _grab)
		accept_event()
