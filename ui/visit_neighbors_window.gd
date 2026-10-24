## Visit Neighbors (decomp/spec/housing.md 9; UI/Housing.img/VisitNeighbors, 340 × 293): tabs Random / Social /
## Search (107 px each from (10, 23)); Random and Social show the guide "Visit the Home and leave a Like!" (Arial 12
## #24476B) at (31, 58) with the heart at (11, 58), Search the search box at (9, 55) with its edit (29, 58)–(156, 70),
## 12 characters, Enter searching (1 s apart). Rows in (9, 83)–(311, 276), 5 shown, 39 px apart (34 + entityMargin 5),
## a VScr4 bar at (316, 83): the owner's citizenship badge centered at (18, 18), the home name (41, 1) Arial 12 black,
## the owner (41, 19) #24476B, the lock / key icon at (255, 4), the heart and likes at (266, 19), Visit (273, 3)
## (disabled for Locked unless it is your own house). Opening asks for the Random list; the close button at (321, 7).
class_name VisitNeighborsWindow
extends Control

signal list_requested(list: int, wanted: String)
signal visit_requested(owner: int, access: int, own: bool)
signal close_requested

const UI_NAME: String = "Housing"
const ROOT: String = "VisitNeighbors/"
const TAB_WIDTH: float = 107.0
const ROWS: int = 5
const ROW_PITCH: float = 39.0
const TEXT_COLOR := Color8(0x24, 0x47, 0x6B)
const GUIDE: String = "Visit the Home and leave a Like!"
const SEARCH_GAP_MS: int = 1000
const LIKE_SHIFT := Vector2(-8, 0)
const DRAG_HEIGHT: float = 20.0

var tab: int = ServerHousing.LIST_RANDOM
var rows: Array = []
var _layout: UiLayoutData
var _layer: Control
var _scroll: UiScrollBar
var _first: int = 0
var _search: LineEdit
var _visit_buttons: Array[TextureButton] = []
var _last_search_ms: int = -SEARCH_GAP_MS
var _grab: Variant = null


static func create() -> VisitNeighborsWindow:
	return VisitNeighborsWindow.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_layout = Assets.ui_layout(UI_NAME)
	if _layout == null:
		return
	var background: TextureRect = UiSceneBuilder.make_canvas(_layout, ROOT + "backgrnd")
	add_child(background)
	size = background.size
	_layer = Control.new()
	_layer.size = size
	_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.draw.connect(_draw_window)
	add_child(_layer)
	_scroll = UiScrollBar.new()
	_scroll.pieces = "VScr4"
	_scroll.position = Vector2(_layout.get_vector(ROOT + "scroll:entityscroll/lt"))
	_scroll.size = Vector2(15, int(_layout.get_value(ROOT + "scroll:entityscroll/length", 193)))
	_scroll.scrolled.connect(func(first: int) -> void:
		_first = first
		_refresh_rows())
	add_child(_scroll)
	var entity_lt := Vector2(_layout.get_vector(ROOT + "vector:entity_lt"))
	for row: int in ROWS:
		var button: TextureButton = UiSceneBuilder.make_state_button(_layout, ROOT + "entity/btVisit")
		button.position = entity_lt + Vector2(0, ROW_PITCH * row) + Vector2(_layout.get_vector(ROOT + "entity/posVisitButton"))
		Hud.add_button_sounds(button)
		button.pressed.connect(_on_visit.bind(row))
		add_child(button)
		_visit_buttons.append(button)
	_search = RoomChatLog.make_input(12)
	var search_lt := Vector2(_layout.get_vector(ROOT + "edit:search/lt"))
	_search.position = search_lt + Vector2(0, -2)
	_search.size = Vector2(_layout.get_vector(ROOT + "edit:search/rb")) - search_lt + Vector2(0, 4)
	_search.text_submitted.connect(_on_search)
	add_child(_search)
	var close: TextureButton = UiSceneBuilder.make_state_button(Assets.ui_layout("Basic"), "BtClose")
	close.position = Vector2(_layout.get_vector(ROOT + "vector:exitbutton"))
	Hud.add_button_sounds(close)
	close.pressed.connect(func() -> void: close_requested.emit())
	add_child(close)
	_show_tab(ServerHousing.LIST_RANDOM)


## The server's list [param list]: shown when that tab is open.
func set_rows(list: int, new_rows: Array) -> void:
	if list != tab:
		return
	rows = new_rows
	_first = 0
	_refresh_rows()


func _show_tab(index: int) -> void:
	tab = index
	rows = []
	_search.visible = tab == ServerHousing.LIST_SEARCH
	_search.text = ""
	# Random on opening; Social is the server's in CW (the clone asks for it too).
	if tab != ServerHousing.LIST_SEARCH:
		list_requested.emit(tab, "")
	_refresh_rows()


func _refresh_rows() -> void:
	_scroll.set_range(maxi(rows.size(), ROWS), ROWS, _first)
	_first = _scroll.first
	for row: int in ROWS:
		var index: int = _first + row
		var button: TextureButton = _visit_buttons[row]
		button.visible = index < rows.size()
		if button.visible:
			var entry: Dictionary = rows[index]
			button.disabled = int(entry.get("access", 0)) == ServerHousing.ACCESS_LOCKED and not bool(entry.get("own", false))
	_layer.queue_redraw()


