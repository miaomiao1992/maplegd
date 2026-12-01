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
##   7), then the NPCs (trunk, transport, eventnpc or npc; then the quest-marked ones), then "user". They are
##   re-placed every 4th logic tick. An NPC's quest mark comes from its first non-empty quest list: startable →
##   startnpc (startnpc2 when every startable quest is 10+ levels below the character), in progress → none (the
##   plain dot), completable → endnpc; event NPCs use the event versions. No live NPC has info/shop, so no "shop"
##   dot shows in CW.
## - Buttons: BtMap (MiniMap.img) at (W − r, y0), Basic's BtMax at (W − r − 14, y0) (disabled in state 0) and BtMin
##   at (W − r − 27, y0) (disabled in state 2); y0 = 6 and r = 42, or 4 and 40 in state 2. Without a minimap both
##   are disabled. The minimap function key cycles 2 → 1 → 0 → 2.
## It opens in state 0 at (10, 10); the "MINI MAP" title (8, 10) shows in states 0 and 1; the whole window but its
## buttons drags it (M). Hovering an NPC dot (x ∈ [px − 7, px + 2), y ∈ [py − 11, py + 1) around its point) shows
## its name and role, a portal dot (x ∈ [px − 8, px + 4), y ∈ [py − 12, py)) its target map's name, except for
## tm 999999999, hideTooltip and the Free Market entrances ([MinimapToolTip]). Not done:
## BtNpc.
## Its scene (res://ui/<client>/MinimapWindow.tscn, made by [method build_extras]) holds the three frames' pieces,
## the title, mark, names (with their shadows), the title bar's texts, the view, the buttons and the tooltip;
## [method _relayout] places and sizes them for the state and map. The view's nodes are made once: the backdrop, the
## margins, the scrolled canvas (one [AtlasTexture] whose region follows the scroll) and a pool of markers, reused and
## hidden when not needed.
class_name MinimapWindow
extends MapleWindow

## The player wants the World Map.
signal world_map_requested

enum State {
	MAX = 0,
	MIN = 1,
	TITLE = 2,
}

const UI_NAME: String = "MiniMap"
const SCENE_NAME: String = "MinimapWindow"
const HELPER_NAME: String = "MapHelper"
const FRAMES: Array[String] = ["MaxMap", "MinMap", "Min"]
## Each 9-slice frame's pieces (MaxMap, MinMap) and the title bar's (Min).
const FRAME_PIECES: Array[String] = ["nw", "n", "ne", "w", "e", "sw", "s", "se"]
const BAR_PIECES: Array[String] = ["w", "c", "e"]
const TITLE: NodePath = ^"Title"
const MARK: NodePath = ^"Mark"
const STREET: NodePath = ^"Street"
const STREET_SHADOW: NodePath = ^"StreetShadow"
const MAP_NAME: NodePath = ^"MapName"
const MAP_NAME_SHADOW: NodePath = ^"MapNameShadow"
const BAR_STREET: NodePath = ^"BarStreet"
const BAR_COLON: NodePath = ^"BarColon"
const BAR_MAP_NAME: NodePath = ^"BarMapName"
const VIEW: NodePath = ^"View"
const BT_MAP: NodePath = ^"BtMap"
const BT_MAX: NodePath = ^"BtMax"
const BT_MIN: NodePath = ^"BtMin"
const TOOL_TIP: NodePath = ^"ToolTip"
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
const BAR_NAME_GAP: int = 5
const BACKDROP := Color(0, 0, 0, 0xA0 / 255.0)
const MARGIN := Color(1, 1, 1, 0x77 / 255.0)
const FONT_SIZE: int = 12
const MARKER_TICKS: int = 4
## Another character with no class.
const OTHER_MARKER: String = "another"
## Portal types that get a marker (visible and scripted-visible).
const MARKED_PORTALS: Array[int] = [2, 7]
const TRANSPORT_NPC: int = 9010022
const EVENT_NPC_FROM: int = 9000000
const EVENT_NPC_TO: int = 9019999
## Ids in the event range that still show the plain npc mark (ui-drawing.md "Minimap").
const EVENT_NPC_EXCEPTIONS: Array[int] = [
	9010009,
	9000040,
	9000041,
	9000072,
	9000073,
	9000074,
	9000075,
	9000076,
	9000077,
	9000078,
	9000079,
	9000080,
	9000082,
]
## A startable quest this many levels below the character is low-level (the startnpc2 mark).
const LOW_LEVEL_GAP: int = 10
## The hover boxes around a marker's point: x from, x to, y from, y to.
const NPC_HOVER := Rect2i(-7, -11, 9, 12)
const PORTAL_HOVER := Rect2i(-8, -12, 12, 12)
const NO_TARGET_MAP: int = 999999999
## Portals whose target never shows: name prefix, or [map id, portal name].
const UNNAMED_PORTAL_PREFIX: String = "market"
const UNNAMED_PORTALS: Array = [[130000200, "st00"], [80002000, "out00"]]

