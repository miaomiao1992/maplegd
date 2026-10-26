## The world map (decomp/spec/ui-windows.md "World map" 38–43, ui-drawing.md "World map"): the image whose spots list
## the current map (Victoria's WorldMap001 over Maple Island's 000), W = image width + 14 by H = image height + 51,
## framed by UI/WorldMap.img "Border/0..7" (corners 7 × 33 / 7 × 18, edges tiled), the "title" at (8, 10), the
## image at (7, 33) and Basic's BtClose at (W − 20, 6), the only control. Each spot of MapList (with a mapNo) is
## drawn as Map/MapHelper.img "worldMap/mapImage/<type>" with its origin on (7 + origin.x + spot.x,
## 33 + origin.y + spot.y), the image's origin added; the current spot gets the "npcPos<type>" ring and the bobbing
## "curPos" above it. Hovering a spot (±⌊iconW / 3⌋) shows "street : map" (a type-2 spot's title) and the map's
## description. It opens at (283, 84) and drags by its top 25 px; it has no region switching. The tooltip is
## [WorldMapToolTip]; no party rows yet. Its scene (res://ui/<client>/WorldMapWindow.tscn, made by
## [method build_extras]) holds the border, title, image, the spots' and markers' layers, the close button and the
## tooltip; [method show_map] sizes the border to the image and fills the spots, and "Markers" holds the animated
## ring and arrow.
class_name WorldMapWindow
extends Control

## The close button was pressed.
signal close_requested

## The current spot's ring (npcPos) is animated at this delay rate: 7× slower than its data.
const RING_DELAY_RATE: int = 7000
const SCENE_NAME: String = "WorldMapWindow"
const FRAME_UI: String = "WorldMap"
const HELPER_UI: String = "MapHelper"
## The images searched for the current map, the deepest first.
const IMAGES: Array[String] = ["WorldMap001", "WorldMap000"]
const IMAGE_AT := Vector2(7, 33)
const TITLE_AT := Vector2(8, 10)
const EXTRA := Vector2(14, 51)
## The box the default position centers.
const DEFAULT_BOX := Vector2(800, 600)
const DRAG_HEIGHT: float = 25.0
const MAX_SPOTS: int = 200
const BORDER_PIECES: int = 8
const IMAGE: NodePath = ^"Image"
const SPOTS: NodePath = ^"Spots"
const MARKERS: NodePath = ^"Markers"
const CLOSE: NodePath = ^"Close"
const TOOL_TIP: NodePath = ^"ToolTip"

## The image shown and the current map.
var image_name: String = ""
var current_map: int = 0

var _image: UiLayoutData
var _frame: UiLayoutData
var _helper: UiLayoutData
## The spots: {"at": Vector2 (window), "type": int, "maps": Array[int], "title": String}.
var _spots: Array[Dictionary] = []
var _current_spot: int = -1
var _placed: bool = false
var _dragging: bool = false
var _drag_offset := Vector2.ZERO
var _tool_tip: WorldMapToolTip
var _close: TextureButton
var _markers: Control
## The current spot's ring and arrow.
var _ring: TextureRect
var _arrow: TextureRect


static func create() -> WorldMapWindow:
	var path: String = UiSceneBuilder.get_scene_path(Assets.root, SCENE_NAME)
	var window: WorldMapWindow
	if ResourceLoader.exists(path):
		window = load(path).instantiate() as WorldMapWindow
	else:
		window = WorldMapWindow.new()
		window.build_extras()
	window._frame = Assets.ui_layout(FRAME_UI)
	window._helper = Assets.ui_layout(HELPER_UI)
	return window


## Adds the window's nodes (saved with its scene): "Border0" … "Border7", the title, the image, the spots' and
## markers' layers, the close button and the tooltip.
func build_extras() -> void:
	var frame: UiLayoutData = Assets.ui_layout(FRAME_UI)
	for index: int in BORDER_PIECES:
		var rect: TextureRect = UiSceneBuilder.make_canvas(frame, "Border/%d" % index)
		rect.name = "Border%d" % index
		add_child(rect)
	var title: TextureRect = UiSceneBuilder.make_canvas(frame, "title")
	title.name = "Title"
	title.position = TITLE_AT
	add_child(title)
	var image := TextureRect.new()
	image.name = String(IMAGE)
	image.position = IMAGE_AT
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(image)
	for layer_name: NodePath in [SPOTS, MARKERS]:
		var layer := Control.new()
		layer.name = String(layer_name)
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(layer)
	var close: TextureButton = UiSceneBuilder.make_state_button(Assets.ui_layout("Basic"), "BtClose")
	close.name = String(CLOSE)
	add_child(close)
	var tool_tip := WorldMapToolTip.new()
	tool_tip.name = String(TOOL_TIP)
	tool_tip.visible = false
	add_child(tool_tip)


