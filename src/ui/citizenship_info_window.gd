## The citizenship window opened from Character Info (characters.md "Citizenship" 6, 11; UI/CharacterInfo.img/
## Citizenship, 343 × 211, its own window, centered): the active town on top (detail_active at (82, 31)) and the other
## one below (detail_inactive at (82, 119)). Each row: the labels TOWN / GRADE / CONTRIBUTION / HOUSE (Arial 11 white)
## centered on x 129 ("labelOffset" −52), the values (Arial 12 black) at x 181 (HOUSE: the character's home name in
## that town, "-" without one; v2.0.0), the contribution gauge (2 px caps,
## a 1 px middle stretched, 14 tall) filled to the next grade's progress with "%.2f%%" centered on it (100.00 % at the
## top grade), the grade-up icon when the level and contribution allow a promotion, and the grade's badge
## (UI/Citizenship.img/badge/<grade − 1> drawn 2×, or the empty badge) centered on the row's badge point (measured).
## The other towns' list has its scroll bar ("entryScroll"; one town, so it stays disabled). Without any citizenship
## of the character's own the cover shows SP 6109 from (21, 140), wrapped to 301 px, each row centered in that width,
## 14 px apart (live). It opens 317 px right of Character Info, top-aligned (measured); the hide button closes it; it
## drags by its top 20 px (assumed). Its scene (res://ui/<client>/CitizenshipInfoWindow.tscn, made by
## [method build_extras]) holds the art, the empty cover with its text, both rows (labels, values, gauge, percent,
## grade-up icon, badges), the scroll bar and the hide button.
class_name CitizenshipInfoWindow
extends MapleWindow

signal close_requested

const UI_NAME: String = "CharacterInfo"
const SCENE_NAME: String = "CitizenshipInfoWindow"
const ROOT: String = "Citizenship/"
const BADGES_UI: String = "Citizenship"
const FONT_SIZE: int = 12
const LABEL_SIZE: int = 11
const LABELS: Array[String] = ["TOWN", "GRADE", "CONTRIBUTION", "HOUSE"]
const VALUE_KEYS: Array[String] = ["townName", "gradeName", "contribute", "homeName"]
const ROW_GROUPS: Array[String] = ["active/", "inactive/"]
const GAUGE_TIP: String = "%s / %s"
## SP 6118, 6117 and 6116 (v2.0.0): the gauge's hover text at the top grade and with the contribution met.
const GAUGE_TIP_MAX: String = "Maximum Citizen Grade reached."
const GAUGE_TIP_LEVEL: String = (
	"Citizenship Grade can be raised by one Grade by visiting the Town Clerk at Lv. %d or higher."
)
const GAUGE_TIP_READY: String = "Citizenship Grade can be raised by one Grade by visiting the Town Clerk."
const GAUGE_TIP_OFFSET := Vector2(24, 0)
const ROW_GAUGES: Array[String] = ["contribute_active", "contribute_inactive"]
const NO_HOUSE: String = "-"
const EMPTY_TEXT: String = (
	"You can obtain Citizenship by visiting the Town Clerk of a specific town once you reach Level 12 or higher."
)
const PROGRESS: String = "%.2f%%"
const DRAG_HEIGHT: float = 20.0
const EMPTY_LINE_PITCH: float = 14.0
const BADGE_SCALE: float = 2.0
const CONTENT: NodePath = ^"Content"
const EMPTY: NodePath = ^"Content/Empty"
const SCROLL: NodePath = ^"Scroll"
const HIDE: NodePath = ^"Hide"

## Per town (1, 2): {"state", "grade", "contribution", "home_name"}, and the character's level (the grade-up icon).
var records: Dictionary = { }
var level: int = 0
var _layout: UiLayoutData
var _gauge_tip: TextToolTip
var _icon_ms: float = 0.0
var _scroll: UiScrollBar


func _init() -> void:
	drag_height = DRAG_HEIGHT


static func create() -> CitizenshipInfoWindow:
	var window := UiSceneBuilder.instantiate(SCENE_NAME) as CitizenshipInfoWindow
	if window != null:
		return window
	window = CitizenshipInfoWindow.new()
	window.build_extras()
	return window