var state: State = State.MAX
var map_data: MapData
## The character's world position (Vector2i).
var get_user_position: Callable = func() -> Vector2i:
	return Vector2i.ZERO
## The other characters in the map: [marker name, world position] each, "another" or a class ("partymaster",
## "party", "friend"; no guilds in CW yet) (ui-drawing.md "Minimap" markers 1 and 3; audit P56-02).
var get_others: Callable = func() -> Array:
	return []
var quests: ClientQuests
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
## The NPC markers: [marker name, world position, template id], plain ones first.
var _npc_markers: Array = []
## Whether NPC template id → hidden in the map (a node hidden in the map's scene): it gets no marker.
var is_npc_hidden: Callable = func(_template_id: int) -> bool:
	return false
var _view: Control
## The view's nodes: the backdrop, the margins beside the canvas, the canvas (its part of the minimap in
## [member _canvas_part]) and the markers (only the first ones a refresh needs show).
var _backdrop: ColorRect
var _left_margin: ColorRect
var _right_margin: ColorRect
var _canvas_rect: TextureRect
var _canvas_part := AtlasTexture.new()
var _markers: Array[TextureRect] = []
var _shown_markers: int = 0
var _bt_map: TextureButton
var _bt_max: TextureButton
var _bt_min: TextureButton
var _tool_tip: MinimapToolTip
## The last hover found a portal (its own tooltip box).
var _hovering_portal: bool = false
## Target map id → its name, for the portal tooltips.
var _map_names: Dictionary[int, String] = { }

var _repaint_queued: bool = false


## Fills the view's nodes at the end of the frame (once, however many changes).
func _queue_repaint() -> void:
	if not _repaint_queued:
		_repaint_queued = true
		_fill_view.call_deferred()


static func create() -> MinimapWindow:
	var window := UiSceneBuilder.instantiate(SCENE_NAME) as MinimapWindow
	if window == null:
		window = MinimapWindow.new()
		window.build_extras()
	window.layout = Assets.ui_layout(UI_NAME)
	window.helper = Assets.ui_layout(HELPER_NAME)
	window.position = FIRST_POSITION
	return window


