## The quest list window (decomp/spec/ui-drawing.md "Quest window" and "Quest window behavior", quests.md "Quest
## window"; UI/Quest.img/Quest/list): 246 × 397, three tabs (Available, In Progress, Completed; live CW has no
## Recommended tab) at x 6 / 78 / 150, y 24 (the others 1 px lower), up to 14 rows every 21 px from y 53 with the VScr4
## scroll bar at (225, 50), 314 tall, and Basic's BtClose at (227, 7).
## - Each tab groups its rows by area (a QuestCategory entry): a header "%s (%d)" (Arial 12 white on the group's
##   color/sub, a +/- button to collapse it) over its rows (Arial 11 #333333, the selected one white on #336699).
##   Areas follow the group order, then the group's area list (areas no group lists are Normal's, by title); rows
##   within one by lvmin descending, then id (completion time first in Completed).
## - Quests sharing a QuestInfo "parent" are one chain row named after it, standing for its current member.
## - Available lists the quests whose start check passes (the NPC aside; a level miss hides them) with a start NPC or
##   selfStart. Maple Island quests (area 1) leave Available and In Progress off the island; disableAt*Tab quests
##   leave that tab.
## - Each row's state icon: 0 startable (icon5 animated until its detail was viewed, then icon0), 1 in progress
##   (icon2), 2 completable (icon3), 3 completed (icon4), 4 timed (icon7), 5 a chain in progress (icon8).
## - A click on a row selects it and opens or refreshes the [QuestInfoWindow] at (242, 0); BtDetail closes the
##   panel and clears the selection (it never opens one).
## - An empty tab shows its notice centered in the list area. In Progress rows start with a quest-helper
##   checkbox at (11, 55 + 21i) and shift their icon and name 15 px right (live); BtDetail is grayed while no
##   detail shows.
## Opens first at (210, 210) on Available; dragged by its top 20 px (assumed). Assumed: chain members go in id order;
## a chain with no started member and none startable is In Progress (state 5) while some members are done and some
## aren't. Its scene (res://ui/<client>/QuestWindow.tscn, made by [method build_extras]) holds the background, the tabs'
## art, the notice, the scroll bar and the buttons; the rows are [constant ROWS] sets of nodes made once on its "Rows"
## layer ([QuestWindow.LineView]), filled after a change; in between only the animated icons' frames change.
class_name QuestWindow
extends MapleWindow

## The close button was pressed.
signal close_requested
## The player ticked or unticked [param quest_id]'s quest-helper checkbox.
signal helper_toggled(quest_id: int)
## The player wants to forfeit [param quest_id].
signal forfeit_requested(quest_id: int)

enum Tab {
	AVAILABLE = 0,
	IN_PROGRESS = 1,
	COMPLETED = 2,
}
## Row states (the icon).
enum RowState {
	STARTABLE = 0,
	IN_PROGRESS = 1,
	COMPLETABLE = 2,
	COMPLETED = 3,
	TIMED = 4,
	CHAIN = 5,
}


## One row: an area header or a quest (or chain) row.
class Row:
	var header: bool = false
	var area: int = 0
	var count: int = 0
	## The quest shown: a chain's current member.
	var quest_id: int = 0
	## The chain's name ("parent"), empty for a single quest.
	var chain: String = ""
	var state: RowState = RowState.STARTABLE


	## The row's identity across refreshes.
	func get_key() -> String:
		return chain if not chain.is_empty() else "#%d" % quest_id


## One visible line's nodes on the rows layer, made once and filled per refresh, in drawing order: an area header's
## fill, BtMax / BtMin art and title; a quest row's selection, checkbox, state icon, type prefix and name.
class LineView:
	var header_fill: ColorRect
	var header_button: TextureRect
	var header_text: UiText
	var selection: ColorRect
	var check: TextureRect
	var icon: TextureRect
	var prefix: UiText
	var name_text: UiText
	## The shown icon's animation (its frame follows the clock), null for a static icon or none.
	var animation: SpriteAnimationData


	## The nodes of saved line [param line] (made by [method build]).
	func _init(line: Control) -> void:
		header_fill = line.get_node(^"HeaderFill")
		header_button = line.get_node(^"HeaderButton")
		header_text = line.get_node(^"HeaderText")
		selection = line.get_node(^"Selection")
		check = line.get_node(^"Check")
		icon = line.get_node(^"Icon")
		prefix = line.get_node(^"Prefix")
		name_text = line.get_node(^"Name")


	## Adds a line's nodes to [param line], hidden, in drawing order.
	static func build(line: Control) -> void:
		UiNodeCanvas.pooled_rect(line).name = "HeaderFill"
		UiNodeCanvas.pooled_texture(line).name = "HeaderButton"
		UiNodeCanvas.pooled_text(line).name = "HeaderText"
		UiNodeCanvas.pooled_rect(line).name = "Selection"
		UiNodeCanvas.pooled_texture(line).name = "Check"
		UiNodeCanvas.pooled_texture(line).name = "Icon"
		UiNodeCanvas.pooled_text(line).name = "Prefix"
		UiNodeCanvas.pooled_text(line).name = "Name"


	## Hides every node (an empty line).
	func clear() -> void:
		for node: CanvasItem in [header_fill, header_button, header_text, selection, check, icon, prefix, name_text]:
			node.visible = false
		animation = null


