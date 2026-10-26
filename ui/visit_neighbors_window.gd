## Visit Neighbors (decomp/spec/housing.md 9; UI/Housing.img/VisitNeighbors, 340 × 293): tabs Random / Social /
## Search (107 px each from (10, 23)); Random and Social show the guide "Visit the Home and leave a Like!" (Arial 12
## #24476B) at (31, 58) with the heart at (11, 58), Search the search box at (9, 55) with its edit (29, 58)–(156, 70),
## 12 characters, Enter searching (1 s apart). Rows in (9, 83)–(311, 276), 5 shown, 39 px apart (34 + entityMargin 5),
## a VScr4 bar at (316, 83): the owner's citizenship badge centered at (18, 18), the home name (41, 1) Arial 12 black,
## the owner (41, 19) #24476B, the lock / key icon at (255, 4), the heart and likes at (266, 19), Visit (273, 3)
## (disabled for Locked unless it is your own house). Opening asks for the Random list; the close button at (321, 7).
## Its scene (res://ui/<client>/VisitNeighborsWindow.tscn, made by [method build_extras]) holds the art, the tabs, the
## search box and guide, the five rows, the scroll bar, the Visit buttons, the search edit and the close button.
class_name VisitNeighborsWindow
extends MapleWindow

signal list_requested(list: int, wanted: String)
signal visit_requested(owner: int, access: int, own: bool)
signal close_requested

const UI_NAME: String = "Housing"
const SCENE_NAME: String = "VisitNeighborsWindow"
const ROOT: String = "VisitNeighbors/"
const TAB_WIDTH: float = 107.0
const TAB_BOTTOM: float = 23.0
const TABS: int = 3
const ROWS: int = 5
const ROW_PITCH: float = 39.0
const FONT_SIZE: int = 12
const TEXT_COLOR := Color8(0x24, 0x47, 0x6B)
const GUIDE: String = "Visit the Home and leave a Like!"
const SEARCH_LIMIT: int = 12
const SEARCH_GAP_MS: int = 1000
## The count sits 8 px left of posLikeNumber with the heart 3 px before it (measured on the live screenshot).
const LIKE_SHIFT := Vector2(-8, 0)
const HEART_GAP: float = 3.0
const HEART_DROP: float = 3.0
const DRAG_HEIGHT: float = 20.0
const TAB_GROUP: NodePath = ^"Content/Tabs"
const SEARCH_BOX: NodePath = ^"Content/SearchBox"
const GUIDE_GROUP: NodePath = ^"Content/Guide"
const ROW_GROUP: NodePath = ^"Content/Rows"
const SCROLL: NodePath = ^"Scroll"
const SEARCH: NodePath = ^"Search"
const CLOSE: NodePath = ^"BtClose"

var tab: int = Housing.LIST_RANDOM
var rows: Array = []
var _layout: UiLayoutData
var _scroll: UiScrollBar
var _first: int = 0
var _search: LineEdit
var _visit_buttons: Array[TextureButton] = []
var _last_search_ms: int = -SEARCH_GAP_MS


func _init() -> void:
	drag_height = DRAG_HEIGHT


static func create() -> VisitNeighborsWindow:
	var window := UiSceneBuilder.instantiate(SCENE_NAME) as VisitNeighborsWindow
	if window != null:
		return window
	window = VisitNeighborsWindow.new()
	window.build_extras()
	return window