## Adds the window's nodes (saved with its scene): the background and details, the empty cover and its text, the
## two town rows, the scroll bar and the hide button.
func build_extras() -> void:
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	if layout == null:
		return
	var background: TextureRect = UiSceneBuilder.make_canvas(layout, ROOT + "backgrnd")
	background.name = "Background"
	add_child(background)
	size = background.size
	add_child(_make_placed_canvas(layout, ROOT + "detail_active", "DetailActive"))
	add_child(_make_placed_canvas(layout, ROOT + "detail_inactive", "DetailInactive"))
	var content := Control.new()
	content.name = String(CONTENT)
	content.size = size
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(content)
	content.add_child(_make_empty_page(layout))
	for row: int in ROW_GROUPS.size():
		content.add_child(_make_row(layout, row))
	var scroll := UiScrollBar.new()
	scroll.name = String(SCROLL)
	scroll.pieces = str(layout.get_value(ROOT + "scroll:entryScroll/path", "UI/Basic.img/VScr4")).get_file()
	scroll.position = Vector2(layout.get_vector(ROOT + "scroll:entryScroll/lt"))
	scroll.size = Vector2(15, int(layout.get_value(ROOT + "scroll:entryScroll/length", 80)))
	add_child(scroll)
	var hide_button: TextureButton = UiSceneBuilder.make_button(layout, ROOT + "button:hide")
	hide_button.name = String(HIDE)
	add_child(hide_button)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_exited.connect(_update_gauge_tip.bind(Vector2(-1, -1)))
	_layout = Assets.ui_layout(UI_NAME)
	if _layout == null:
		return
	_scroll = get_node(SCROLL)
	_scroll.set_range(1, 1, 0)
	var hide_button: TextureButton = get_node(HIDE)
	hide_button.pressed.connect(
		func() -> void:
			close_requested.emit(),
	)
	_update_rows()


func set_records(new_records: Dictionary, new_level: int) -> void:
	records = new_records
	level = new_level
	if _layout != null:
		_update_rows()


func _process(delta: float) -> void:
	_icon_ms += delta * 1000.0
	if _layout != null and _is_joined():
		for row: int in ROW_GROUPS.size():
			_update_grade_up_frame(row)


static func _make_placed_canvas(layout: UiLayoutData, path: String, node_name: String) -> TextureRect:
	var rect: TextureRect = UiSceneBuilder.make_canvas(layout, path)
	rect.name = node_name
	var canvas: SpriteData = layout.get_canvas(path)
	if canvas != null:
		rect.position = -Vector2(canvas.origin)
	return rect


static func _make_text(text_name: String, font_size: int, color: Color, at: Vector2, text: String = "") -> UiText:
	var line := UiText.new()
	line.name = text_name
	line.font = Assets.ui_font(font_size)
	line.font_size = font_size
	line.color = color
	line.position = at
	line.text = text
	return line