const UI_NAME: String = "Quest"
const ROOT: String = "Quest/list"
const ICON_ROOT: String = "Quest/icon/"
const ROWS: int = 14
const ROW_PITCH: int = 21
const ROW_TOP: int = 53
const SCROLL_AT := Vector2(225, 50)
const SCROLL_LENGTH: int = 314
const SCROLL_PIECES: String = "VScr4"
const TAB_X: Array[int] = [6, 78, 150]
const TAB_TOP: int = 24
const TAB_SIZE := Vector2(72, 20)
const HEADER_FILL_AT := Vector2(10, 54)
const HEADER_FILL_SIZE := Vector2(211, 18)
const HEADER_TEXT_AT := Vector2(27, 55)
const HEADER_BUTTON_AT := Vector2(13, 57)
const ICON_X: int = 11
## In Progress rows start with the quest-helper checkbox; their icon and name shift right by this much.
const IN_PROGRESS_SHIFT: float = 15.0
const CHECK_BOX: String = "CheckBox/0"
const CHECK_AT := Vector2(13, 56)
const CHECK_SIZE := Vector2(12, 12)
const STATIC_ICON_Y: int = 55
const ANIMATED_ICON_Y: int = 53
## Per state: the icon and, for animated ones, how far below y 53 it sits.
const STATE_ICONS: Dictionary[RowState, String] = {
	RowState.STARTABLE: "icon5",
	RowState.IN_PROGRESS: "icon2",
	RowState.COMPLETABLE: "icon3",
	RowState.COMPLETED: "icon4",
	RowState.TIMED: "icon7",
	RowState.CHAIN: "icon8",
}
const VIEWED_ICON: String = "icon0"
const ANIMATED_DROP: Dictionary[RowState, int] = {
	RowState.STARTABLE: 2,
	RowState.COMPLETABLE: 2,
	RowState.IN_PROGRESS: 4,
	RowState.TIMED: 4,
	RowState.CHAIN: 4,
}
const SELECT_COLOR := Color8(0x33, 0x66, 0x99)
const SELECT_AT := Vector2(27, 53)
const SELECT_WIDTH: float = 194.0
const NAME_AT := Vector2(30, 55)
const NAME_WIDTH: float = 191.0
const NAME_WIDTH_IN_PROGRESS: float = 171.0
const NAME_COLOR := Color8(0x33, 0x33, 0x33)
## The rows' text size (Arial 12, matched to live; the spec's fType says 11).
const ROW_FONT_SIZE: int = 12
const PREFIX_COLOR := Color8(0xFF, 0x20, 0x20)
const HEADER_FORMAT: String = "%s (%d)"
const CLOSE_AT := Vector2(227, 7)
const INFO_AT := Vector2(242, 0)
const FIRST_POSITION := Vector2(210, 210)
const DRAG_HEIGHT: float = 20.0
## The empty tab's notice is centered in the list area (x 8, 211 wide; y 53, 314 tall).
const NOTICE_AREA := Rect2(8, 53, 211, 314)
const MAPLE_ISLAND_AREA: int = 1
## Maps below this id are Maple Island's.
const VICTORIA_FIRST_MAP: int = 10000000
## [method _completed_tabs]' flags: the Available tab, the Completed tab.
const AVAILABLE_ONLY: int = 1
const COMPLETED_ONLY: int = 2
const DISABLE_KEYS: Array[String] = ["disableAtStartTab", "disableAtPerformTab", "disableAtCompleteTab"]
const NORMAL_GROUP: String = "99"
const SCENE_NAME: String = "QuestWindow"
const NOTICE: NodePath = ^"Notice"
const ROWS_LAYER: NodePath = ^"Rows"
const SCROLL: NodePath = ^"ScrollBar"
const DETAIL: NodePath = ^"BtDetail"
const CLOSE: NodePath = ^"BtClose"

## Quests whose detail was opened this session (their "new" icon turns static).
static var _viewed: Dictionary[int, bool] = { }

var quests: ClientQuests
var layout: UiLayoutData
## Whether a quest is on the quest helper, and whether it could be added (the checkboxes).
var in_helper: Callable = func(_quest_id: int) -> bool:
	return false
var can_add_to_helper: Callable = func(_quest_id: int) -> bool:
	return false