## Adds the window's nodes (saved with its scene): the background; the tabs, search box, guide and rows; the scroll
## bar, the rows' Visit buttons, the search edit and the close button.
func build_extras() -> void:
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	if layout == null:
		return
	var background: TextureRect = UiSceneBuilder.make_canvas(layout, ROOT + "backgrnd")
	background.name = "Background"
	add_child(background)
	size = background.size
	var content: Control = _add_group(self, "Content")
	content.size = size
	var tabs: Control = _add_group(content, "Tabs")
	tabs.position = Vector2(layout.get_vector(ROOT + "tab:category/lt"))
	# Each tab clicks over its 107 px of the strip (tab:category/lt to rb), its looks bottom-aligned to TAB_BOTTOM.
	var strip_size := Vector2(layout.get_vector(ROOT + "tab:category/rb")) - tabs.position
	for index: int in TABS:
		var tab_button := UiTab.new()
		tab_button.name = "Tab%d" % index
		tab_button.index = index
		tab_button.position = Vector2(TAB_WIDTH * index, 0.0)
		tab_button.size = Vector2(TAB_WIDTH if index < TABS - 1 else strip_size.x - TAB_WIDTH * index, strip_size.y)
		tabs.add_child(tab_button)
		for state: String in ["normal", "selected"]:
			var canvas: SpriteData = layout.get_canvas(ROOT + "tab:category/%s/%d" % [state, index])
			var rect: TextureRect = _add_rect(tab_button, state.capitalize())
			if canvas != null:
				rect.texture = canvas.texture
				rect.position = Vector2(0.0, TAB_BOTTOM - canvas.texture.get_height())
				rect.size = canvas.texture.get_size()
	UiTab.group(tabs.get_children())
	content.add_child(_make_placed_canvas(layout, ROOT + "layer:search", "SearchBox"))
	var guide: Control = _add_group(content, "Guide")
	guide.add_child(_make_placed_canvas(layout, ROOT + "layer:icon_like1", "Heart"))
	guide.add_child(_make_text("Text", Vector2(layout.get_vector(ROOT + "vector:guide")), TEXT_COLOR, GUIDE))
	var row_group: Control = _add_group(content, "Rows")
	row_group.position = Vector2(layout.get_vector(ROOT + "vector:entity_lt"))
	for row: int in ROWS:
		row_group.add_child(_make_row(layout, row))
	var scroll := UiScrollBar.new()
	scroll.name = String(SCROLL)
	scroll.pieces = "VScr4"
	scroll.position = Vector2(layout.get_vector(ROOT + "scroll:entityscroll/lt"))
	scroll.size = Vector2(15, int(layout.get_value(ROOT + "scroll:entityscroll/length", 193)))
	add_child(scroll)
	var entity_lt := Vector2(layout.get_vector(ROOT + "vector:entity_lt"))
	for row: int in ROWS:
		var button: TextureButton = UiSceneBuilder.make_state_button(layout, ROOT + "entity/btVisit")
		button.name = "Visit%d" % row
		button.position = entity_lt + Vector2(0, ROW_PITCH * row) + Vector2(
			layout.get_vector(ROOT + "entity/posVisitButton")
		)
		add_child(button)
	var search: LineEdit = RoomChatLog.make_plain_input(SEARCH_LIMIT)
	search.name = String(SEARCH)
	var search_lt := Vector2(layout.get_vector(ROOT + "edit:search/lt"))
	search.position = search_lt + Vector2(0, -2)
	search.size = Vector2(layout.get_vector(ROOT + "edit:search/rb")) - search_lt + Vector2(0, 4)
	add_child(search)
	var close: TextureButton = UiSceneBuilder.make_state_button(Assets.ui_layout("Basic"), "BtClose")
	close.name = String(CLOSE)
	close.position = Vector2(layout.get_vector(ROOT + "vector:exitbutton"))
	add_child(close)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_layout = Assets.ui_layout(UI_NAME)
	if _layout == null:
		return
	_scroll = get_node(SCROLL)
	_scroll.scrolled.connect(
		func(first: int) -> void:
			_first = first
			_refresh_rows(),
	)
	for row: int in ROWS:
		var button: TextureButton = get_node("Visit%d" % row)
		Hud.add_button_sounds(button)
		button.pressed.connect(_on_visit.bind(row))
		_visit_buttons.append(button)
	_search = get_node(SEARCH)
	LoginArt.ascii_only(_search)
	_search.text_submitted.connect(_on_search)
	var close: TextureButton = get_node(CLOSE)
	Hud.add_button_sounds(close)
	close.pressed.connect(
		func() -> void:
			close_requested.emit(),
	)
	for tab_button: UiTab in get_node(TAB_GROUP).get_children():
		tab_button.chosen.connect(
			func(picked: int) -> void:
				if picked != tab:
					_show_tab(picked),
		)
	_show_tab(Housing.LIST_RANDOM)


## The server's list [param list]: shown when that tab is open.
func set_rows(list: int, new_rows: Array) -> void:
	if list != tab:
		return
	rows = new_rows
	_first = 0
	_refresh_rows()


static func _add_group(parent: Control, group_name: String) -> Control:
	var group := Control.new()
	group.name = group_name
	group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(group)
	return group


static func _add_rect(parent: Control, rect_name: String) -> TextureRect:
	var rect := TextureRect.new()
	rect.name = rect_name
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(rect)
	return rect


static func _make_placed_canvas(layout: UiLayoutData, path: String, node_name: String) -> TextureRect:
	var rect: TextureRect = UiSceneBuilder.make_canvas(layout, path)
	rect.name = node_name
	var canvas: SpriteData = layout.get_canvas(path)
	if canvas != null:
		rect.position = -Vector2(canvas.origin)
	return rect


static func _make_text(text_name: String, at: Vector2, color: Color, text: String = "") -> UiText:
	var line := UiText.new()
	line.name = text_name
	line.font = Assets.ui_font(FONT_SIZE)
	line.font_size = FONT_SIZE
	line.color = color
	line.position = at
	line.text = text
	return line


