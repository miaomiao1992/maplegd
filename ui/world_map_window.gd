## The world map (decomp/spec/ui-windows.md "World map" 38–43, ui-drawing.md "World map"): the image whose spots list
## the current map (Victoria's WorldMap001 over Maple Island's 000), W = image width + 14 by H = image height + 51,
## framed by UI/WorldMap.img "Border/0..7" (corners 7 × 33 / 7 × 18, edges tiled), the "title" at (8, 10), the
## image at (7, 33) and Basic's BtClose at (W − 20, 6), the only control. Each spot of MapList (with a mapNo) is
## drawn as Map/MapHelper.img "worldMap/mapImage/<type>" with its origin on (7 + origin.x + spot.x,
## 33 + origin.y + spot.y), the image's origin added; the current spot gets the "npcPos<type>" ring and the bobbing
## "curPos" above it. Hovering a spot (±⌊iconW / 3⌋) shows "street : map" (a type-2 spot's title) and the map's
## description. It opens at (283, 84) and drags by its top 25 px; it has no region switching. The tooltip is
## [WorldMapToolTip]; no party rows yet.
class_name WorldMapWindow
extends Control

## The close button was pressed.
signal close_requested

## The current spot's ring (npcPos) is animated at this delay rate: 7× slower than its data.
const RING_DELAY_RATE: int = 7000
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


static func create() -> WorldMapWindow:
	var window := WorldMapWindow.new()
	window._frame = Assets.ui_layout(FRAME_UI)
	window._helper = Assets.ui_layout(HELPER_UI)
	return window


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
	_close = UiSceneBuilder.make_state_button(Assets.ui_layout("Basic"), "BtClose")
	# Closed through the HUD, which plays WorldmapClose.
	_close.pressed.connect(close_requested.emit)
	add_child(_close)
	_tool_tip = WorldMapToolTip.new()
	_tool_tip.visible = false
	add_child(_tool_tip)


## Shows image [param shown_image] with [param map_id] as the current map.
func show_map(shown_image: String, map_id: int) -> void:
	image_name = shown_image
	current_map = map_id
	_image = Assets.ui_layout(shown_image)
	var base: SpriteData = _image.get_canvas("BaseImg/0") if _image != null else null
	var base_size: Vector2 = base.texture.get_size() if base != null else Vector2.ZERO
	size = base_size + EXTRA
	_close.position = Vector2(size.x - 20, 6)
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
		_spots.append({"at": IMAGE_AT + origin + Vector2(_image.vectors[key + "spot"]), "type": type, "maps": maps,
				"title": str(_image.values.get(key + "title", ""))})
	if not _placed:
		_placed = true
		# Centered by default at every resolution (ui.md 11): the client centers an 800 × 600 box, giving (283, 84) at
		# 1366 × 768 whatever the art's size (M).
		position = ((WindowPlacement.get_screen(self) - DEFAULT_BOX) / 2.0).floor()
	visible = true
	queue_redraw()


func _process(_delta: float) -> void:
	if visible and _current_spot >= 0:
		queue_redraw()


func _draw() -> void:
	if _frame == null or _image == null:
		return
	var width: float = size.x
	var height: float = size.y
	_draw_piece(_frame, "Border/0", Vector2.ZERO)
	_draw_piece(_frame, "Border/2", Vector2(width - 7, 0))
	_draw_piece(_frame, "Border/5", Vector2(0, height - 18))
	_draw_piece(_frame, "Border/7", Vector2(width - 7, height - 18))
	_draw_strip("Border/1", Rect2(7, 0, width - 14, 33))
	_draw_strip("Border/6", Rect2(7, height - 18, width - 14, 18))
	_draw_strip("Border/3", Rect2(0, 33, 7, height - 51))
	_draw_strip("Border/4", Rect2(width - 7, 33, 7, height - 51))
	_draw_piece(_frame, "title", TITLE_AT)
	_draw_piece(_image, "BaseImg/0", IMAGE_AT)
	for spot: Dictionary in _spots:
		var icon: SpriteData = _helper.get_canvas("worldMap/mapImage/%d" % spot["type"]) if _helper != null else null
		if icon != null:
			draw_texture(icon.texture, spot["at"] - Vector2(icon.origin))
	if _current_spot < 0 or _helper == null:
		return
	var at: Vector2 = _spots[_current_spot]["at"]
	var now: int = Time.get_ticks_msec()
	# The ring plays at delay rate 7000: 7× its data delays (ui-drawing.md "World map" markers).
	_draw_frame(_helper.get_animation("worldMap/npcPos%d" % _spots[_current_spot]["type"]), at, now, RING_DELAY_RATE)
	_draw_frame(_helper.get_animation("worldMap/curPos"), at, now)


## [param animation]'s frame at [param now_ms] with its origin on [param at], its frame times scaled by
## [param delay_rate] / 1000 (Gr2D's Animate delay rate; 1000 plays the data delays).
func _draw_frame(animation: SpriteAnimationData, at: Vector2, now_ms: int, delay_rate: int = 1000) -> void:
	if animation == null or animation.frames.is_empty():
		return
	@warning_ignore("integer_division")
	var frame: SpriteData = QuestWindow._get_frame(animation, now_ms * 1000 / delay_rate)
	draw_texture(frame.texture, at - Vector2(frame.origin))


func _draw_piece(layout: UiLayoutData, path: String, at: Vector2) -> void:
	var canvas: SpriteData = layout.get_canvas(path)
	if canvas != null:
		draw_texture(canvas.texture, at)


## A 1-px border piece stretched over [param area].
func _draw_strip(path: String, area: Rect2) -> void:
	var canvas: SpriteData = _frame.get_canvas(path)
	if canvas != null and area.size.x > 0 and area.size.y > 0:
		draw_texture_rect(canvas.texture, area, false)


## The spot under [param at] (window), −1 for none: the first in list order within ±⌊iconW / 3⌋.
func get_spot_at(at: Vector2) -> int:
	for index: int in _spots.size():
		var icon: SpriteData = _helper.get_canvas("worldMap/mapImage/%d" % _spots[index]["type"]) if _helper != null \
				else null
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