## Adds the window's nodes (saved with its scene), all placed and sized by [method _relayout].
func build_extras() -> void:
	var art: UiLayoutData = Assets.ui_layout(UI_NAME)
	for frame: String in FRAMES:
		var group := Control.new()
		group.name = frame
		group.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(group)
		for piece: String in (BAR_PIECES if frame == "Min" else FRAME_PIECES):
			var rect: TextureRect = UiSceneBuilder.make_canvas(art, "%s/%s" % [frame, piece])
			rect.name = piece
			group.add_child(rect)
	var title: TextureRect = UiSceneBuilder.make_canvas(art, "title")
	title.name = String(TITLE)
	title.position = TITLE_AT
	add_child(title)
	var mark := TextureRect.new()
	mark.name = String(MARK)
	mark.position = MARK_AT
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(mark)
	for entry: Array in [
		[STREET_SHADOW, true, TITLE_SHADOW],
		[STREET, true, Color.WHITE],
		[MAP_NAME_SHADOW, true, TITLE_SHADOW],
		[MAP_NAME, true, Color.WHITE],
		[BAR_STREET, false, Color.BLACK],
		[BAR_COLON, false, Color.BLACK],
		[BAR_MAP_NAME, false, Color.BLACK],
	]:
		var label := UiText.new()
		label.name = String(entry[0])
		# The title is the real Arial Bold, antialiased, its shadow too (ui-drawing.md Minimap "Title").
		label.font = Assets.ui_font(FONT_SIZE, entry[1], "arial", entry[1])
		label.font_size = FONT_SIZE
		label.color = entry[2]
		add_child(label)
	(get_node(BAR_COLON) as UiText).text = ":"
	var view := Control.new()
	view.name = String(VIEW)
	view.clip_contents = true
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(view)
	var basic: UiLayoutData = Assets.ui_layout("Basic")
	for entry: Array in [[BT_MAP, art, "BtMap"], [BT_MAX, basic, "BtMax"], [BT_MIN, basic, "BtMin"]]:
		var button: TextureButton = UiSceneBuilder.make_state_button(entry[1], entry[2])
		button.name = String(entry[0])
		add_child(button)
	var tool_tip := MinimapToolTip.new()
	tool_tip.name = String(TOOL_TIP)
	tool_tip.visible = false
	add_child(tool_tip)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_view = get_node(VIEW)
	_backdrop = UiNodeCanvas.pooled_rect(_view)
	_left_margin = UiNodeCanvas.pooled_rect(_view)
	_right_margin = UiNodeCanvas.pooled_rect(_view)
	_canvas_rect = UiNodeCanvas.pooled_texture(_view)
	_canvas_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_canvas_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_canvas_rect.texture = _canvas_part
	_bt_map = get_node(BT_MAP)
	_bt_map.pressed.connect(world_map_requested.emit)
	_bt_max = get_node(BT_MAX)
	_bt_max.pressed.connect(
		func() -> void:
			set_state(maxi(state - 1, State.MAX) as State),
	)
	_bt_min = get_node(BT_MIN)
	_bt_min.pressed.connect(
		func() -> void:
			set_state(mini(state + 1, State.TITLE) as State),
	)
	_tool_tip = get_node(TOOL_TIP)
	_relayout()


## Shows map [param data] (its minimap, names, NPCs and portals).
func set_map(data: MapData) -> void:
	map_data = data
	var info: Dictionary = data.info.properties if data != null and data.info != null else { }
	var mark_name: String = str(info.get("mapMark", ""))
	_mark = helper.get_canvas("mark/" + mark_name) if helper != null and mark_name not in ["", "None"] else null
	visible = int(info.get("hideMinimap", 0)) == 0 and int(info.get("miniMapOnOff", 0)) == 0
	refresh_npc_markers()
	_relayout()
	_place_markers()


## A drag step snaps as every window's does, then stays on the screen.
func _get_drag_position(motion: InputEventMouseMotion, grab: Vector2) -> Vector2:
	return _clamp_to_screen(super(motion, grab))


## Keeps [param at] on the screen: the minimap is the only window clamped so (x in 0 .. W − w, y in 0 .. H − h;
## ui.md 9).
func _clamp_to_screen(at: Vector2) -> Vector2:
	var screen: Vector2 = WindowPlacement.get_screen(self)
	return Vector2(clampf(at.x, 0.0, maxf(screen.x - size.x, 0.0)), clampf(at.y, 0.0, maxf(screen.y - size.y, 0.0)))


## The minimap's state (uiOpt4).
func get_saved_option() -> Variant:
	return int(state)