## The cover and SP 6109 wrapped to the text width: each row centered in it (its left + (width − row) / 2, rounded
## down, never left of it), 14 px apart; a wrapped row keeps its trailing space in the measure (live: the first row
## starts at the left edge).
static func _make_empty_page(layout: UiLayoutData) -> Control:
	var page := Control.new()
	page.name = "Empty"
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(_make_placed_canvas(layout, ROOT + "emptyCover", "Cover"))
	var font: Font = Assets.ui_font(FONT_SIZE)
	if font == null:
		return page
	var at := Vector2(layout.get_vector(ROOT + "vector:emptyCoverText"))
	var width: float = float(layout.get_value(ROOT + "emptyTextWidth", 301))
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
	for row: int in rows.size():
		var measured: String = rows[row] + (" " if row < rows.size() - 1 else "")
		var row_width: float = font.get_string_size(measured, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
		page.add_child(
			_make_text(
				"Line%d" % row,
				FONT_SIZE,
				Color.BLACK,
				Vector2(at.x + maxf(floorf((width - row_width) / 2.0), 0.0), at.y + EMPTY_LINE_PITCH * row),
				rows[row],
			)
		)
	return page


## One town row: the labels centered on labelOffset from each value, the values, the gauge's three pieces, the
## percent, the grade-up icon and the badges (the empty one at its place, the 2× one placed when shown).
static func _make_row(layout: UiLayoutData, row: int) -> Control:
	var group: String = ROW_GROUPS[row]
	var row_node := Control.new()
	row_node.name = "Row%d" % row
	row_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var label_font: Font = Assets.ui_font(LABEL_SIZE)
	var label_offset: float = float(layout.get_value(ROOT + "labelOffset", -52))
	for index: int in LABELS.size():
		var at := Vector2(layout.get_vector(ROOT + group + "vector:" + VALUE_KEYS[index]))
		var width: float = (
			label_font.get_string_size(LABELS[index], HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_SIZE).x
			if label_font != null
			else 0.0
		)
		row_node.add_child(
			_make_text(
				"Label%d" % index,
				LABEL_SIZE,
				Color.WHITE,
				Vector2(at.x + label_offset - _half(width), at.y),
				LABELS[index],
			)
		)
		row_node.add_child(_make_text("Value%d" % index, FONT_SIZE, Color.BLACK, at))
	var gauge := Control.new()
	gauge.name = "Gauge"
	gauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gauge.position = Vector2(layout.get_vector(ROOT + "gaugeBar:%s/lt" % ROW_GAUGES[row]))
	row_node.add_child(gauge)
	for index: int in 3:
		var piece: TextureRect = UiSceneBuilder.make_canvas(layout, ROOT + "gaugeBar:%s/%d" % [ROW_GAUGES[row], index])
		piece.name = ["Left", "Middle", "Right"][index]
		gauge.add_child(piece)
	row_node.add_child(
		_make_text("Percent", FONT_SIZE, Color.BLACK, Vector2(layout.get_vector(ROOT + group + "vector:contribText")))
	)
	for node_name: String in ["GradeUp", "Badge"]:
		var rect := TextureRect.new()
		rect.name = node_name
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_SCALE
		row_node.add_child(rect)
	row_node.add_child(_make_placed_canvas(layout, ROOT + group + "emptyBadge", "EmptyBadge"))
	return row_node


## The towns in row order: the active one first (else the first joined), then the other.
func _get_order() -> Array[int]:
	var first: int = Citizenship.HENESYS
	for town: int in Citizenship.TOWNS:
		if int((records.get(town, { }) as Dictionary).get("state", 0)) == Citizenship.ACTIVE:
			first = town
	return [first, Citizenship.KERNING if first == Citizenship.HENESYS else Citizenship.HENESYS]


func _is_joined() -> bool:
	return Citizenship.TOWNS.any(
		func(town: int) -> bool:
			return int((records.get(town, { }) as Dictionary).get("state", 0)) != Citizenship.NEVER,
	)


func _get_row(row: int) -> Control:
	return get_node(CONTENT).get_node("Row%d" % row)


func _update_rows() -> void:
	var joined: bool = _is_joined()
	_scroll.visible = joined
	(get_node(EMPTY) as CanvasItem).visible = not joined
	var order: Array[int] = _get_order()
	for row: int in ROW_GROUPS.size():
		var row_node: Control = _get_row(row)
		row_node.visible = joined
		if joined:
			_update_row(row_node, row, order[row], records.get(order[row], { }))


func _update_row(row_node: Control, row: int, town: int, record: Dictionary) -> void:
	var grade: int = int(record.get("grade", 0))
	var state: int = int(record.get("state", 0))
	var values: Array[String] = [
		Citizenship.TOWN_NAMES.get(town, ""),
		Citizenship.get_grade_name(grade) if state != Citizenship.NEVER else Citizenship.NO_GRADE,
		"",
		get_house_text(record),
	]
	for index: int in values.size():
		(row_node.get_node("Value%d" % index) as UiText).text = values[index]
	var progress: float = (
		Citizenship.get_progress(grade, int(record.get("contribution", 0))) if state != Citizenship.NEVER else 0.0
	)
	_update_gauge(row_node.get_node(^"Gauge"), ROW_GAUGES[row], progress)
	var percent: UiText = row_node.get_node(^"Percent")
	percent.text = PROGRESS % progress
	var center := Vector2(_layout.get_vector(ROOT + ROW_GROUPS[row] + "vector:contribText"))
	percent.position.x = center.x - _half(
		percent.font.get_string_size(percent.text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	)
	var grade_up: TextureRect = row_node.get_node(^"GradeUp")
	grade_up.visible = (
		state != Citizenship.NEVER and Citizenship.can_promote(grade, level, int(record.get("contribution", 0)))
	)
	_update_grade_up_frame(row)
	_update_badge(row_node, ROW_GROUPS[row], grade if state != Citizenship.NEVER else 0)


## Row [param row]'s grade-up icon: its frame for the time shown, at −origin from the row's point.
func _update_grade_up_frame(row: int) -> void:
	var grade_up: TextureRect = _get_row(row).get_node(^"GradeUp")
	if not grade_up.visible:
		return
	var icon: SpriteAnimationData = _layout.get_animation(ROOT + "gradeUpIcon")
	if icon == null or icon.frames.is_empty():
		grade_up.texture = null
		return
	var frame: SpriteData = icon.frames[int(_icon_ms / maxf(icon.frames[0].delay, 1.0)) % icon.frames.size()]
	grade_up.texture = frame.texture
	grade_up.position = Vector2(_layout.get_vector(ROOT + ROW_GROUPS[row] + "vector:gradeUpIcon")) - Vector2(
		frame.origin
	)
	grade_up.size = frame.texture.get_size()


## Half of a text's [param width] as CW centers it (integer width / 2: an odd width sits 1 px right of a floor
## centering; live 12-49-49's HOUSE and "0.00%").
static func _half(width: float) -> float:
	@warning_ignore("integer_division")
	return float(int(width) / 2)


## The gauge's fill: [param progress] % of its width, from its left cap.
func _update_gauge(gauge: Control, gauge_name: String, progress: float) -> void:
	var lt := Vector2(_layout.get_vector(ROOT + "gaugeBar:%s/lt" % gauge_name))
	var rb := Vector2(_layout.get_vector(ROOT + "gaugeBar:%s/rb" % gauge_name))
	# Rounded (live: 77.14 % of 159 fills 123 px; audit CIV-8).
	var fill: float = roundf((rb.x - lt.x) * progress / 100.0)
	var left: TextureRect = gauge.get_node(^"Left")
	var middle: TextureRect = gauge.get_node(^"Middle")
	var right: TextureRect = gauge.get_node(^"Right")
	var cap: float = left.size.x + right.size.x
	gauge.visible = (
		fill > 0.0 and left.texture != null and middle.texture != null and right.texture != null and fill >= cap
	)
	middle.position.x = left.size.x
	middle.size.x = fill - cap
	right.position.x = fill - right.size.x


## The grade's badge at 2× centered on the row's badge point, or the empty badge.
func _update_badge(row_node: Control, group: String, grade: int) -> void:
	var badge: SpriteData = null
	if grade >= 1:
		var badges: UiLayoutData = Assets.ui_layout(BADGES_UI)
		badge = badges.get_canvas("badge/%d" % (grade - 1)) if badges != null else null
	var badge_rect: TextureRect = row_node.get_node(^"Badge")
	badge_rect.visible = badge != null
	(row_node.get_node(^"EmptyBadge") as CanvasItem).visible = badge == null
	if badge == null:
		return
	var center := Vector2(_layout.get_vector(ROOT + group + "vector:badge"))
	var badge_size: Vector2 = badge.texture.get_size() * BADGE_SCALE
	badge_rect.texture = badge.texture
	badge_rect.position = (center - badge_size / 2.0).floor()
	badge_rect.size = badge_size


func _gui_input(event: InputEvent) -> void:
	handle_title_drag(event)
	var motion := event as InputEventMouseMotion
	if motion != null:
		_update_gauge_tip(motion.position)


## The HOUSE value of [param record] (characters.md "Citizenship" 6, v2.0.0): its home name, "-" when empty.
static func get_house_text(record: Dictionary) -> String:
	var home_name: String = str(record.get("home_name", ""))
	return home_name if not home_name.is_empty() else NO_HOUSE


## The contribution gauge's hover text for [param record] at character level [param character_level]
## (characters.md "Citizenship" 8 "Gauge tooltip", v2.0.0), "" for none: the top grade's text; nothing when the next
## grade needs no contribution; "%s / %s" (the contribution and the next grade's requirement with thousands commas)
## below the requirement; with it met, the clerk text naming the next grade's level while the level is short, else
## the plain clerk text (the grade-up icon shows with it).
static func get_gauge_tip(record: Dictionary, character_level: int) -> String:
	if int(record.get("state", Citizenship.NEVER)) == Citizenship.NEVER:
		return ""
	var grade: int = int(record.get("grade", 0))
	if grade >= Citizenship.MAX_GRADE:
		return GAUGE_TIP_MAX
	var required: int = Citizenship.get_required_contribution(grade + 1)
	if required <= 0:
		return ""
	var contribution: int = int(record.get("contribution", 0))
	if contribution < required:
		return GAUGE_TIP % [TextFormat.group_digits(contribution), TextFormat.group_digits(required)]
	var required_level: int = Citizenship.get_required_level(grade + 1)
	return GAUGE_TIP_LEVEL % required_level if character_level < required_level else GAUGE_TIP_READY


## The contribution gauge's hover box (characters.md "Citizenship" 6; audit P56-12): [method get_gauge_tip]'s text on
## one line at the cursor + (24, 0).
func _update_gauge_tip(at: Vector2) -> void:
	var text: String = ""
	if _is_joined():
		var order: Array[int] = _get_order()
		for row: int in ROW_GROUPS.size():
			var row_node: Control = _get_row(row)
			var lt := Vector2(_layout.get_vector(ROOT + "gaugeBar:%s/lt" % ROW_GAUGES[row]))
			var rb := Vector2(_layout.get_vector(ROOT + "gaugeBar:%s/rb" % ROW_GAUGES[row]))
			var origin: Vector2 = row_node.get_global_position() - get_global_position()
			if row_node.visible and Rect2(origin + lt, rb - lt).has_point(at):
				text = get_gauge_tip(records.get(order[row], { }), level)
	if text.is_empty():
		if is_instance_valid(_gauge_tip):
			_gauge_tip.queue_free()
		_gauge_tip = null
		return
	if not is_instance_valid(_gauge_tip):
		_gauge_tip = TextToolTip.new()
		_gauge_tip.top_level = true
		add_child(_gauge_tip)
	_gauge_tip.show_name(text, get_global_mouse_position(), GAUGE_TIP_OFFSET)