## The text substitutions for the detail panel ([method DialogText.layout]'s context).
var text_context: Callable = func() -> Dictionary:
	return { }
var info_window: QuestInfoWindow

var _tab: int = Tab.AVAILABLE
var _rows: Array[Row] = []
var _collapsed: Dictionary[int, bool] = { }
var _selected: int = -1
## The quest whose detail was open when the list closed (0 for none): it opens again with the list.
var _kept_detail: int = 0
## The checkbox row a press began on (−1: none), toggled when the release lands on it too.
var _pressed_check: int = -1
var _scroll: UiScrollBar
var _detail: TextureButton
var _has_animated_icons: bool = false
## The visible lines' nodes, top to bottom.
var _line_views: Array[LineView] = []
## The tab strip.
var _tabs: Array[UiTab] = []

var _repaint_queued: bool = false


func _init() -> void:
	drag_height = DRAG_HEIGHT


## Fills the rows' nodes at the end of the frame (once, however many changes).
func _queue_repaint() -> void:
	if not _repaint_queued:
		_repaint_queued = true
		_fill_rows.call_deferred()


static func create(client_quests: ClientQuests) -> QuestWindow:
	var window := UiSceneBuilder.instantiate(SCENE_NAME) as QuestWindow
	if window == null:
		window = QuestWindow.new()
		window.build_extras()
	window.quests = client_quests
	window.layout = Assets.ui_layout(UI_NAME)
	# Made with the window so the HUD can wire it before it enters the tree.
	window.info_window = QuestInfoWindow.create(window.layout)
	window.info_window.position = INFO_AT
	window.info_window.visible = false
	return window


## Adds the window's nodes (saved with its scene): the background, the tabs ("Tabs/Tab<i>", each with its
## enabled and disabled art), the empty tab's notice, the rows' layer with a [QuestWindow.LineView]'s nodes per line
## ("Rows/Line<i>"), the scroll bar, BtDetail and BtClose.
func build_extras() -> void:
	var art: UiLayoutData = Assets.ui_layout(UI_NAME)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var background: SpriteData = art.get_canvas(ROOT + "/backgrnd")
	size = background.texture.get_size() if background != null else Vector2(246, 397)
	_add(self, _piece(art, ROOT + "/backgrnd"), "Background")
	var tabs := Control.new()
	tabs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_add(self, tabs, "Tabs")
	for index: int in TAB_X.size():
		var tab := UiTab.new()
		tab.index = index
		tab.normal_look = ^"Disabled"
		tab.selected_look = ^"Enabled"
		tab.position = Vector2(TAB_X[index], TAB_TOP)
		tab.size = TAB_SIZE
		_add(tabs, tab, "Tab%d" % index)
		for state: String in ["enabled", "disabled"]:
			var look: TextureRect = _piece(art, "%s/Tab/%s/%d" % [ROOT, state, index])
			look.position -= tab.position
			_add(tab, look, state.capitalize())
	UiTab.group(tabs.get_children())
	var notice := TextureRect.new()
	notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_add(self, notice, String(NOTICE))
	var rows := Control.new()
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.size = size
	_add(self, rows, String(ROWS_LAYER))
	for line: int in ROWS:
		var line_group := Control.new()
		line_group.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_add(rows, line_group, "Line%d" % line)
		LineView.build(line_group)
	var scroll := UiScrollBar.new()
	scroll.pieces = SCROLL_PIECES
	scroll.position = SCROLL_AT
	scroll.size = Vector2(15, SCROLL_LENGTH)
	_add(self, scroll, String(SCROLL))
	var detail: TextureButton = UiSceneBuilder.make_state_button(art, ROOT + "/BtDetail")
	detail.position = -Vector2(art.get_animation(ROOT + "/BtDetail/normal").frames[0].origin)
	_add(self, detail, String(DETAIL))
	var close: TextureButton = UiSceneBuilder.make_state_button(Assets.ui_layout("Basic"), "BtClose")
	close.position = CLOSE_AT
	_add(self, close, String(CLOSE))


## A canvas drawn at −(its origin).
static func _piece(art: UiLayoutData, path: String) -> TextureRect:
	var rect: TextureRect = UiSceneBuilder.make_canvas(art, path)
	var piece: SpriteData = art.get_canvas(path)
	if piece != null:
		rect.position = -Vector2(piece.origin)
	return rect


