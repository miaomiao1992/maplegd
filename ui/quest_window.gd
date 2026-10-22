## The quest list window (decomp/spec/ui-drawing.md "Quest window", quests.md "Quest window"; UI/Quest.img/Quest/list):
## 246 × 397, four tabs (Available, In Progress, Completed, Recommended) at x 6 / 78 / 150 / 222, y 24 (the others 1 px
## lower), up to 14 rows every 21 px from y 53 with the VScr4 scroll bar at (225, 50), 314 tall. Each tab lists its
## quests grouped by area (QuestCategory: Event, Job, Content, then the rest), each area a header "%s (%d)" (Arial
## 12 white on the group's color, a +/- button to collapse it) over its quests (Arial 11 #333333, the selected row
## white on #336699). Areas follow the group order, then the area list; quests within one by lvmin descending, then
## id (completion time first in Completed). An empty tab shows its "notice". BtDetail (or double-clicking a row)
## opens the selected quest's details. Drags by its top 20 px (assumed).
class_name QuestWindow
extends Control

## The player wants quest [param quest_id]'s details.
signal detail_requested(quest_id: int)

enum Tab { AVAILABLE = 0, IN_PROGRESS = 1, COMPLETED = 2, RECOMMENDED = 3 }

const UI_NAME: String = "Quest"
const ROOT: String = "Quest/list"
const ROWS: int = 14
const ROW_PITCH: int = 21
const ROW_TOP: int = 53
const SCROLL_AT := Vector2(225, 50)
const SCROLL_LENGTH: int = 314
const SCROLL_PIECES: String = "VScr4"
const TAB_X: Array[int] = [6, 78, 150, 222]
const TAB_TOP: int = 24
const TAB_SIZE := Vector2(72, 20)
const HEADER_FILL_AT := Vector2(10, 54)
const HEADER_FILL_SIZE := Vector2(211, 18)
const HEADER_TEXT_AT := Vector2(27, 55)
const HEADER_BUTTON_AT := Vector2(13, 57)
const ICON_AT := Vector2(11, 55)
const SELECT_COLOR := Color8(0x33, 0x66, 0x99)
const SELECT_AT := Vector2(27, 53)
const SELECT_WIDTH: float = 194.0
const NAME_AT := Vector2(30, 55)
const NAME_WIDTH: float = 196.0
const NAME_COLOR := Color8(0x33, 0x33, 0x33)
const PREFIX_COLOR := Color8(0xFF, 0x20, 0x20)
const HEADER_FORMAT: String = "%s (%d)"
const DRAG_HEIGHT: float = 20.0
const DOUBLE_CLICK_MS: int = 500
## The Recommended tab lists only quests 1200–1399 (none live).
const RECOMMENDED_FROM: int = 1200
const RECOMMENDED_TO: int = 1399

var quests: ClientQuests
var layout: UiLayoutData

var _tab: int = Tab.AVAILABLE
## The rows shown: [kind ("header" / "quest"), area or quest id].
var _rows: Array = []
var _collapsed: Dictionary[int, bool] = {}
var _selected: int = 0
var _placed: bool = false
var _dragging: bool = false
var _drag_offset := Vector2.ZERO
var _last_click_ms: int = -DOUBLE_CLICK_MS
var _last_click_row: int = -1
var _scroll: UiScrollBar


static func create(client_quests: ClientQuests) -> QuestWindow:
	var window := QuestWindow.new()
	window.quests = client_quests
	window.layout = Assets.ui_layout(UI_NAME)
	var background: SpriteData = window.layout.get_canvas(ROOT + "/backgrnd") if window.layout != null else null
	window.size = background.texture.get_size() if background != null else Vector2(246, 397)
	return window


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_scroll = UiScrollBar.new()
	_scroll.pieces = SCROLL_PIECES
	_scroll.position = SCROLL_AT
	_scroll.size = Vector2(15, SCROLL_LENGTH)
	_scroll.scrolled.connect(func(_first: int) -> void: queue_redraw())
	add_child(_scroll)
	var detail: TextureButton = UiSceneBuilder.make_state_button(layout, ROOT + "/BtDetail")
	detail.position = -Vector2(layout.get_animation(ROOT + "/BtDetail/normal").frames[0].origin)
	detail.pressed.connect(_open_selected)
	add_child(detail)
	visibility_changed.connect(_place_first_time)
	refresh()


