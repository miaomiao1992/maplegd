## The minimap (decomp/spec/ui-drawing.md "Minimap"; UI/MiniMap.img, markers from Map/MapHelper.img/minimap):
## three states: 0 the full frame (MaxMap: 72 px top with the map mark and names, 15 px bottom), 1 the small
## frame (MinMap: 29 / 14, no names), 2 the title bar only (Min, 20 tall; always this on a map without a minimap).
## - Sizes: the view is the minimap canvas, clipped per axis to 210 when wider than 280 and to 112 when taller than
##   150. S / M are the street / map name widths in bold Arial 12, k = 40 when state 0 shows a map mark, minW = 175
##   when the map has NPCs (else 142). State 0: W = max(minW, max(viewW, max(S + k, M + k) + 5) + 12), H = viewH + 87;
##   state 1: W = max(minW, viewW + 12), H = viewH + 43; state 2: W = S + M + 90, H = 20. The canvas goes at
##   x = ⌊(W − viewW) / 2⌋, y = the frame's top.
## - The view (clipped to x 6 … W − 6): #000000 α 0xA0 behind the canvas, #FFFFFF α 0x77 on the margins beside it.
##   It scrolls with the character per axis: sx = userX − (viewW << mag) / 2, clamped to ≥ −centerX then to
##   ≤ width − centerX − (viewW << mag); scroll = (centerX + sx) >> mag.
## - Markers sit bottom-centered on ((world + center) >> mag) − scroll, ignoring their origin: portals (types 2 and
##   7), then the NPCs (shop, trunk, transport, eventnpc or npc; then the quest-marked ones), then "user". They are
##   re-placed every 4th logic tick.
## - Buttons: BtMap (MiniMap.img) at (W − r, y0), Basic's BtMax at (W − r − 14, y0) (disabled in state 0) and BtMin
##   at (W − r − 27, y0) (disabled in state 2); y0 = 6 and r = 42, or 4 and 40 in state 2. Without a minimap both
##   are disabled. The minimap function key cycles 2 → 1 → 0 → 2.
## Assumed: it opens in state 0 at (10, 10); the "MINI MAP" title (8, 10) shows in states 0 and 1; the top bar drags
## it; the quest NPC markers map startable → startnpc, in progress → startnpc2, completable → endnpc; "shop" means
## the NPC is in the shop table. Not done: BtMap (no World Map yet), BtNpc, the NPC / portal hover tooltips.
class_name MinimapWindow
extends Control

## The player wants the World Map.
signal world_map_requested

enum State { MAX = 0, MIN = 1, TITLE = 2 }

const UI_NAME: String = "MiniMap"
const HELPER_NAME: String = "MapHelper"
const FRAMES: Array[String] = ["MaxMap", "MinMap", "Min"]
const FIRST_POSITION := Vector2(10, 10)
const VIEW_LIMIT := Vector2i(210, 112)
const VIEW_CLIP_OVER := Vector2i(280, 150)
const MARK_ROOM: int = 40
const MIN_WIDTH_NPCS: int = 175
const MIN_WIDTH: int = 142
const SIDE: int = 6
const TITLE_AT := Vector2(8, 10)
const MARK_AT := Vector2(7, 22)
const STREET_AT := Vector2(11, 27)
const NAME_AT := Vector2(11, 41)
const TITLE_SHADOW := Color8(0x52, 0x75, 0x9C)
const BAR_STREET_AT := Vector2(7, 3)
const BACKDROP := Color(0, 0, 0, 0xA0 / 255.0)
const MARGIN := Color(1, 1, 1, 0x77 / 255.0)
const FONT_SIZE: int = 12
const MARKER_TICKS: int = 4
## Portal types that get a marker (visible and scripted-visible).
const MARKED_PORTALS: Array[int] = [2, 7]
const TRANSPORT_NPC: int = 9010022
const EVENT_NPC_FROM: int = 9000000
const EVENT_NPC_TO: int = 9019999
const QUEST_MARKERS: Array[String] = ["startnpc", "startnpc2", "endnpc"]
const EVENT_QUEST_MARKERS: Array[String] = ["starteventnpc", "starteventnpc2", "endeventnpc"]

var state: State = State.MAX
var map_data: MapData
## The character's world position (Vector2i).
var get_user_position: Callable = func() -> Vector2i: return Vector2i.ZERO
var quests: ClientQuests
## Whether NPC template id → runs a shop.
var has_shop: Callable = func(_npc_id: int) -> bool: return false
var layout: UiLayoutData
var helper: UiLayoutData