static func _add(parent: Node, node: Control, node_name: String) -> void:
	node.name = node_name
	parent.add_child(node)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	for line: int in ROWS:
		_line_views.append(LineView.new(get_node(ROWS_LAYER).get_node("Line%d" % line)))
	for index: int in TAB_X.size():
		var tab: UiTab = get_node("Tabs/Tab%d" % index)
		tab.chosen.connect(_show_tab)
		_tabs.append(tab)
	UiTab.pass_other_input(self)
	_scroll = get_node(SCROLL)
	_scroll.scrolled.connect(
		func(_first: int) -> void:
			redraw(),
	)
	_detail = get_node(DETAIL)
	_detail.pressed.connect(_close_details)
	# BtDetail is grayed while no quest's detail shows (live).
	info_window.visibility_changed.connect(_update_detail_button)
	_update_detail_button()
	(get_node(CLOSE) as TextureButton).pressed.connect(close_requested.emit)
	info_window.forfeit_requested.connect(forfeit_requested.emit)
	add_child(info_window)
	visibility_changed.connect(_on_visibility_changed)
	refresh()


func _on_visibility_changed() -> void:
	if not visible:
		# The panel closes with the list (Esc or the Quest key) and opens again with it.
		_kept_detail = int(get_saved_option())
		info_window.visible = false
		return
	if not placed:
		placed = true
		position = FIRST_POSITION
	if _kept_detail > 0:
		apply_saved_option(_kept_detail)


func _update_detail_button() -> void:
	_detail.disabled = not info_window.visible


## Runs while an animated icon shows: each one's frame follows the clock.
func _process(_delta: float) -> void:
	if not visible:
		return
	var now: int = Time.get_ticks_msec()
	for view: LineView in _line_views:
		if view.animation != null:
			var frame: SpriteData = get_frame(view.animation, now)
			if view.icon.texture != frame.texture:
				view.icon.texture = frame.texture
				view.icon.size = frame.texture.get_size()


## Rebuilds the chosen tab's rows from the quest records, keeping the selection and the open panel's quest.
func refresh() -> void:
	if quests == null or not is_node_ready():
		return
	var selected_key: String = _rows[_selected].get_key() if _selected >= 0 and _selected < _rows.size() else ""
	_rows.clear()
	var by_area: Dictionary[int, Array] = { }
	for row: Row in _build_quest_rows():
		var area: int = int(Assets.quest(row.quest_id).info.get("area", 0))
		if not by_area.has(area):
			by_area[area] = []
		by_area[area].append(row)
	for area: int in _ordered_areas(by_area.keys()):
		var rows: Array = by_area[area]
		rows.sort_custom(_compare_rows)
		var header := Row.new()
		header.header = true
		header.area = area
		header.count = rows.size()
		_rows.append(header)
		if not _collapsed.get(area, false):
			for row: Row in rows:
				_rows.append(row)
	_selected = -1
	for index: int in _rows.size():
		if not _rows[index].header and _rows[index].get_key() == selected_key:
			_selected = index
	_scroll.set_range(_rows.size(), ROWS, mini(_scroll.first, maxi(_rows.size() - ROWS, 0)))
	if info_window.visible:
		if _selected >= 0:
			_show_info(_rows[_selected])
		else:
			info_window.visible = false
	redraw()


## The chosen tab's quest and chain rows (unsorted).
func _build_quest_rows() -> Array[Row]:
	var rows: Array[Row] = []
	var index: QuestIndexData = Assets.quest_index()
	if index == null:
		return rows
	var chains: Dictionary[String, Array] = { }
	for quest_id: int in index.quest_ids:
		var quest: QuestData = Assets.quest(quest_id)
		if quest == null or QuestChecks.is_excluded(quest_id):
			continue
		var parent: String = str(quest.info.get("parent", ""))
		if not parent.is_empty():
			if not chains.has(parent):
				chains[parent] = []
			chains[parent].append(quest_id)
			continue
		var row: Row = _quest_row(quest)
		if row != null:
			rows.append(row)
	for parent: String in chains:
		var row: Row = _chain_row(parent, chains[parent])
		if row != null:
			rows.append(row)
	return rows


## [param quest]'s row in the chosen tab, or null when it isn't listed there.
func _quest_row(quest: QuestData) -> Row:
	var row := Row.new()
	row.quest_id = quest.id
	match quests.records.get_state(quest.id):
		QuestRecords.State.STARTED:
			if _tab != Tab.IN_PROGRESS:
				return null
			row.state = _started_state(quest)
		QuestRecords.State.COMPLETED:
			var startable: bool = _is_startable(quest)
			var tabs: int = _completed_tabs(quest) if startable else COMPLETED_ONLY
			if _tab == Tab.AVAILABLE and tabs & AVAILABLE_ONLY:
				row.state = RowState.STARTABLE
			elif _tab == Tab.COMPLETED and tabs & COMPLETED_ONLY:
				# An interval quest that can start again shows as startable.
				row.state = RowState.STARTABLE if startable else RowState.COMPLETED
			else:
				return null
		_:
			if _tab != Tab.AVAILABLE or not _is_startable(quest):
				return null
			row.state = RowState.STARTABLE
	return row if _is_shown_in_tab(quest) else null