func _place_first_time() -> void:
	var parent := get_parent() as Control
	if _placed or not visible or parent == null:
		return
	_placed = true
	position = ((parent.size - size) / 2.0).floor()


## Rebuilds the chosen tab's rows from the quest records.
func refresh() -> void:
	if quests == null or not is_node_ready():
		return
	_rows.clear()
	var by_area: Dictionary = {}
	for quest_id: int in _get_tab_quests():
		var quest: QuestData = Assets.quest(quest_id)
		var area: int = int(quest.info.get("area", 0))
		if not by_area.has(area):
			by_area[area] = []
		(by_area[area] as Array).append(quest_id)
	for area: int in _ordered_areas(by_area.keys()):
		var ids: Array = by_area[area]
		ids.sort_custom(_compare_quests)
		_rows.append(["header", area, ids.size()])
		if not _collapsed.get(area, false):
			for quest_id: int in ids:
				_rows.append(["quest", quest_id])
	_selected = clampi(_selected, 0, maxi(_rows.size() - 1, 0))
	_scroll.set_range(_rows.size(), ROWS, mini(_scroll.first, maxi(_rows.size() - ROWS, 0)))
	queue_redraw()


## The quests the chosen tab lists.
func _get_tab_quests() -> Array:
	var found: Array = []
	var index: QuestIndexData = Assets.quest_index()
	if index == null:
		return found
	var records: QuestRecords = quests.records
	for quest_id: int in index.quest_ids:
		var recommended: bool = quest_id >= RECOMMENDED_FROM and quest_id <= RECOMMENDED_TO
		match _tab:
			Tab.RECOMMENDED:
				if recommended:
					found.append(quest_id)
			Tab.IN_PROGRESS:
				if not recommended and records.get_state(quest_id) == QuestRecords.State.STARTED:
					found.append(quest_id)
			Tab.COMPLETED:
				if not recommended and records.get_state(quest_id) == QuestRecords.State.COMPLETED:
					found.append(quest_id)
			Tab.AVAILABLE:
				var quest: QuestData = Assets.quest(quest_id)
				# Listed when an NPC starts it or the player does (quests.md "Quest window" 4).
				var listed: bool = quest.start_check.has("npc") or int(quest.info.get("selfStart", 0)) != 0
				if not recommended and listed and records.get_state(quest_id) == QuestRecords.State.NOT_STARTED \
						and QuestChecks.check_start(quest, quests.context, QuestChecks.ANY_NPC) == QuestChecks.OK:
					found.append(quest_id)
	return found


## Within an area: completion time first (Completed tab), then Check/0 lvmin descending, then id.
func _compare_quests(a: int, b: int) -> bool:
	if _tab == Tab.COMPLETED:
		var time_a: int = quests.records.completed.get(a, 0)
		var time_b: int = quests.records.completed.get(b, 0)
		if time_a != time_b:
			return time_a < time_b
	var level_a: int = int(Assets.quest(a).start_check.get("lvmin", 0))
	var level_b: int = int(Assets.quest(b).start_check.get("lvmin", 0))
	return level_a > level_b if level_a != level_b else a < b