func _draw_window() -> void:
	var font: Font = Assets.ui_font(12)
	if font == null:
		return
	var tab_lt := Vector2(_layout.get_vector(ROOT + "tab:category/lt"))
	for index: int in 3:
		var state: String = "selected" if index == tab else "normal"
		var canvas: SpriteData = _layout.get_canvas(ROOT + "tab:category/%s/%d" % [state, index])
		if canvas != null:
			_layer.draw_texture(canvas.texture, tab_lt + Vector2(TAB_WIDTH * index, 23.0 - canvas.texture.get_height()))
	if tab == ServerHousing.LIST_SEARCH:
		var box: SpriteData = _layout.get_canvas(ROOT + "layer:search")
		if box != null:
			_layer.draw_texture(box.texture, -Vector2(box.origin))
	else:
		var heart: SpriteData = _layout.get_canvas(ROOT + "layer:icon_like1")
		if heart != null:
			_layer.draw_texture(heart.texture, -Vector2(heart.origin))
		_text(font, GUIDE, Vector2(_layout.get_vector(ROOT + "vector:guide")), TEXT_COLOR, 12)
	var entity_lt := Vector2(_layout.get_vector(ROOT + "vector:entity_lt"))
	for row: int in ROWS:
		var index: int = _first + row
		if index >= rows.size():
			continue
		var entry: Dictionary = rows[index]
		var at: Vector2 = entity_lt + Vector2(0, ROW_PITCH * row)
		var badges: UiLayoutData = Assets.ui_layout("Citizenship")
		var badge: SpriteData = badges.get_canvas("badge/%d" % maxi(int(entry.get("badge", 1)) - 1, 0)) \
				if badges != null else null
		if badge != null:
			_layer.draw_texture(badge.texture, (at + Vector2(_layout.get_vector(ROOT + "entity/posBadge"))
					- badge.texture.get_size() / 2.0).floor())
		_text(font, str(entry.get("home_name", "")), at + Vector2(_layout.get_vector(ROOT + "entity/posHouseName")),
				Color.BLACK, 12)
		_text(font, str(entry.get("resident_name", "")), at + Vector2(_layout.get_vector(ROOT + "entity/posUserName")),
				TEXT_COLOR, 12)
		var access: int = int(entry.get("access", ServerHousing.ACCESS_OPEN))
		var status: SpriteData = _layout.get_canvas(ROOT + ("icon_lock" if access == ServerHousing.ACCESS_LOCKED
				else "icon_key")) if access != ServerHousing.ACCESS_OPEN else null
		if status != null:
			_layer.draw_texture(status.texture, at + Vector2(_layout.get_vector(ROOT + "entity/posStatus")))
		# The count sits 8 px left of posLikeNumber with the heart 3 px before it (measured on the live screenshot).
		var like_at: Vector2 = at + Vector2(_layout.get_vector(ROOT + "entity/posLikeNumber")) + LIKE_SHIFT
		var heart: SpriteData = _layout.get_canvas(ROOT + "icon_like0")
		if heart != null:
			_layer.draw_texture(heart.texture, like_at + Vector2(-heart.texture.get_width() - 3, 3))
		_text(font, str(int(entry.get("likes", 0))), like_at, Color.BLACK, 12)


func _text(font: Font, text: String, at: Vector2, color: Color, font_size: int) -> void:
	_layer.draw_string(font, at + Vector2(0, font.get_ascent(font_size)), text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			font_size, color)


func _on_visit(row: int) -> void:
	var index: int = _first + row
	if index < rows.size():
		var entry: Dictionary = rows[index]
		visit_requested.emit(int(entry.get("owner", 0)), int(entry.get("access", 0)), bool(entry.get("own", false)))


func _on_search(typed: String) -> void:
	var wanted: String = typed.strip_edges(false, true)
	var now: int = Time.get_ticks_msec()
	if wanted.is_empty() or now - _last_search_ms < SEARCH_GAP_MS:
		return
	_last_search_ms = now
	list_requested.emit(ServerHousing.LIST_SEARCH, wanted)


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_scroll.set_range(maxi(rows.size(), ROWS), ROWS, _first + (1 if click.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1))
		_first = _scroll.first
		_refresh_rows()
		accept_event()
		return
	if click != null and click.button_index == MOUSE_BUTTON_LEFT:
		_grab = null
		if click.pressed:
			var tab_lt := Vector2(_layout.get_vector(ROOT + "tab:category/lt"))
			var tab_rb := Vector2(_layout.get_vector(ROOT + "tab:category/rb"))
			if Rect2(tab_lt, tab_rb - tab_lt).has_point(click.position):
				var picked: int = clampi(int((click.position.x - tab_lt.x) / TAB_WIDTH), 0, 2)
				if picked != tab:
					Sfx.play(self, "UI/Tab")
					_show_tab(picked)
			elif click.position.y < DRAG_HEIGHT:
				_grab = click.position
		accept_event()
	var motion := event as InputEventMouseMotion
	if motion != null and _grab != null:
		position = WindowPlacement.drag(self, motion, _grab)
		accept_event()