## The tabs a completed [param quest] that can start again lists in (CUIQuestList::GetTabForState; quests.md "Quest
## window" 4): a recurring-group quest (CW v2.1.0), a weekly or monthly one and a "dayByDay" 1 one only Available;
## one without an "interval" only Completed; an interval quest both.
static func _completed_tabs(quest: QuestData) -> int:
	var check: Dictionary = quest.start_check
	if (
		not RecurringQuests.get_group(quest.id).is_empty() or int(check.get("weeklyRepeat", 0)) != 0
		or int(check.get("monthlyRepeat", 0)) != 0 or int(check.get("dayByDay", 0)) == 1
	):
		return AVAILABLE_ONLY
	if not check.has("interval"):
		return COMPLETED_ONLY
	return AVAILABLE_ONLY | COMPLETED_ONLY


## A chain's row: In Progress while a member is started (or some are done and none can start), Available while its
## first startable member can start, Completed once all are done.
func _chain_row(parent: String, members: Array) -> Row:
	members.sort()
	var started: int = 0
	var startable: int = 0
	var done: int = 0
	for quest_id: int in members:
		var state: QuestRecords.State = quests.records.get_state(quest_id)
		if state == QuestRecords.State.STARTED and started == 0:
			started = quest_id
		elif state == QuestRecords.State.COMPLETED:
			done += 1
		elif state == QuestRecords.State.NOT_STARTED and startable == 0 and _is_startable(Assets.quest(quest_id)):
			startable = quest_id
	var row := Row.new()
	row.chain = parent
	match _tab:
		Tab.AVAILABLE:
			if started != 0 or startable == 0:
				return null
			row.quest_id = startable
			row.state = RowState.STARTABLE
		Tab.IN_PROGRESS:
			if started != 0:
				row.quest_id = started
				var completable: bool = _started_state(Assets.quest(started)) == RowState.COMPLETABLE
				row.state = RowState.COMPLETABLE if completable else RowState.CHAIN
			elif done > 0 and done < members.size() and startable == 0:
				for quest_id: int in members:
					if quests.records.get_state(quest_id) != QuestRecords.State.COMPLETED:
						row.quest_id = quest_id
						break
				row.state = RowState.CHAIN
			else:
				return null
		Tab.COMPLETED:
			if done < members.size():
				return null
			row.quest_id = members[-1]
			row.state = RowState.COMPLETED
		_:
			return null
	return row if _is_shown_in_tab(Assets.quest(row.quest_id)) else null


## A started quest's state: completable, timed, or in progress.
func _started_state(quest: QuestData) -> RowState:
	if QuestChecks.check_complete(quest, quests.context, QuestChecks.ANY_NPC) == QuestChecks.OK:
		return RowState.COMPLETABLE
	if int(quest.info.get("timeLimit", 0)) > 0:
		return RowState.TIMED
	return RowState.IN_PROGRESS


## The controller's LB / RB (ui.md "Controller" 5): the next or previous tab, wrapping.
func cycle_tab(step: int) -> void:
	_select_tab(posmod(_tab + step, TAB_X.size()))


func _select_tab(tab: int) -> void:
	if tab == _tab:
		return
	UiTab.play_sound(self)
	_show_tab(tab)


## Shows tab [param tab] (a click on it; the tab plays the tab sound).
func _show_tab(tab: int) -> void:
	if tab == _tab:
		return
	_tab = tab
	_selected = -1
	_scroll.set_range(0, ROWS, 0)
	refresh()


## Whether [param quest] can start (any NPC) and has a start NPC or starts by itself.
func _is_startable(quest: QuestData) -> bool:
	var listed: bool = quest.start_check.has("npc") or int(quest.info.get("selfStart", 0)) != 0
	# A repeatable quest done before stays out of the Available tab ([method ClientQuests.is_repeat_done]).
	return (
		listed and not quests.is_repeat_done(quest.id)
		and QuestChecks.check_start(quest, quests.context, QuestChecks.ANY_NPC) == QuestChecks.OK
	)


## The tab's own exclusions: disableAt*Tab, and Maple Island quests off the island (Available and In Progress).
func _is_shown_in_tab(quest: QuestData) -> bool:
	if _tab < DISABLE_KEYS.size() and int(quest.info.get(DISABLE_KEYS[_tab], 0)) != 0:
		return false
	var off_island: bool = quests.context.map_id >= VICTORIA_FIRST_MAP
	return not (
		off_island and int(quest.info.get("area", 0)) == MAPLE_ISLAND_AREA
		and (_tab == Tab.AVAILABLE or _tab == Tab.IN_PROGRESS)
	)