## [param areas] in QuestCategory order: the groups by "sort" (then id), each group's own area list, then the other
## areas by title.
static func _ordered_areas(areas: Array) -> Array:
	var categories: Dictionary = Assets.quest_index().categories
	var groups: Dictionary = categories.get("group", {})
	var group_keys: Array = groups.keys()
	group_keys.sort_custom(func(a: Variant, b: Variant) -> bool:
		var sort_a: int = int(groups[a].get("sort", 0))
		var sort_b: int = int(groups[b].get("sort", 0))
		return sort_a < sort_b if sort_a != sort_b else int(str(a)) < int(str(b)))
	var ordered: Array = []
	for key: Variant in group_keys:
		var subs: Dictionary = groups[key].get("sub", {})
		var listed: Array = subs.keys()
		listed.sort_custom(func(a: Variant, b: Variant) -> bool: return int(str(a)) < int(str(b)))
		if listed.is_empty():
			# The catch-all group ("Normal"): every area not in another group, by title.
			var rest: Array = areas.filter(func(area: int) -> bool: return area not in ordered and not _is_grouped(area))
			rest.sort_custom(func(a: int, b: int) -> bool: return get_area_title(a) < get_area_title(b))
			ordered.append_array(rest)
			continue
		for sub: Variant in listed:
			var area: int = int(subs[sub])
			if area in areas and area not in ordered:
				ordered.append(area)
	for area: int in areas:
		if area not in ordered:
			ordered.append(area)
	return ordered


static func _is_grouped(area: int) -> bool:
	for group: Variant in Assets.quest_index().categories.get("group", {}).values():
		if area in (group as Dictionary).get("sub", {}).values():
			return true
	return false


## The title of quest area [param area] (QuestCategory's numbered entries).
static func get_area_title(area: int) -> String:
	var categories: Dictionary = Assets.quest_index().categories
	for key: Variant in categories:
		var entry: Variant = categories[key]
		if str(key).is_valid_int() and entry is Dictionary and int(entry.get("category", -1)) == area:
			return str(entry.get("title", ""))
	return str(area)


## The header fill of [param area]'s group ("tag" color, ARGB as a signed 32-bit number).
static func get_area_color(area: int) -> Color:
	var groups: Dictionary = Assets.quest_index().categories.get("group", {})
	var chosen: Dictionary = groups.get("99", {})
	for group: Variant in groups.values():
		if area in (group as Dictionary).get("sub", {}).values():
			chosen = group
	var argb: int = int(chosen.get("color", {}).get("tag", -1)) & 0xFFFFFFFF
	return Color8((argb >> 16) & 0xFF, (argb >> 8) & 0xFF, argb & 0xFF, (argb >> 24) & 0xFF)


