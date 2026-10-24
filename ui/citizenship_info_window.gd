## The citizenship window opened from Character Info (characters.md "Citizenship" 6, 11; UI/CharacterInfo.img/
## Citizenship, 343 × 211, its own window, centered): the active town on top (detail_active at (82, 31)) and the other
## one below (detail_inactive at (82, 119)). Each row: the labels TOWN / GRADE / CONTRIBUTION / HOUSE (Arial 11 white)
## centered on x 129 ("labelOffset" −52), the values (Arial 12 black) at x 181, the contribution gauge (2 px caps,
## a 1 px middle stretched, 14 tall) filled to the next grade's progress with "%.2f%%" centered on it (100.00 % at the
## top grade), the grade-up icon when the level and contribution allow a promotion, and the grade's badge
## (UI/Citizenship.img/badge/<grade − 1> drawn 2×, or the empty badge) centered on the row's badge point (measured).
## The other towns' list has its scroll bar ("entryScroll"; one town, so it stays disabled). Without any citizenship
## of the character's own the cover shows SP 6109 from (21, 140), wrapped to 301 px, each row centered in that width,
## 14 px apart (live). It opens 317 px right of Character Info, top-aligned (measured); the hide button closes it; it drags by its top 20 px (assumed).
class_name CitizenshipInfoWindow
extends Control

signal close_requested

const UI_NAME: String = "CharacterInfo"
const ROOT: String = "Citizenship/"
const BADGES_UI: String = "Citizenship"
const FONT_SIZE: int = 12
const LABEL_SIZE: int = 11
const LABELS: Array[String] = ["TOWN", "GRADE", "CONTRIBUTION", "HOUSE"]
const VALUE_KEYS: Array[String] = ["townName", "gradeName", "contribute", "homeName"]
const NO_HOUSE: String = "-"
const EMPTY_TEXT: String = "You can obtain Citizenship by visiting the Town Clerk of a specific town once you reach Level 12 or higher."
const PROGRESS: String = "%.2f%%"
const DRAG_HEIGHT: float = 20.0
const EMPTY_LINE_PITCH: float = 14.0
const BADGE_SCALE: float = 2.0

## Per town (1, 2): {"state", "grade", "contribution"}, and the character's level (the grade-up icon).
var records: Dictionary = {}
var level: int = 0
var _layout: UiLayoutData
var _layer: Control
var _grab: Variant = null
var _icon_ms: float = 0.0
var _scroll: UiScrollBar


static func create() -> CitizenshipInfoWindow:
	return CitizenshipInfoWindow.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_layout = Assets.ui_layout(UI_NAME)
	if _layout == null:
		return
	var background: TextureRect = UiSceneBuilder.make_canvas(_layout, ROOT + "backgrnd")
	add_child(background)
	size = background.size
	for detail: String in ["detail_active", "detail_inactive"]:
		add_child(_place_canvas(ROOT + detail))
	_layer = Control.new()
	_layer.size = size
	_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.draw.connect(_draw_rows)
	add_child(_layer)
	_scroll = UiScrollBar.new()
	_scroll.pieces = str(_layout.get_value(ROOT + "scroll:entryScroll/path", "UI/Basic.img/VScr4")).get_file()
	_scroll.position = Vector2(_layout.get_vector(ROOT + "scroll:entryScroll/lt"))
	_scroll.size = Vector2(15, int(_layout.get_value(ROOT + "scroll:entryScroll/length", 80)))
	add_child(_scroll)
	_scroll.set_range(1, 1, 0)
	_scroll.visible = _is_joined()
	var hide_button: TextureButton = UiSceneBuilder.make_button(_layout, ROOT + "button:hide")
	Hud.add_button_sounds(hide_button)
	hide_button.pressed.connect(func() -> void: close_requested.emit())
	add_child(hide_button)


func set_records(new_records: Dictionary, new_level: int) -> void:
	records = new_records
	level = new_level
	if _layer != null:
		_layer.queue_redraw()
		_scroll.visible = _is_joined()


func _process(delta: float) -> void:
	_icon_ms += delta * 1000.0
	if _layer != null:
		_layer.queue_redraw()


func _place_canvas(path: String) -> TextureRect:
	var rect: TextureRect = UiSceneBuilder.make_canvas(_layout, path)
	var canvas: SpriteData = _layout.get_canvas(path)
	if canvas != null:
		rect.position = -Vector2(canvas.origin)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


## The towns in row order: the active one first (else the first joined), then the other.
func _get_order() -> Array[int]:
	var first: int = Citizenship.HENESYS
	for town: int in Citizenship.TOWNS:
		if int((records.get(town, {}) as Dictionary).get("state", 0)) == Citizenship.ACTIVE:
			first = town
	return [first, Citizenship.KERNING if first == Citizenship.HENESYS else Citizenship.HENESYS]


func _draw_rows() -> void:
	var font: Font = Assets.ui_font(FONT_SIZE)
	if font == null:
		return
	if not _is_joined():
		_draw_empty(font)
		return
	var order: Array[int] = _get_order()
	for row: int in 2:
		_draw_row(font, "active/" if row == 0 else "inactive/", "contribute_active" if row == 0 else "contribute_inactive",
				order[row], records.get(order[row], {}))


func _is_joined() -> bool:
	return Citizenship.TOWNS.any(func(town: int) -> bool:
		return int((records.get(town, {}) as Dictionary).get("state", 0)) != Citizenship.NEVER)