## Within an area: completion time first (Completed tab), then the start lvmin descending, then id.
func _compare_rows(a: Row, b: Row) -> bool:
	if _tab == Tab.COMPLETED:
		var time_a: int = quests.records.completed.get(a.quest_id, 0)
		var time_b: int = quests.records.completed.get(b.quest_id, 0)
		if time_a != time_b:
			return time_a < time_b
	var level_a: int = int(Assets.quest(a.quest_id).start_check.get("lvmin", 0))
	var level_b: int = int(Assets.quest(b.quest_id).start_check.get("lvmin", 0))
	return level_a > level_b if level_a != level_b else a.quest_id < b.quest_id


## [param areas] in QuestCategory order: the groups by "sort" (then id), each group's own area list, then the other
## areas by title.
static func _ordered_areas(areas: Array) -> Array:
	var categories: Dictionary = Assets.quest_index().categories
	var groups: Dictionary = categories.get("group", { })
	var group_keys: Array = groups.keys()
	group_keys.sort_custom(
		func(a: Variant, b: Variant) -> bool:
			var sort_a: int = int(groups[a].get("sort", 0))
			var sort_b: int = int(groups[b].get("sort", 0))
			return sort_a < sort_b if sort_a != sort_b else int(str(a)) < int(str(b)),
	)
	var ordered: Array = []
	for key: Variant in group_keys:
		var subs: Dictionary = groups[key].get("sub", { })
		var listed: Array = subs.keys()
		listed.sort_custom(
			func(a: Variant, b: Variant) -> bool:
				return int(str(a)) < int(str(b)),
		)
		if listed.is_empty():
			# The catch-all group ("Normal"): every area not in another group, by title.
			var rest: Array = areas.filter(
				func(area: int) -> bool:
					return area not in ordered and not _is_grouped(area),
			)
			rest.sort_custom(
				func(a: int, b: int) -> bool:
					return get_area_title(a) < get_area_title(b),
			)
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
	for group: Variant in Assets.quest_index().categories.get("group", { }).values():
		if area in (group as Dictionary).get("sub", { }).values():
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


## The header fill of [param area]: its group's "color/sub" (ARGB as a signed 32-bit number); areas no group lists
## take Normal's.
static func get_area_color(area: int) -> Color:
	var groups: Dictionary = Assets.quest_index().categories.get("group", { })
	var chosen: Dictionary = groups.get(NORMAL_GROUP, { })
	for group: Variant in groups.values():
		if area in (group as Dictionary).get("sub", { }).values():
			chosen = group
	var argb: int = int(chosen.get("color", { }).get("sub", -1)) & 0xFFFFFFFF
	return Color8((argb >> 16) & 0xFF, (argb >> 8) & 0xFF, argb & 0xFF, (argb >> 24) & 0xFF)


## Shows the chosen tab's art and, for an empty tab, its notice centered in the list area; the rows redraw.
func redraw() -> void:
	if layout == null or not is_node_ready():
		return
	for tab: UiTab in _tabs:
		tab.show_selected(tab.index == _tab)
	var notice_rect: TextureRect = get_node(NOTICE)
	var notice: SpriteData = layout.get_canvas("%s/notice%d" % [ROOT, _tab])
	notice_rect.visible = _rows.is_empty() and notice != null
	if notice != null:
		notice_rect.texture = notice.texture
		notice_rect.size = notice.texture.get_size()
		notice_rect.position = (NOTICE_AREA.position + (NOTICE_AREA.size - notice.texture.get_size()) / 2.0).floor()
	_queue_repaint()


