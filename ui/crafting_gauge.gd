## The craft gauge over the crafting character (ui-windows.md 84 "Crafting"; UI/Crafting.img/Guage): Guage/1's
## frame at −origin with its 1 × 5 fill stretched across the inside (x 2-39, y 3; assumed) to [member progress], and
## once full Guage/2's glowing frame and fill, shown flashCount times for flashTime ms (WZ 1 / 300; M: which bar is
## which). Its position is the top of the character's head (assumed). Its scene
## (res://ui/<client>/CraftingGauge.tscn, made by [method build_extras]) holds the frame and the fill.
class_name CraftingGauge
extends Control

const UI_NAME: String = "Crafting"
const SCENE_NAME: String = "CraftingGauge"
const FILL_AT := Vector2(2, 3)
const FILL_WIDTH: float = 38.0
const FRAME: NodePath = ^"Frame"
const FILL: NodePath = ^"Fill"

## 0 … 1.
var progress: float = 0.0:
	set(value):
		progress = value
		_update()

var _layout: UiLayoutData


static func create() -> CraftingGauge:
	var path: String = UiSceneBuilder.get_scene_path(Assets.root, SCENE_NAME)
	if ResourceLoader.exists(path):
		return load(path).instantiate() as CraftingGauge
	var gauge := CraftingGauge.new()
	gauge.build_extras()
	return gauge


## Adds the gauge's nodes (saved with its scene): the frame and the stretched fill.
func build_extras() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 10
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	if layout == null:
		return
	var frame: TextureRect = UiSceneBuilder.make_canvas(layout, "Guage/1/graduation")
	frame.name = String(FRAME)
	add_child(frame)
	var fill: TextureRect = UiSceneBuilder.make_canvas(layout, "Guage/1/gauge")
	fill.name = String(FILL)
	var inner: SpriteData = layout.get_canvas("Guage/1/graduation")
	if inner != null:
		fill.position = -Vector2(inner.origin) + FILL_AT
	add_child(fill)


func _ready() -> void:
	_layout = Assets.ui_layout(UI_NAME)
	_update()


func _update() -> void:
	if _layout == null or not is_node_ready():
		return
	var done: bool = progress >= 1.0
	var frame: SpriteData = _layout.get_canvas("Guage/%d/graduation" % (2 if done else 1))
	var fill: SpriteData = _layout.get_canvas("Guage/%d/gauge" % (2 if done else 1))
	var frame_rect: TextureRect = get_node(FRAME)
	var fill_rect: TextureRect = get_node(FILL)
	frame_rect.visible = frame != null and fill != null
	fill_rect.visible = frame_rect.visible
	if not frame_rect.visible:
		return
	frame_rect.texture = frame.texture
	frame_rect.position = -Vector2(frame.origin)
	frame_rect.size = frame.texture.get_size()
	var width: float = floorf(FILL_WIDTH * clampf(progress, 0.0, 1.0))
	fill_rect.visible = width > 0.0
	fill_rect.texture = fill.texture
	fill_rect.size = Vector2(width, fill.texture.get_height())