var _shown: State = State.TITLE
var _view_size := Vector2i.ZERO
var _canvas_x: int = 0
var _top: int = 0
var _mark: SpriteData
var _scroll := Vector2i.ZERO
var _user := Vector2i.ZERO
var _ticks: int = 0
## The NPC markers: [marker name, world position], plain ones first.
var _npc_markers: Array = []
var _view: Control
var _bt_map: TextureButton
var _bt_max: TextureButton
var _bt_min: TextureButton
var _dragging: bool = false
var _drag_offset := Vector2.ZERO


static func create() -> MinimapWindow:
	var window := MinimapWindow.new()
	window.layout = Assets.ui_layout(UI_NAME)
	window.helper = Assets.ui_layout(HELPER_NAME)
	window.position = FIRST_POSITION
	return window


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_view = Control.new()
	_view.clip_contents = true
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.draw.connect(_draw_view)
	add_child(_view)
	var basic: UiLayoutData = Assets.ui_layout("Basic")
	_bt_map = UiSceneBuilder.make_state_button(layout, "BtMap")
	_bt_map.pressed.connect(world_map_requested.emit)
	add_child(_bt_map)
	_bt_max = UiSceneBuilder.make_state_button(basic, "BtMax")
	_bt_max.pressed.connect(func() -> void: set_state(maxi(state - 1, State.MAX) as State))
	add_child(_bt_max)
	_bt_min = UiSceneBuilder.make_state_button(basic, "BtMin")
	_bt_min.pressed.connect(func() -> void: set_state(mini(state + 1, State.TITLE) as State))
	add_child(_bt_min)
	_relayout()


## Shows map [param data] (its minimap, names, NPCs and portals).
func set_map(data: MapData) -> void:
	map_data = data
	var info: Dictionary = data.info.properties if data != null and data.info != null else {}
	var mark_name: String = str(info.get("mapMark", ""))
	_mark = helper.get_canvas("mark/" + mark_name) if helper != null and mark_name not in ["", "None"] else null
	visible = int(info.get("hideMinimap", 0)) == 0 and int(info.get("miniMapOnOff", 0)) == 0
	refresh_npc_markers()
	_relayout()
	_place_markers()


## Changes to [param new_state] (State).
func set_state(new_state: State) -> void:
	state = new_state
	_relayout()
	_place_markers()


## The minimap key: 2 → 1 → 0 → 2.
func cycle_state() -> void:
	set_state(State.TITLE if state == State.MAX else (state - 1) as State)


## Re-picks the NPC markers (quest marks change with the records).
func refresh_npc_markers() -> void:
	_npc_markers.clear()
	if map_data == null:
		return
	var marked: Array = []
	for life: LifeData in map_data.life:
		if life.type != LifeData.Type.NPC or life.hidden:
			continue
		var marker: String = _get_quest_marker(life.template_id)
		if marker.is_empty():
			_npc_markers.append([_get_plain_marker(life.template_id), Vector2i(life.x, life.y)])
		else:
			marked.append([marker, Vector2i(life.x, life.y)])
	_npc_markers.append_array(marked)
	if _view != null:
		_view.queue_redraw()


## One logic tick: the markers move every 4th.
func tick() -> void:
	_ticks += 1
	if _ticks % MARKER_TICKS == 0:
		_place_markers()


func _get_quest_marker(npc_id: int) -> String:
	var icon: int = quests.get_npc_icon(npc_id) if quests != null else -1
	if icon < 0 or icon >= QUEST_MARKERS.size():
		return ""
	return (EVENT_QUEST_MARKERS if _is_event_npc(npc_id) else QUEST_MARKERS)[icon]


func _get_plain_marker(npc_id: int) -> String:
	if has_shop.call(npc_id):
		return "shop"
	var npc: NpcData = Assets.npc(npc_id)
	if npc != null and npc.info.has("trunkPut"):
		return "trunk"
	if npc_id == TRANSPORT_NPC:
		return "transport"
	return "eventnpc" if _is_event_npc(npc_id) else "npc"


static func _is_event_npc(npc_id: int) -> bool:
	return npc_id >= EVENT_NPC_FROM and npc_id <= EVENT_NPC_TO


func _has_npcs() -> bool:
	if map_data == null:
		return false
	for life: LifeData in map_data.life:
		if life.type == LifeData.Type.NPC and not life.hidden:
			return true
	return false