## Fills the visible lines: area headers (fill, BtMax / BtMin art, title and count), then quests (selection,
## checkbox, state icon, the type prefix and the name); the lines past the rows stay hidden. Animated icons keep the
## window processing ([method _process]).
func _fill_rows() -> void:
	_repaint_queued = false
	for view: LineView in _line_views:
		view.clear()
	if layout == null:
		return
	_has_animated_icons = false
	set_process(false)
	if _rows.is_empty():
		return
	var header_font: Font = Assets.ui_font(12)
	var font: Font = Assets.ui_font(ROW_FONT_SIZE)
	# The quest window's bold is antialiased (ui-drawing.md quest window "Fonts").
	var prefix_font: Font = Assets.ui_font(ROW_FONT_SIZE, true, "arial", true)
	var shift: float = IN_PROGRESS_SHIFT if _tab == Tab.IN_PROGRESS else 0.0
	for line: int in ROWS:
		var index: int = _scroll.first + line
		if index >= _rows.size():
			break
		var row: Row = _rows[index]
		var view: LineView = _line_views[line]
		var dy: float = ROW_PITCH * line
		if row.header:
			UiNodeCanvas.show_rect(
				view.header_fill,
				Rect2(HEADER_FILL_AT + Vector2(0, dy), HEADER_FILL_SIZE),
				get_area_color(row.area),
			)
			var button: String = "BtMax" if _collapsed.get(row.area, false) else "BtMin"
			var basic: UiLayoutData = Assets.ui_layout("Basic")
			var animation: SpriteAnimationData = basic.get_animation(button + "/normal") if basic != null else null
			if animation != null and not animation.frames.is_empty():
				UiNodeCanvas.show_texture(
					view.header_button,
					animation.frames[0].texture,
					HEADER_BUTTON_AT + Vector2(0, dy),
				)
			_show_text(
				view.header_text,
				header_font,
				12,
				HEADER_FORMAT % [get_area_title(row.area), row.count],
				HEADER_TEXT_AT + Vector2(0, dy),
				Color.WHITE,
			)
			continue
		var quest: QuestData = Assets.quest(row.quest_id)
		var selected: bool = index == _selected
		if selected:
			UiNodeCanvas.show_rect(
				view.selection,
				Rect2(SELECT_AT + Vector2(shift, dy), Vector2(SELECT_WIDTH - shift, 18)),
				SELECT_COLOR,
			)
		if _tab == Tab.IN_PROGRESS:
			_show_helper_check(view.check, row.quest_id, dy)
		_show_state_icon(view, row, dy, shift)
		var x: float = NAME_AT.x + shift
		var prefix: String = str(quest.info.get("type", ""))
		if not prefix.is_empty() and prefix_font != null:
			_show_text(view.prefix, prefix_font, ROW_FONT_SIZE, prefix, Vector2(x, NAME_AT.y + dy), PREFIX_COLOR)
			x += prefix_font.get_string_size(prefix, HORIZONTAL_ALIGNMENT_LEFT, -1, ROW_FONT_SIZE).x + 3
		# 191 − p on Available / Completed, 171 − s − p on In Progress (ui-drawing.md quest list; p = the prefix's
		# width + 3, s = the checkbox shift).
		var prefix_room: float = x - NAME_AT.x - shift
		var room: float = (NAME_WIDTH_IN_PROGRESS - shift if _tab == Tab.IN_PROGRESS else NAME_WIDTH) - prefix_room
		var row_name: String = row.chain if not row.chain.is_empty() else quest.quest_name
		_show_text(
			view.name_text,
			font,
			ROW_FONT_SIZE,
			TextFormat.cut_to_width(row_name, font, ROW_FONT_SIZE, room),
			Vector2(x, NAME_AT.y + dy),
			Color.WHITE if selected else NAME_COLOR,
		)
	set_process(_has_animated_icons)


## The In Progress row's quest-helper checkbox (UI/Basic.img CheckBox/0: 0 off, 1 on, 2 / 3 disabled), a control at
## (11, 55 + 21i) drawing its 12 × 12 art at + (2, 1).
func _show_helper_check(check: TextureRect, quest_id: int, dy: float) -> void:
	var basic: UiLayoutData = Assets.ui_layout("Basic")
	var boxes: SpriteAnimationData = basic.get_animation(CHECK_BOX) if basic != null else null
	if boxes == null or boxes.frames.size() < 4:
		return
	var on: bool = in_helper.call(quest_id)
	var enabled: bool = on or can_add_to_helper.call(quest_id)
	var frame: SpriteData = boxes.frames[(1 if on else 0) + (0 if enabled else 2)]
	UiNodeCanvas.show_texture(check, frame.texture, CHECK_AT + Vector2(0, dy))


## [param row]'s state icon: static ones at (11, 55), animated ones at (11, 53 + 2 or 4) with the clock's frame.
func _show_state_icon(view: LineView, row: Row, dy: float, shift: float) -> void:
	var icon: String = STATE_ICONS[row.state]
	if row.state == RowState.STARTABLE and _viewed.has(row.quest_id):
		icon = VIEWED_ICON
	var animation: SpriteAnimationData = layout.get_animation(ICON_ROOT + icon)
	if animation == null or animation.frames.is_empty():
		var piece: SpriteData = layout.get_canvas(ICON_ROOT + icon)
		if piece != null:
			UiNodeCanvas.show_texture(view.icon, piece.texture, Vector2(ICON_X + shift, STATIC_ICON_Y + dy))
		return
	_has_animated_icons = true
	view.animation = animation
	var frame: SpriteData = get_frame(animation, Time.get_ticks_msec())
	UiNodeCanvas.show_texture(
		view.icon,
		frame.texture,
		Vector2(ICON_X + shift, ANIMATED_ICON_Y + ANIMATED_DROP[row.state] + dy),
	)


## [param animation]'s frame at [param time_ms], looping.
static func get_frame(animation: SpriteAnimationData, time_ms: int) -> SpriteData:
	var total: int = 0
	for frame: SpriteData in animation.frames:
		total += maxi(frame.delay, 1)
	var at: int = time_ms % total
	for frame: SpriteData in animation.frames:
		at -= maxi(frame.delay, 1)
		if at < 0:
			return frame
	return animation.frames[-1]