## Takes the saved state [param value] (none saved: the current one stays).
func apply_saved_option(value: Variant) -> void:
	var saved_state: int = int(value) if value != null else state
	if saved_state != state:
		set_state(saved_state as State)


## Changes to [param new_state] (State), saved as the window's uiOpt4 for this resolution.
func set_state(new_state: State) -> void:
	state = new_state
	if get_parent() != null:
		WindowPlacement.save_option(WindowPlacement.Id.MINIMAP, get_saved_option(), WindowPlacement.get_screen(self))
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
		if life.type != LifeData.Type.NPC or life.hidden or bool(is_npc_hidden.call(life.template_id)):
			continue
		var marker: String = _get_quest_marker(life.template_id)
		if marker.is_empty():
			_npc_markers.append([_get_plain_marker(life.template_id), Vector2i(life.x, life.y), life.template_id])
		else:
			marked.append([marker, Vector2i(life.x, life.y), life.template_id])
	_npc_markers.append_array(marked)
	if _view != null:
		_queue_repaint()


## One logic tick: the markers move every 4th.
func tick() -> void:
	_ticks += 1
	if _ticks % MARKER_TICKS == 0:
		_place_markers()


## The quest mark of [param npc_id] (empty for the plain dot): its first non-empty quest list decides.
func _get_quest_marker(npc_id: int) -> String:
	if quests == null:
		return ""
	var lists: Dictionary = quests.get_npc_lists(npc_id)
	var event: String = "event" if _is_event_npc(npc_id) else ""
	var startable: Array = quests.get_shown_startable(lists[ClientQuests.Kind.STARTABLE])
	if not startable.is_empty():
		var level: int = quests.context.level
		var all_low: bool = startable.all(
			func(quest_id: int) -> bool:
				return level >= int(Assets.quest(quest_id).start_check.get("lvmin", 0)) + LOW_LEVEL_GAP,
		)
		return "start%snpc%s" % [event, "2" if all_low else ""]
	if not (lists[ClientQuests.Kind.IN_PROGRESS] as Array).is_empty():
		return ""
	if not (lists[ClientQuests.Kind.COMPLETABLE] as Array).is_empty():
		return "end%snpc" % event
	return ""


func _get_plain_marker(npc_id: int) -> String:
	var npc: NpcData = Assets.npc(npc_id)
	if npc != null and npc.info.has("trunkPut"):
		return "trunk"
	if npc_id == TRANSPORT_NPC:
		return "transport"
	return "eventnpc" if _is_event_npc(npc_id) else "npc"


static func _is_event_npc(npc_id: int) -> bool:
	return npc_id >= EVENT_NPC_FROM and npc_id <= EVENT_NPC_TO and not EVENT_NPC_EXCEPTIONS.has(npc_id)


func _has_npcs() -> bool:
	if map_data == null:
		return false
	for life: LifeData in map_data.life:
		if life.type == LifeData.Type.NPC and not life.hidden:
			return true
	return false


## The window's size, the frame, texts, view and buttons for the shown state.
func _relayout() -> void:
	if layout == null or not is_node_ready():
		return
	var minimap: MinimapData = map_data.minimap if map_data != null else null
	_shown = state if minimap != null else State.TITLE
	var bold: Font = Assets.ui_font(FONT_SIZE, true, "arial", true)
	var street_width: int = _text_width(bold, _street_name())
	var name_width: int = _text_width(bold, _map_name())
	var canvas_size := Vector2i(minimap.canvas.texture.get_size()) if minimap != null else Vector2i.ZERO
	# Clipped from 280 / 150 on (>=; layout_clean.c 1273-1277, Phase 3 audit WUI-01).
	_view_size = Vector2i(
		VIEW_LIMIT.x if canvas_size.x >= VIEW_CLIP_OVER.x else canvas_size.x,
		VIEW_LIMIT.y if canvas_size.y >= VIEW_CLIP_OVER.y else canvas_size.y,
	)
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
	# The rebuild keeps the top-left, then the minimap's clamp (ui.md 9: growing at an edge pushes it in).
	if get_parent() != null:
		position = _clamp_to_screen(position)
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
	_place_frame()
	_place_texts(street_width)
	_queue_repaint()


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
		_axis_scroll(_user.y, minimap.center_y, minimap.height, _view_size.y, minimap.mag),
	)
	_queue_repaint()