## The window's size, the view and the buttons for the shown state.
func _relayout() -> void:
	if layout == null or not is_node_ready():
		return
	var minimap: MinimapData = map_data.minimap if map_data != null else null
	_shown = state if minimap != null else State.TITLE
	var bold: Font = Assets.ui_font(FONT_SIZE, true)
	var street_width: int = _text_width(bold, _street_name())
	var name_width: int = _text_width(bold, _map_name())
	var canvas_size := Vector2i(minimap.canvas.texture.get_size()) if minimap != null else Vector2i.ZERO
	_view_size = Vector2i(VIEW_LIMIT.x if canvas_size.x > VIEW_CLIP_OVER.x else canvas_size.x,
			VIEW_LIMIT.y if canvas_size.y > VIEW_CLIP_OVER.y else canvas_size.y)
	var min_width: int = MIN_WIDTH_NPCS if _has_npcs() else MIN_WIDTH
	var window_size := Vector2i.ZERO
	match _shown:
		State.MAX:
			var room: int = MARK_ROOM if _mark != null else 0
			window_size.x = maxi(min_width, maxi(_view_size.x, maxi(street_width + room, name_width + room) + 5) + 12)
		State.MIN:
			window_size.x = maxi(min_width, _view_size.x + 12)
		State.TITLE:
			window_size = Vector2i(street_width + name_width + 90, 20)
	if _shown != State.TITLE:
		_top = _piece_size("nw").y
		window_size.y = _view_size.y + _top + _piece_size("sw").y
	@warning_ignore("integer_division")
	_canvas_x = (window_size.x - _view_size.x) / 2
	size = window_size
	_view.visible = _shown != State.TITLE
	_view.position = Vector2(SIDE, _top)
	_view.size = Vector2(window_size.x - 2 * SIDE, _view_size.y)
	var y0: int = 4 if _shown == State.TITLE else 6
	var right: int = 40 if _shown == State.TITLE else 42
	_bt_map.position = Vector2(window_size.x - right, y0)
	_bt_max.position = Vector2(window_size.x - right - 14, y0)
	_bt_min.position = Vector2(window_size.x - right - 27, y0)
	_bt_max.disabled = minimap == null or _shown == State.MAX
	_bt_min.disabled = minimap == null or _shown == State.TITLE
	queue_redraw()


func _piece_size(piece: String) -> Vector2i:
	var canvas: SpriteData = layout.get_canvas("%s/%s" % [FRAMES[_shown], piece])
	return Vector2i(canvas.texture.get_size()) if canvas != null else Vector2i.ZERO


func _street_name() -> String:
	return map_data.street_name if map_data != null else ""


func _map_name() -> String:
	return map_data.map_name if map_data != null else ""


static func _text_width(font: Font, text: String) -> int:
	return roundi(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x) if font != null else 0


## Follows the character: the view's scroll and the markers.
func _place_markers() -> void:
	var minimap: MinimapData = map_data.minimap if map_data != null else null
	if minimap == null or not is_node_ready():
		return
	_user = get_user_position.call()
	_scroll = Vector2i(
			_axis_scroll(_user.x, minimap.center_x, minimap.width, _view_size.x, minimap.mag),
			_axis_scroll(_user.y, minimap.center_y, minimap.height, _view_size.y, minimap.mag))
	_view.queue_redraw()


## The scroll along one axis: centered on [param user], kept inside the map (the far edge wins).
static func _axis_scroll(user: int, center: int, extent: int, view: int, mag: int) -> int:
	var world_view: int = view << mag
	@warning_ignore("integer_division")
	var start: int = user - world_view / 2
	start = maxi(start, -center)
	start = mini(start, extent - center - world_view)
	return (center + start) >> mag


func _draw() -> void:
	if layout == null:
		return
	if _shown == State.TITLE:
		_draw_title_bar()
		return
	_draw_frame(FRAMES[_shown])
	_draw_canvas("title", TITLE_AT)
	if _shown != State.MAX:
		return
	var room: float = 0.0
	if _mark != null:
		draw_texture(_mark.texture, MARK_AT)
		room = MARK_ROOM
	var bold: Font = Assets.ui_font(FONT_SIZE, true)
	_draw_shadowed(bold, _street_name(), STREET_AT + Vector2(room, 0))
	_draw_shadowed(bold, _map_name(), NAME_AT + Vector2(room, 0))


## The 9-slice frame [param frame] over the whole window (the view covers its middle).
func _draw_frame(frame: String) -> void:
	var left: Vector2i = _piece_size("nw")
	var right: Vector2i = _piece_size("ne")
	var bottom: int = _piece_size("sw").y
	var width: int = int(size.x)
	var height: int = int(size.y)
	_draw_canvas(frame + "/nw", Vector2(0, 0))
	_draw_canvas(frame + "/n", Vector2(left.x, 0), Vector2(width - left.x - right.x, left.y))
	_draw_canvas(frame + "/ne", Vector2(width - right.x, 0))
	_draw_canvas(frame + "/w", Vector2(0, left.y), Vector2(_piece_size("w").x, height - left.y - bottom))
	_draw_canvas(frame + "/e", Vector2(width - _piece_size("e").x, left.y),
			Vector2(_piece_size("e").x, height - left.y - bottom))
	_draw_canvas(frame + "/sw", Vector2(0, height - bottom))
	_draw_canvas(frame + "/s", Vector2(_piece_size("sw").x, height - bottom),
			Vector2(width - _piece_size("sw").x - _piece_size("se").x, bottom))
	_draw_canvas(frame + "/se", Vector2(width - _piece_size("se").x, height - bottom))