func _show_text(label: UiText, font: Font, font_size: int, text: String, at: Vector2, color: Color) -> void:
	if font != null:
		UiNodeCanvas.show_text(label, font, at + Vector2(0, font.get_ascent(font_size)), text, font_size, color)


func _gui_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if drag_to(motion):
		return
	var click := event as InputEventMouseButton
	if click == null:
		return
	if click.button_index == MOUSE_BUTTON_LEFT and not click.pressed:
		end_drag()
		# The In Progress checkbox toggles on the button's release over the checkbox it was pressed on.
		if _pressed_check >= 0 and _check_line_at(click.position) == _pressed_check:
			var checked: Row = (
				_rows[_scroll.first + _pressed_check] if _scroll.first + _pressed_check < _rows.size() else null
			)
			if (
				checked != null and not checked.header
				and (can_add_to_helper.call(checked.quest_id) or in_helper.call(checked.quest_id))
			):
				helper_toggled.emit(checked.quest_id)
			redraw()
		_pressed_check = -1
		return
	if not click.pressed:
		return
	if click.button_index == MOUSE_BUTTON_WHEEL_UP or click.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		var step: int = -1 if click.button_index == MOUSE_BUTTON_WHEEL_UP else 1
		_scroll.set_range(_scroll.total, _scroll.page, clampi(_scroll.first + step, 0, _scroll.get_last_first()))
		redraw()
		accept_event()
		return
	if click.button_index != MOUSE_BUTTON_LEFT:
		return
	accept_event()
	if try_start_drag(click.position):
		return
	var line: int = int(floorf((click.position.y - ROW_TOP) / ROW_PITCH))
	if line < 0 or line >= ROWS or click.position.x < 10 or click.position.x > 221:
		return
	var index: int = _scroll.first + line
	if index >= _rows.size():
		return
	var row: Row = _rows[index]
	if row.header:
		_collapsed[row.area] = not _collapsed.get(row.area, false)
		refresh()
		return
	# The In Progress row's checkbox puts the quest on the quest helper or takes it off, on the release
	# (ui-drawing.md quest list).
	if _check_line_at(click.position) == line:
		_pressed_check = line
		return
	if index == _selected and info_window.visible:
		return
	_selected = index
	_open_selected()


## The visible row whose In Progress checkbox is under [param at], or −1.
func _check_line_at(at: Vector2) -> int:
	if _tab != Tab.IN_PROGRESS:
		return -1
	var line: int = int(floorf((at.y - ROW_TOP) / ROW_PITCH))
	if line < 0 or line >= ROWS:
		return -1
	return line if Rect2(CHECK_AT + Vector2(0, ROW_PITCH * line), CHECK_SIZE).has_point(at) else -1


## BtDetail: closes the panel and clears the selection.
func _close_details() -> void:
	info_window.visible = false
	_selected = -1
	_save_detail()
	redraw()


## Shows [param quest_id]'s detail: the tab its state lists it in, its row selected.
func show_quest_detail(quest_id: int) -> void:
	match quests.records.get_state(quest_id):
		QuestRecords.State.STARTED:
			_tab = Tab.IN_PROGRESS
		QuestRecords.State.COMPLETED:
			_tab = Tab.COMPLETED
		_:
			_tab = Tab.AVAILABLE
	_selected = -1
	refresh()
	for index: int in _rows.size():
		if not _rows[index].header and _rows[index].quest_id == quest_id:
			_selected = index
			@warning_ignore("integer_division")
			_scroll.set_range(_rows.size(), ROWS, clampi(index - ROWS / 2, 0, maxi(_rows.size() - ROWS, 0)))
			_open_selected()
			return
	info_window.show_quest(Assets.quest(quest_id), _tab, quests.records, text_context.call())
	_save_detail()


## Opens (or refreshes) the detail panel on the selected row.
func _open_selected() -> void:
	if _selected < 0 or _selected >= _rows.size() or _rows[_selected].header:
		return
	_viewed[_rows[_selected].quest_id] = true
	_show_info(_rows[_selected])
	redraw()


func _show_info(row: Row) -> void:
	info_window.show_quest(Assets.quest(row.quest_id), _tab, quests.records, text_context.call())
	_save_detail()


## The quest whose detail is open (0 for none): saved as the window's option (uiOpt6), so the next session opens it
## again. Closing the list keeps it; only BtDetail closes it for good.
func get_saved_option() -> Variant:
	return info_window.quest.id if info_window.visible and info_window.quest != null else 0


func apply_saved_option(value: Variant) -> void:
	if value == null or int(value) <= 0 or quests == null or Assets.quest(int(value)) == null:
		return
	show_quest_detail(int(value))


func _save_detail() -> void:
	if get_parent() != null:
		WindowPlacement.save_option(WindowPlacement.Id.QUEST, get_saved_option(), WindowPlacement.get_screen(self))