## The scroll along one axis: centered on [param user], kept inside the map (the far edge wins).
static func _axis_scroll(user: int, center: int, extent: int, view: int, mag: int) -> int:
	var world_view: int = view << mag
	@warning_ignore("integer_division")
	var start: int = user - world_view / 2
	start = maxi(start, -center)
	start = mini(start, extent - center - world_view)
	return (center + start) >> mag


## Shows the shown state's frame: the 9-slice over the whole window (the view covers its middle), or the Min bar.
func _place_frame() -> void:
	for frame: String in FRAMES:
		(get_node(frame) as Control).visible = frame == FRAMES[_shown]
	var width: int = int(size.x)
	var height: int = int(size.y)
	var frame: String = FRAMES[_shown]
	if _shown == State.TITLE:
		var bar_left: Vector2i = _piece_size("w")
		var bar_right: Vector2i = _piece_size("e")
		_place_piece(frame + "/w", Vector2.ZERO)
		_place_piece(frame + "/c", Vector2(bar_left.x, 0), Vector2(width - bar_left.x - bar_right.x, bar_left.y))
		_place_piece(frame + "/e", Vector2(width - bar_right.x, 0))
		return
	var left: Vector2i = _piece_size("nw")
	var right: Vector2i = _piece_size("ne")
	var bottom: int = _piece_size("sw").y
	_place_piece(frame + "/nw", Vector2(0, 0))
	_place_piece(frame + "/n", Vector2(left.x, 0), Vector2(width - left.x - right.x, left.y))
	_place_piece(frame + "/ne", Vector2(width - right.x, 0))
	_place_piece(frame + "/w", Vector2(0, left.y), Vector2(_piece_size("w").x, height - left.y - bottom))
	_place_piece(
		frame + "/e",
		Vector2(width - _piece_size("e").x, left.y),
		Vector2(_piece_size("e").x, height - left.y - bottom),
	)
	_place_piece(frame + "/sw", Vector2(0, height - bottom))
	_place_piece(
		frame + "/s",
		Vector2(_piece_size("sw").x, height - bottom),
		Vector2(width - _piece_size("sw").x - _piece_size("se").x, bottom),
	)
	_place_piece(frame + "/se", Vector2(width - _piece_size("se").x, height - bottom))


## Puts frame piece [param path] at [param at], at its own size or stretched to [param stretch] (hidden when that's
## empty).
func _place_piece(path: String, at: Vector2, stretch := Vector2.ZERO) -> void:
	var rect: TextureRect = get_node(NodePath(path))
	rect.position = at
	if stretch == Vector2.ZERO:
		rect.visible = true
		rect.size = rect.texture.get_size() if rect.texture != null else Vector2.ZERO
	else:
		rect.visible = stretch.x > 0 and stretch.y > 0
		rect.size = stretch