func _draw() -> void:
	if layout == null:
		return
	_draw_piece(ROOT + "/backgrnd")
	for tab: int in TAB_X.size():
		_draw_piece("%s/Tab/%s/%d" % [ROOT, "enabled" if tab == _tab else "disabled", tab])
	if _rows.is_empty():
		_draw_piece("%s/notice%d" % [ROOT, _tab])
		return
	var header_font: Font = Assets.ui_font(12)
	var font: Font = Assets.ui_font(11)
	var shift: float = 15.0 if _tab == Tab.IN_PROGRESS else 0.0
	for row: int in ROWS:
		var index: int = _scroll.first + row
		if index >= _rows.size():
			break
		var entry: Array = _rows[index]
		var dy: float = ROW_PITCH * row
		if entry[0] == "header":
			var area: int = entry[1]
			draw_rect(Rect2(HEADER_FILL_AT + Vector2(0, dy), HEADER_FILL_SIZE), get_area_color(area))
			var button: String = "BtMax" if _collapsed.get(area, false) else "BtMin"
			var basic: UiLayoutData = Assets.ui_layout("Basic")
			var animation: SpriteAnimationData = basic.get_animation(button + "/normal") if basic != null else null
			if animation != null and not animation.frames.is_empty():
				draw_texture(animation.frames[0].texture, HEADER_BUTTON_AT + Vector2(0, dy))
			_draw_text(header_font, 12, HEADER_FORMAT % [get_area_title(area), entry[2]], HEADER_TEXT_AT + Vector2(0, dy),
					Color.WHITE)
			continue
		var quest: QuestData = Assets.quest(entry[1])
		var selected: bool = index == _selected
		if selected:
			draw_rect(Rect2(SELECT_AT + Vector2(shift, dy), Vector2(SELECT_WIDTH - shift, 18)), SELECT_COLOR)
		_draw_state_icon(entry[1], ICON_AT + Vector2(shift, dy))
		var x: float = NAME_AT.x + shift
		var prefix: String = str(quest.info.get("type", ""))
		if not prefix.is_empty() and font != null:
			_draw_text(font, 11, prefix, Vector2(x, NAME_AT.y + dy), PREFIX_COLOR)
			x += font.get_string_size(prefix, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 3
		var room: float = NAME_WIDTH - (x - NAME_AT.x) - shift
		_draw_text(font, 11, _cut(font, quest.quest_name, room), Vector2(x, NAME_AT.y + dy),
				Color.WHITE if selected else NAME_COLOR)


## The row's state icon (provisional: available icon0, in progress icon2, completable icon3, completed icon1).
func _draw_state_icon(quest_id: int, at: Vector2) -> void:
	var path: String = ROOT.get_base_dir() + "/icon/icon0"
	match quests.records.get_state(quest_id):
		QuestRecords.State.STARTED:
			var done: bool = QuestChecks.check_complete(Assets.quest(quest_id), quests.context,
					QuestChecks.ANY_NPC) == QuestChecks.OK
			path = ROOT.get_base_dir() + ("/icon/icon3/0" if done else "/icon/icon2/0")
		QuestRecords.State.COMPLETED:
			path = ROOT.get_base_dir() + "/icon/icon1"
	var piece: SpriteData = layout.get_canvas(path)
	if piece != null:
		draw_texture(piece.texture, at)


func _draw_piece(path: String) -> void:
	var piece: SpriteData = layout.get_canvas(path)
	if piece != null:
		draw_texture(piece.texture, -Vector2(piece.origin))


func _draw_text(font: Font, font_size: int, text: String, at: Vector2, color: Color) -> void:
	if font != null:
		draw_string(font, at + Vector2(0, font.get_ascent(font_size)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size,
				color)


static func _cut(font: Font, text: String, width: float) -> String:
	if font == null or font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x <= width:
		return text
	var shown: String = text
	while shown.length() > 1 and font.get_string_size(shown + "...", HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x > width:
		shown = shown.left(-1)
	return shown + "..."


func _gui_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null and _dragging:
		position = (position + motion.position - _drag_offset).round()
		return
	var click := event as InputEventMouseButton
	if click == null:
		return
	if click.button_index == MOUSE_BUTTON_LEFT and not click.pressed:
		_dragging = false
		return
	if not click.pressed:
		return
	if click.button_index == MOUSE_BUTTON_WHEEL_UP or click.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		var step: int = -1 if click.button_index == MOUSE_BUTTON_WHEEL_UP else 1
		_scroll.set_range(_scroll.total, _scroll.page, clampi(_scroll.first + step, 0, _scroll.get_last_first()))
		queue_redraw()
		accept_event()
		return
	if click.button_index != MOUSE_BUTTON_LEFT:
		return
	accept_event()
	for tab: int in TAB_X.size():
		if Rect2(Vector2(TAB_X[tab], TAB_TOP), TAB_SIZE).has_point(click.position):
			if tab != _tab:
				_tab = tab
				_selected = 0
				_scroll.set_range(0, ROWS, 0)
				refresh()
			return
	if click.position.y < DRAG_HEIGHT:
		_dragging = true
		_drag_offset = click.position
		return
	var row: int = int(floorf((click.position.y - ROW_TOP) / ROW_PITCH))
	if row < 0 or row >= ROWS or click.position.x < 10 or click.position.x > 221:
		return
	var index: int = _scroll.first + row
	if index >= _rows.size():
		return
	var entry: Array = _rows[index]
	if entry[0] == "header":
		_collapsed[entry[1]] = not _collapsed.get(entry[1], false)
		refresh()
		return
	_selected = index
	var now: int = Time.get_ticks_msec()
	if index == _last_click_row and now - _last_click_ms < DOUBLE_CLICK_MS:
		_last_click_row = -1
		_open_selected()
	else:
		_last_click_row = index
		_last_click_ms = now
	queue_redraw()


func _open_selected() -> void:
	if _selected >= 0 and _selected < _rows.size() and _rows[_selected][0] == "quest":
		detail_requested.emit(int(_rows[_selected][1]))