## The world map image that lists [param map_id], empty when none does.
static func find_image(map_id: int) -> String:
	for image: String in IMAGES:
		var layout: UiLayoutData = Assets.ui_layout(image)
		if layout == null:
			continue
		for index: int in MAX_SPOTS:
			var prefix: String = "MapList/%d/mapNo/" % index
			if not layout.vectors.has("MapList/%d/spot" % index):
				break
			for slot: int in MAX_SPOTS:
				if not layout.values.has(prefix + str(slot)):
					break
				if int(layout.values[prefix + str(slot)]) == map_id:
					return image
	return ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_close = get_node(CLOSE)
	# Closed through the HUD, which plays WorldmapClose.
	_close.pressed.connect(close_requested.emit)
	_tool_tip = get_node(TOOL_TIP)
	_markers = get_node(MARKERS)
	_ring = _make_marker()
	_arrow = _make_marker()


## Shows image [param shown_image] with [param map_id] as the current map.
func show_map(shown_image: String, map_id: int) -> void:
	image_name = shown_image
	current_map = map_id
	_image = Assets.ui_layout(shown_image)
	var base: SpriteData = _image.get_canvas("BaseImg/0") if _image != null else null
	var base_size: Vector2 = base.texture.get_size() if base != null else Vector2.ZERO
	size = base_size + EXTRA
	_close.position = Vector2(size.x - 20, 6)
	_place_border()
	var image: TextureRect = get_node(IMAGE)
	image.texture = base.texture if base != null else null
	image.size = base_size
	_spots.clear()
	_current_spot = -1
	var origin := Vector2(base.origin) if base != null else Vector2.ZERO
	for index: int in MAX_SPOTS:
		var key: String = "MapList/%d/" % index
		if not _image.vectors.has(key + "spot"):
			break
		var maps: Array[int] = []
		for slot: int in MAX_SPOTS:
			if not _image.values.has(key + "mapNo/%d" % slot):
				break
			maps.append(int(_image.values[key + "mapNo/%d" % slot]))
		var type: int = int(_image.values.get(key + "type", 0))
		if type < 0 or maps.is_empty():
			continue
		if map_id in maps:
			_current_spot = _spots.size()
		_spots.append(
			{
				"at": IMAGE_AT + origin + Vector2(_image.vectors[key + "spot"]),
				"type": type,
				"maps": maps,
				"title": str(_image.values.get(key + "title", "")),
			}
		)
	_place_spots()
	_markers.size = size
	if not _placed:
		_placed = true
		# Centered by default at every resolution (ui.md 11): the client centers an 800 × 600 box, giving (283, 84) at
		# 1366 × 768 whatever the art's size (M).
		position = ((WindowPlacement.get_screen(self) - DEFAULT_BOX) / 2.0).floor()
	visible = true
	_place_markers()


## The border around the image: the corners, and the 1-px edges stretched between them.
func _place_border() -> void:
	var width: float = size.x
	var height: float = size.y
	var areas: Array[Rect2] = [
		Rect2(0, 0, 0, 0),
		Rect2(7, 0, width - 14, 33),
		Rect2(width - 7, 0, 0, 0),
		Rect2(0, 33, 7, height - 51),
		Rect2(width - 7, 33, 7, height - 51),
		Rect2(0, height - 18, 0, 0),
		Rect2(7, height - 18, width - 14, 18),
		Rect2(width - 7, height - 18, 0, 0),
	]
	for index: int in BORDER_PIECES:
		var rect: TextureRect = get_node("Border%d" % index)
		var area: Rect2 = areas[index]
		rect.position = area.position
		# The corners keep their own size; the edges stretch (hidden when there's no room).
		if area.size == Vector2.ZERO:
			rect.size = rect.texture.get_size() if rect.texture != null else Vector2.ZERO
			rect.visible = true
		else:
			rect.size = area.size
			rect.visible = area.size.x > 0 and area.size.y > 0


