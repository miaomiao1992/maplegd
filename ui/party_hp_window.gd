## The Party HP window (ui-windows.md 55; PartyHP.img): one row per party member in slot order (the character
## included), width max(150, the widest name in Arial 12 + 100), height members × (font height + 5) + 5, kept at its
## top as rows come and go. A 9-slice frame (nw / n / ne, w / c / e, sw / s / se, the right column 144 px wide).
## Per row (rowY = r × (font height + 5)):
## - the name at (22, rowY + 5), Arial 12, black for a member in the character's map, #404040 otherwise;
## - the leader's bossOn (in the map or online) / bossOff (offline) at (4, rowY + 4); others userOn (in the map) /
##   userOff (offline) at (8, rowY + 8), none for a member online elsewhere;
## - GaugeBar/bar at (W − 72, rowY + 8), filled with "gauge" columns from x W − 72 (64 px at full: the character's
##   own HP, a member in the map from its HP percent, 0 elsewhere), then "graduation" on top at (W − 75, rowY + 5).
## Canvases are drawn without their origins. Opens at (W − 174, H − 218); the whole window drags (assumed).
class_name PartyHpWindow
extends Control

const UI_NAME: String = "PartyHP"
const MIN_WIDTH: float = 150.0
const NAME_MARGIN: float = 100.0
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

## One row per member, in slot order: {"character_id", "name", "leader", "online", "in_map", "fill"}.
var rows: Array[Dictionary] = []
var _layout: UiLayoutData
var _font: Font
var _placed: bool = false
var _grab: Variant = null


func _ready() -> void:
	_layout = Assets.ui_layout(UI_NAME)
	_font = Assets.ui_font(FONT_SIZE)
	if _font == null:
		_font = ThemeDB.fallback_font
	mouse_filter = Control.MOUSE_FILTER_STOP
	_resize()


## Shows [param new_rows] (see [member rows]); the window keeps its top.
func set_rows(new_rows: Array[Dictionary]) -> void:
	rows = new_rows
	_resize()
	queue_redraw()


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


func _get_row_height() -> float:
	return _font.get_height(FONT_SIZE) + ROW_GAP if _font != null else 17.0


func _resize() -> void:
	if _font == null:
		return
	var widest: float = 0.0
	for row: Dictionary in rows:
		widest = maxf(widest, _font.get_string_size(str(row["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x)
	size = Vector2(maxf(MIN_WIDTH, ceilf(widest) + NAME_MARGIN), rows.size() * _get_row_height() + ROW_GAP)
	if not _placed and get_parent() is Control:
		_placed = true
		var screen: Vector2 = (get_parent() as Control).size
		position = screen - DEFAULT_FROM_CORNER


func _draw() -> void:
	if _layout == null:
		return
	_draw_frame()
	var row_height: float = _get_row_height()
	for index: int in rows.size():
		var row: Dictionary = rows[index]
		var top: float = index * row_height
		var icon: String = ""
		var icon_at: Vector2 = MEMBER_AT
		if bool(row["leader"]):
			icon = "bossOn" if bool(row["in_map"]) or bool(row["online"]) else "bossOff"
			icon_at = LEADER_AT
		elif bool(row["in_map"]):
			icon = "userOn"
		elif not bool(row["online"]):
			icon = "userOff"
		if not icon.is_empty():
			_draw_canvas(icon, icon_at + Vector2(0, top))
		var color: Color = Color.BLACK if bool(row["in_map"]) else AWAY_COLOR
		draw_string(_font, NAME_AT + Vector2(0, top + _font.get_ascent(FONT_SIZE)), str(row["name"]),
				HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, color)
		var bar_at := Vector2(size.x - BAR_RIGHT, top + BAR_TOP)
		_draw_canvas("GaugeBar/bar", bar_at)
		var gauge: SpriteData = _layout.get_canvas("GaugeBar/gauge")
		if gauge != null:
			for column: int in int(row["fill"]):
				draw_texture(gauge.texture, bar_at + Vector2(column, 0))
		_draw_canvas("GaugeBar/graduation", Vector2(size.x - GRADUATION_RIGHT, top + GRADUATION_TOP))


## The 9-slice frame: corners at the box's corners, edges stretched between them (the right column is ne / e / se).
func _draw_frame() -> void:
	var nw: SpriteData = _layout.get_canvas("nw")
	var ne: SpriteData = _layout.get_canvas("ne")
	var sw: SpriteData = _layout.get_canvas("sw")
	if nw == null or ne == null or sw == null:
		return
	var left: float = nw.texture.get_width()
	var right: float = ne.texture.get_width()
	var top: float = nw.texture.get_height()
	var bottom: float = sw.texture.get_height()
	var middle := Rect2(left, top, size.x - left - right, size.y - top - bottom)
	_draw_canvas("nw", Vector2.ZERO)
	_draw_stretched("n", Rect2(left, 0, middle.size.x, top))
	_draw_canvas("ne", Vector2(size.x - right, 0))
	_draw_stretched("w", Rect2(0, top, left, middle.size.y))
	_draw_stretched("c", middle)
	_draw_stretched("e", Rect2(size.x - right, top, right, middle.size.y))
	_draw_canvas("sw", Vector2(0, size.y - bottom))
	_draw_stretched("s", Rect2(left, size.y - bottom, middle.size.x, bottom))
	_draw_canvas("se", Vector2(size.x - right, size.y - bottom))


func _draw_canvas(path: String, at: Vector2) -> void:
	var canvas: SpriteData = _layout.get_canvas(path)
	if canvas != null:
		draw_texture(canvas.texture, at)


func _draw_stretched(path: String, rect: Rect2) -> void:
	var canvas: SpriteData = _layout.get_canvas(path)
	if canvas != null and rect.size.x > 0.0 and rect.size.y > 0.0:
		# The edges are 1 px strips: stretching draws what tiling would (atlas frames can't tile).
		draw_texture_rect(canvas.texture, rect, false)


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