## Row [param row]: the badge, the home name, the owner, the status icon, the heart and the likes.
static func _make_row(layout: UiLayoutData, row: int) -> Control:
	var row_node := Control.new()
	row_node.name = "Row%d" % row
	row_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row_node.position = Vector2(0, ROW_PITCH * row)
	_add_rect(row_node, "Badge")
	row_node.add_child(_make_text("HomeName", Vector2(layout.get_vector(ROOT + "entity/posHouseName")), Color.BLACK))
	row_node.add_child(_make_text("Resident", Vector2(layout.get_vector(ROOT + "entity/posUserName")), TEXT_COLOR))
	var status: TextureRect = _add_rect(row_node, "Status")
	status.position = Vector2(layout.get_vector(ROOT + "entity/posStatus"))
	var like_at: Vector2 = Vector2(layout.get_vector(ROOT + "entity/posLikeNumber")) + LIKE_SHIFT
	var heart: TextureRect = UiSceneBuilder.make_canvas(layout, ROOT + "icon_like0")
	heart.name = "Heart"
	heart.position = like_at + Vector2(-heart.size.x - HEART_GAP, HEART_DROP)
	row_node.add_child(heart)
	row_node.add_child(_make_text("Likes", like_at, Color.BLACK))
	return row_node


func _show_tab(index: int) -> void:
	tab = index
	rows = []
	_search.visible = tab == Housing.LIST_SEARCH
	_search.text = ""
	# Random on opening; Social is the server's in CW (the clone asks for it too).
	if tab != Housing.LIST_SEARCH:
		list_requested.emit(tab, "")
	_update_tabs()
	_refresh_rows()


func _update_tabs() -> void:
	var tabs: Control = get_node(TAB_GROUP)
	for tab_button: UiTab in tabs.get_children():
		tab_button.show_selected(tab_button.index == tab)
	(get_node(SEARCH_BOX) as CanvasItem).visible = tab == Housing.LIST_SEARCH
	(get_node(GUIDE_GROUP) as CanvasItem).visible = tab != Housing.LIST_SEARCH


func _refresh_rows() -> void:
	_scroll.set_range(maxi(rows.size(), ROWS), ROWS, _first)
	_first = _scroll.first
	var row_group: Control = get_node(ROW_GROUP)
	for row: int in ROWS:
		var index: int = _first + row
		var button: TextureButton = _visit_buttons[row]
		var row_node: Control = row_group.get_child(row)
		button.visible = index < rows.size()
		row_node.visible = button.visible
		if button.visible:
			var entry: Dictionary = rows[index]
			button.disabled = (
				int(entry.get("access", 0)) == Housing.ACCESS_LOCKED and not bool(entry.get("own", false))
			)
			_update_row(row_node, entry)


func _update_row(row_node: Control, entry: Dictionary) -> void:
	var badges: UiLayoutData = Assets.ui_layout("Citizenship")
	var badge: SpriteData = (
		badges.get_canvas("badge/%d" % maxi(int(entry.get("badge", 1)) - 1, 0)) if badges != null else null
	)
	var badge_rect: TextureRect = row_node.get_node(^"Badge")
	badge_rect.visible = badge != null
	if badge != null:
		badge_rect.texture = badge.texture
		badge_rect.position = (
			Vector2(_layout.get_vector(ROOT + "entity/posBadge")) - badge.texture.get_size() / 2.0
		).floor()
		badge_rect.size = badge.texture.get_size()
	(row_node.get_node(^"HomeName") as UiText).text = str(entry.get("home_name", ""))
	(row_node.get_node(^"Resident") as UiText).text = str(entry.get("resident_name", ""))
	var access: int = int(entry.get("access", Housing.ACCESS_OPEN))
	var status: SpriteData = (
		_layout.get_canvas(ROOT
			+ ("icon_lock"
				if access == Housing.ACCESS_LOCKED
				else "icon_key"))
		if access != Housing.ACCESS_OPEN
		else null
	)
	var status_rect: TextureRect = row_node.get_node(^"Status")
	status_rect.visible = status != null
	if status != null:
		status_rect.texture = status.texture
		status_rect.size = status.texture.get_size()
	(row_node.get_node(^"Likes") as UiText).text = str(int(entry.get("likes", 0)))


func _on_visit(row: int) -> void:
	var index: int = _first + row
	if index < rows.size():
		var entry: Dictionary = rows[index]
		visit_requested.emit(int(entry.get("owner", 0)), int(entry.get("access", 0)), bool(entry.get("own", false)))


func _on_search(typed: String) -> void:
	var wanted: String = typed.strip_edges(false, true)
	var now: int = Time.get_ticks_msec()
	# The name check (housing.md 9: 4-12 letters or digits) and 1 s between searches.
	if not WhisperClient._is_valid_name(wanted) or now - _last_search_ms < SEARCH_GAP_MS:
		return
	_last_search_ms = now
	list_requested.emit(Housing.LIST_SEARCH, wanted)


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_scroll.set_range(
			maxi(rows.size(), ROWS),
			ROWS,
			_first + (1 if click.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1),
		)
		_first = _scroll.first
		_refresh_rows()
		accept_event()
		return
	if click != null and click.button_index == MOUSE_BUTTON_LEFT:
		end_drag()
		if click.pressed:
			try_start_drag(click.position)
		accept_event()
	var motion := event as InputEventMouseMotion
	if drag_to(motion):
		accept_event()