## One icon per spot, its origin on the spot.
func _place_spots() -> void:
	var layer: Control = get_node(SPOTS)
	for child: Node in layer.get_children():
		child.queue_free()
	for spot: Dictionary in _spots:
		var icon: SpriteData = _helper.get_canvas("worldMap/mapImage/%d" % spot["type"]) if _helper != null else null
		if icon == null:
			continue
		var rect := TextureRect.new()
		rect.texture = icon.texture
		rect.size = icon.texture.get_size()
		rect.position = spot["at"] - Vector2(icon.origin)
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(rect)


func _process(_delta: float) -> void:
	if visible and _current_spot >= 0:
		_place_markers()


func _make_marker() -> TextureRect:
	var marker := TextureRect.new()
	marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_markers.add_child(marker)
	return marker


## The current spot's ring and arrow, animated from the clock.
func _place_markers() -> void:
	_ring.visible = _current_spot >= 0 and _helper != null
	_arrow.visible = _ring.visible
	if not _ring.visible:
		return
	var at: Vector2 = _spots[_current_spot]["at"]
	var now: int = Time.get_ticks_msec()
	# The ring plays at delay rate 7000: 7× its data delays (ui-drawing.md "World map" markers).
	_show_frame(
		_ring,
		_helper.get_animation("worldMap/npcPos%d" % _spots[_current_spot]["type"]),
		at,
		now,
		RING_DELAY_RATE,
	)
	_show_frame(_arrow, _helper.get_animation("worldMap/curPos"), at, now)


## Shows on [param marker] [param animation]'s frame at [param now_ms] with its origin on [param at], its frame times
## scaled by [param delay_rate] / 1000 (Gr2D's Animate delay rate; 1000 plays the data delays).
func _show_frame(
	marker: TextureRect,
	animation: SpriteAnimationData,
	at: Vector2,
	now_ms: int,
	delay_rate: int = 1000,
) -> void:
	marker.visible = animation != null and not animation.frames.is_empty()
	if not marker.visible:
		return
	@warning_ignore("integer_division")
	var frame: SpriteData = QuestWindow._get_frame(animation, now_ms * 1000 / delay_rate)
	marker.texture = frame.texture
	marker.size = frame.texture.get_size()
	marker.position = at - Vector2(frame.origin)


## The spot under [param at] (window), −1 for none: the first in list order within ±⌊iconW / 3⌋.
func get_spot_at(at: Vector2) -> int:
	for index: int in _spots.size():
		var icon: SpriteData = (
			_helper.get_canvas("worldMap/mapImage/%d" % _spots[index]["type"]) if _helper != null else null
		)
		@warning_ignore("integer_division")
		var reach: int = int(icon.texture.get_width()) / 3 if icon != null else 5
		var offset: Vector2 = (at - _spots[index]["at"]).abs()
		if offset.x <= reach and offset.y <= reach:
			return index
	return -1


func _gui_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null:
		if _dragging:
			position = WindowPlacement.drag(self, motion, _drag_offset)
		else:
			_update_tool_tip(motion.position)
		accept_event()
		return
	var click := event as InputEventMouseButton
	if click == null or click.button_index != MOUSE_BUTTON_LEFT:
		return
	accept_event()
	if not click.pressed:
		_dragging = false
	elif click.position.y < DRAG_HEIGHT:
		_dragging = true
		_drag_offset = click.position


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT and _tool_tip != null:
		_tool_tip.visible = false


func _update_tool_tip(at: Vector2) -> void:
	var index: int = get_spot_at(at)
	if index < 0:
		_tool_tip.visible = false
		return
	var spot: Dictionary = _spots[index]
	var data: MapData = Assets.map_data(int(spot["maps"][0]))
	var title: String = spot["title"]
	if title.is_empty() or int(spot["type"]) != 2:
		title = "%s : %s" % [data.street_name, data.map_name] if data != null else title
	var desc: String = data.map_desc if data != null else ""
	if title.is_empty() and desc.is_empty():
		_tool_tip.visible = false
		return
	_tool_tip.show_text(title, desc, get_global_transform() * at)