## The title, mark and names (state 0: white bold with a #52759C shadow 1 px down-right), or the title bar's
## "street : map" (state 2, regular black).
func _place_texts(street_width: int) -> void:
	var framed: bool = _shown != State.TITLE
	(get_node(TITLE) as CanvasItem).visible = framed
	var full: bool = _shown == State.MAX
	var mark: TextureRect = get_node(MARK)
	mark.visible = full and _mark != null
	if _mark != null:
		mark.texture = _mark.texture
		mark.size = _mark.texture.get_size()
	var room := Vector2(MARK_ROOM if _mark != null else 0, 0)
	for entry: Array in [[STREET, STREET_AT, _street_name()], [MAP_NAME, NAME_AT, _map_name()]]:
		var label: UiText = get_node(entry[0])
		var shadow: UiText = get_node(NodePath(String(entry[0]) + "Shadow"))
		for text: UiText in [label, shadow]:
			text.visible = full
			text.text = entry[2]
		label.position = entry[1] + room
		shadow.position = entry[1] + room + Vector2.ONE
	var bar_texts: Array = [[BAR_STREET, 0], [BAR_COLON, street_width], [BAR_MAP_NAME, street_width + BAR_NAME_GAP]]
	for entry: Array in bar_texts:
		var label: UiText = get_node(entry[0])
		label.visible = not framed
		label.position = BAR_STREET_AT + Vector2(entry[1], 0)
	(get_node(BAR_STREET) as UiText).text = _street_name()
	(get_node(BAR_MAP_NAME) as UiText).text = _map_name()


## Fills the view: the backdrop, the margins, the canvas from the scroll, then the markers (the pool's extras hidden).
func _fill_view() -> void:
	_repaint_queued = false
	_shown_markers = 0
	var minimap: MinimapData = map_data.minimap if map_data != null else null
	if minimap == null:
		UiNodeCanvas.hide_from(_view, 0)
		return
	var view_height: float = _view_size.y
	var canvas_left: float = _canvas_x - SIDE
	# The black goes only under the canvas; the white margins lie straight over the world (ui-drawing.md Minimap
	# "The view area").
	UiNodeCanvas.show_rect(_backdrop, Rect2(canvas_left, 0, _view_size.x, view_height), BACKDROP)
	UiNodeCanvas.show_rect(_left_margin, Rect2(0, 0, canvas_left, view_height), MARGIN)
	var canvas_right: float = canvas_left + _view_size.x
	UiNodeCanvas.show_rect(_right_margin, Rect2(canvas_right, 0, _view.size.x - canvas_right, view_height), MARGIN)
	_show_canvas(minimap.canvas.texture, Rect2(canvas_left, 0, _view_size.x, view_height), Rect2(_scroll, _view_size))
	var others: Array = get_others.call()
	for other: Array in others:
		if other[0] == OTHER_MARKER:
			_add_marker(OTHER_MARKER, other[1], minimap)
	for portal: PortalData in map_data.portals:
		if portal.type in MARKED_PORTALS:
			_add_marker("portal", Vector2i(portal.x, portal.y), minimap)
	for other: Array in others:
		if other[0] != OTHER_MARKER:
			_add_marker(other[0], other[1], minimap)
	for marker: Array in _npc_markers:
		_add_marker(marker[0], marker[1], minimap)
	_add_marker("user", _user, minimap)
	for index: int in range(_shown_markers, _markers.size()):
		_markers[index].visible = false


## The [param source] part of [param picture] over [param area] (an atlas frame's part is taken from its sheet), as
## [method UiNodeCanvas.region] draws it.
func _show_canvas(picture: Texture2D, area: Rect2, source: Rect2) -> void:
	var atlas := picture as AtlasTexture
	if atlas != null:
		_canvas_part.atlas = atlas.atlas
		_canvas_part.region = Rect2(atlas.region.position + source.position, source.size)
	else:
		_canvas_part.atlas = picture
		_canvas_part.region = source
	_canvas_rect.flip_h = area.size.x < 0.0
	_canvas_rect.flip_v = area.size.y < 0.0
	_canvas_rect.position = area.position
	_canvas_rect.size = area.size.abs()
	_canvas_rect.visible = true