func _draw_row(font: Font, group: String, gauge: String, town: int, record: Dictionary) -> void:
	var ascent: float = font.get_ascent(FONT_SIZE)
	var label_font: Font = Assets.ui_font(LABEL_SIZE)
	if label_font == null:
		label_font = font
	var grade: int = int(record.get("grade", 0))
	var state: int = int(record.get("state", 0))
	var label_offset: float = float(_layout.get_value(ROOT + "labelOffset", -52))
	var values: Array[String] = [Citizenship.TOWN_NAMES.get(town, ""),
		Citizenship.get_grade_name(grade) if state != Citizenship.NEVER else Citizenship.NO_GRADE, "", NO_HOUSE]
	for index: int in LABELS.size():
		var at := Vector2(_layout.get_vector(ROOT + group + "vector:" + VALUE_KEYS[index]))
		var width: float = label_font.get_string_size(LABELS[index], HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_SIZE).x
		_layer.draw_string(label_font, Vector2(floorf(at.x + label_offset - width / 2.0),
				at.y + label_font.get_ascent(LABEL_SIZE)), LABELS[index], HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_SIZE,
				Color.WHITE)
		if not values[index].is_empty():
			_layer.draw_string(font, at + Vector2(0, ascent), values[index], HORIZONTAL_ALIGNMENT_LEFT, -1,
					FONT_SIZE, Color.BLACK)
	var progress: float = Citizenship.get_progress(grade, int(record.get("contribution", 0))) \
			if state != Citizenship.NEVER else 0.0
	_draw_gauge(gauge, progress)
	var text: String = PROGRESS % progress
	var center := Vector2(_layout.get_vector(ROOT + group + "vector:contribText"))
	var text_width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	_layer.draw_string(font, Vector2(floorf(center.x - text_width / 2.0), center.y + ascent), text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color.BLACK)
	if state != Citizenship.NEVER and Citizenship.can_promote(grade, level, int(record.get("contribution", 0))):
		var icon: SpriteAnimationData = _layout.get_animation(ROOT + "gradeUpIcon")
		if icon != null and not icon.frames.is_empty():
			var frame: SpriteData = icon.frames[int(_icon_ms / maxf(icon.frames[0].delay, 1.0)) % icon.frames.size()]
			_layer.draw_texture(frame.texture, Vector2(_layout.get_vector(ROOT + group + "vector:gradeUpIcon"))
					- Vector2(frame.origin))
	_draw_badge(group, grade if state != Citizenship.NEVER else 0)


## The gauge's fill: [param progress] % of its width, from its left cap.
func _draw_gauge(gauge: String, progress: float) -> void:
	var lt := Vector2(_layout.get_vector(ROOT + "gaugeBar:%s/lt" % gauge))
	var rb := Vector2(_layout.get_vector(ROOT + "gaugeBar:%s/rb" % gauge))
	var fill: float = floorf((rb.x - lt.x) * progress / 100.0)
	var left: SpriteData = _layout.get_canvas(ROOT + "gaugeBar:%s/0" % gauge)
	var middle: SpriteData = _layout.get_canvas(ROOT + "gaugeBar:%s/1" % gauge)
	var right: SpriteData = _layout.get_canvas(ROOT + "gaugeBar:%s/2" % gauge)
	if fill <= 0.0 or left == null or middle == null or right == null:
		return
	var cap: float = left.texture.get_width() + right.texture.get_width()
	if fill < cap:
		return
	_layer.draw_texture(left.texture, lt)
	_layer.draw_texture_rect(middle.texture, Rect2(lt + Vector2(left.texture.get_width(), 0),
			Vector2(fill - cap, middle.texture.get_height())), false)
	_layer.draw_texture(right.texture, lt + Vector2(fill - right.texture.get_width(), 0))


func _draw_badge(group: String, grade: int) -> void:
	var center := Vector2(_layout.get_vector(ROOT + group + "vector:badge"))
	var badge: SpriteData = null
	if grade >= 1:
		var badges: UiLayoutData = Assets.ui_layout(BADGES_UI)
		badge = badges.get_canvas("badge/%d" % (grade - 1)) if badges != null else null
	if badge == null:
		var empty: SpriteData = _layout.get_canvas(ROOT + group + "emptyBadge")
		if empty != null:
			_layer.draw_texture(empty.texture, -Vector2(empty.origin))
		return
	var badge_size: Vector2 = badge.texture.get_size() * BADGE_SCALE
	_layer.draw_texture_rect(badge.texture, Rect2((center - badge_size / 2.0).floor(), badge_size), false)


func _draw_empty(font: Font) -> void:
	var cover: SpriteData = _layout.get_canvas(ROOT + "emptyCover")
	if cover != null:
		_layer.draw_texture(cover.texture, -Vector2(cover.origin))
	var at := Vector2(_layout.get_vector(ROOT + "vector:emptyCoverText"))
	var width: float = float(_layout.get_value(ROOT + "emptyTextWidth", 301))
	var rows: PackedStringArray = []
	var line: String = ""
	for word: String in EMPTY_TEXT.split(" "):
		var candidate: String = word if line.is_empty() else line + " " + word
		if font.get_string_size(candidate, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x > width and not line.is_empty():
			rows.append(line)
			line = word
		else:
			line = candidate
	rows.append(line)
	# Each row centered in the text width (its left + (width − row) / 2, rounded down, never left of it), 14 px apart;
	# a wrapped row keeps its trailing space in the measure (live: the first row starts at the left edge).
	for row: int in rows.size():
		var measured: String = rows[row] + (" " if row < rows.size() - 1 else "")
		var row_width: float = font.get_string_size(measured, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
		_layer.draw_string(font, Vector2(at.x + maxf(floorf((width - row_width) / 2.0), 0.0),
				at.y + EMPTY_LINE_PITCH * row + font.get_ascent(FONT_SIZE)), rows[row], HORIZONTAL_ALIGNMENT_LEFT, -1,
				FONT_SIZE, Color.BLACK)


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