## State 2: the Min bar with "street : map" in regular black Arial 12.
func _draw_title_bar() -> void:
	var left: Vector2i = _piece_size("w")
	var right: Vector2i = _piece_size("e")
	_draw_canvas("Min/w", Vector2.ZERO)
	_draw_canvas("Min/c", Vector2(left.x, 0), Vector2(size.x - left.x - right.x, left.y))
	_draw_canvas("Min/e", Vector2(size.x - right.x, 0))
	var font: Font = Assets.ui_font(FONT_SIZE)
	var street_width: int = _text_width(Assets.ui_font(FONT_SIZE, true), _street_name())
	_draw_text(font, _street_name(), BAR_STREET_AT, Color.BLACK)
	_draw_text(font, ":", BAR_STREET_AT + Vector2(street_width, 0), Color.BLACK)
	_draw_text(font, _map_name(), BAR_STREET_AT + Vector2(street_width + 5, 0), Color.BLACK)


## The view: the backdrop, the margins, the canvas from the scroll, then the markers.
func _draw_view() -> void:
	var minimap: MinimapData = map_data.minimap if map_data != null else null
	if minimap == null:
		return
	var view_height: float = _view_size.y
	var canvas_left: float = _canvas_x - SIDE
	_view.draw_rect(Rect2(Vector2.ZERO, _view.size), BACKDROP)
	_view.draw_rect(Rect2(0, 0, canvas_left, view_height), MARGIN)
	var canvas_right: float = canvas_left + _view_size.x
	_view.draw_rect(Rect2(canvas_right, 0, _view.size.x - canvas_right, view_height), MARGIN)
	_view.draw_texture_rect_region(minimap.canvas.texture, Rect2(canvas_left, 0, _view_size.x, view_height),
			Rect2(_scroll, _view_size))
	for portal: PortalData in map_data.portals:
		if portal.type in MARKED_PORTALS:
			_draw_marker("portal", Vector2i(portal.x, portal.y), minimap)
	for marker: Array in _npc_markers:
		_draw_marker(marker[0], marker[1], minimap)
	_draw_marker("user", _user, minimap)


## Marker [param marker_name] bottom-centered on world point [param world].
func _draw_marker(marker_name: String, world: Vector2i, minimap: MinimapData) -> void:
	var texture: Texture2D = _get_marker(marker_name)
	if texture == null:
		return
	var point := Vector2i((world.x + minimap.center_x) >> minimap.mag, (world.y + minimap.center_y) >> minimap.mag) \
			- _scroll
	var marker_size := Vector2i(texture.get_size())
	@warning_ignore("integer_division")
	var at := Vector2i(_canvas_x - SIDE + point.x - marker_size.x / 2, point.y - marker_size.y)
	_view.draw_texture(texture, Vector2(at))


func _get_marker(marker_name: String) -> Texture2D:
	if helper == null:
		return null
	var path: String = "minimap/" + marker_name
	var canvas: SpriteData = helper.get_canvas(path)
	if canvas != null:
		return canvas.texture
	var animation: SpriteAnimationData = helper.get_animation(path)
	return animation.frames[0].texture if animation != null and not animation.frames.is_empty() else null


func _draw_canvas(path: String, at: Vector2, stretch := Vector2.ZERO) -> void:
	var canvas: SpriteData = layout.get_canvas(path)
	if canvas == null:
		return
	if stretch == Vector2.ZERO:
		draw_texture(canvas.texture, at)
	elif stretch.x > 0 and stretch.y > 0:
		draw_texture_rect(canvas.texture, Rect2(at, stretch), false)


func _draw_shadowed(font: Font, text: String, at: Vector2) -> void:
	_draw_text(font, text, at + Vector2.ONE, TITLE_SHADOW)
	_draw_text(font, text, at, Color.WHITE)


func _draw_text(font: Font, text: String, at: Vector2, color: Color) -> void:
	if font != null:
		draw_string(font, at + Vector2(0, font.get_ascent(FONT_SIZE)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE,
				color)


func _gui_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null and _dragging:
		position = (position + motion.position - _drag_offset).round()
		accept_event()
		return
	var click := event as InputEventMouseButton
	if click == null or click.button_index != MOUSE_BUTTON_LEFT:
		return
	accept_event()
	if not click.pressed:
		_dragging = false
	elif click.position.y < (size.y if _shown == State.TITLE else float(_top)):
		_dragging = true
		_drag_offset = click.position