## Marker [param marker_name] bottom-centered on world point [param world]: the next pooled marker node (one more is
## made when the pool runs out).
func _add_marker(marker_name: String, world: Vector2i, minimap: MinimapData) -> void:
	var texture: Texture2D = _get_marker(marker_name)
	if texture == null:
		return
	var point := (
		Vector2i((world.x + minimap.center_x) >> minimap.mag, (world.y + minimap.center_y) >> minimap.mag) - _scroll
	)
	var marker_size := Vector2i(texture.get_size())
	@warning_ignore("integer_division")
	var at := Vector2i(_canvas_x - SIDE + point.x - marker_size.x / 2, point.y - marker_size.y)
	if _shown_markers == _markers.size():
		_markers.append(UiNodeCanvas.pooled_texture(_view))
	UiNodeCanvas.show_texture(_markers[_shown_markers], texture, Vector2(at))
	_shown_markers += 1


func _get_marker(marker_name: String) -> Texture2D:
	if helper == null:
		return null
	var path: String = "minimap/" + marker_name
	var canvas: SpriteData = helper.get_canvas(path)
	if canvas != null:
		return canvas.texture
	var animation: SpriteAnimationData = helper.get_animation(path)
	return animation.frames[0].texture if animation != null and not animation.frames.is_empty() else null


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT and _tool_tip != null:
		_tool_tip.visible = false


## The tooltip of the dot under [param at] (local), shown next to it; hidden over nothing.
func _update_tool_tip(at: Vector2) -> void:
	var lines: PackedStringArray = _get_hover_lines(Vector2i(at.floor()))
	if lines.is_empty():
		_tool_tip.visible = false
	elif _hovering_portal:
		_tool_tip.show_portal(lines[0], get_global_transform() * at)
	else:
		_tool_tip.show_lines(lines, get_global_transform() * at)


func _get_hover_lines(at: Vector2i) -> PackedStringArray:
	var minimap: MinimapData = map_data.minimap if map_data != null else null
	if minimap == null or _shown == State.TITLE or not Rect2i(Vector2i(SIDE, _top), Vector2i(_view.size)).has_point(at):
		return PackedStringArray()
	var found := PackedStringArray()
	_hovering_portal = false
	for marker: Array in _npc_markers:
		if _hover_box(marker[1], NPC_HOVER, minimap).has_point(at):
			var npc: NpcData = Assets.npc(int(marker[2]))
			if npc != null:
				found = PackedStringArray([npc.npc_name])
				if not npc.role.is_empty():
					found.append(npc.role)
	if not found.is_empty():
		return found
	for portal: PortalData in map_data.portals:
		if (
			portal.type in MARKED_PORTALS
			and _hover_box(Vector2i(portal.x, portal.y), PORTAL_HOVER, minimap).has_point(at)
		):
			var target: String = _get_portal_target(portal)
			if not target.is_empty():
				_hovering_portal = true
				return PackedStringArray([target])
	return found


## The hover box of a marker at world point [param world], in window coordinates.
func _hover_box(world: Vector2i, box: Rect2i, minimap: MinimapData) -> Rect2i:
	var point := (
		Vector2i((world.x + minimap.center_x) >> minimap.mag, (world.y + minimap.center_y) >> minimap.mag) - _scroll
	)
	return Rect2i(Vector2i(_canvas_x + point.x, _top + point.y) + box.position, box.size)


## The name a portal's tooltip shows, empty when it shows none.
func _get_portal_target(portal: PortalData) -> String:
	if (
		portal.target_map == NO_TARGET_MAP or int(portal.properties.get("hideTooltip", 0)) != 0
		or portal.portal_name.begins_with(UNNAMED_PORTAL_PREFIX) or [map_data.id, portal.portal_name] in UNNAMED_PORTALS
	):
		return ""
	if not _map_names.has(portal.target_map):
		var target: MapData = Assets.map_data(portal.target_map)
		_map_names[portal.target_map] = target.map_name if target != null else ""
	return _map_names[portal.target_map]


func _gui_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if drag_to(motion):
		accept_event()
		return
	if motion != null:
		_update_tool_tip(motion.position)
		return
	var click := event as InputEventMouseButton
	if click == null or click.button_index != MOUSE_BUTTON_LEFT:
		return
	accept_event()
	if not click.pressed:
		end_drag()
	else:
		start_drag(click.position)
