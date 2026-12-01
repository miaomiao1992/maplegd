## Darkens the whole screen for map changes, like the v83 client's screen tint: brightness 255 shows the
## field as is, 0 is black (0x776E65 fades out, 0x776B64 fades in).
class_name ScreenFade
extends CanvasLayer

## Drawn above the field and everything on it.
const LAYER: int = 100
## Full brightness.
const MAX_BRIGHTNESS: int = 255

var _cover: ColorRect
## The last frame drawn before a map change, shown still while it fades out.
var _still: TextureRect


func _init() -> void:
	layer = LAYER
	_still = TextureRect.new()
	_still.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_still.set_anchors_preset(Control.PRESET_FULL_RECT)
	_still.stretch_mode = TextureRect.STRETCH_SCALE
	_still.visible = false
	add_child(_still)
	_cover = ColorRect.new()
	_cover.color = Color.BLACK
	_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_cover)
	set_brightness(MAX_BRIGHTNESS)


## Shows the screen at [param brightness] (0-255).
func set_brightness(brightness: int) -> void:
	_cover.color.a = 1.0 - clampi(brightness, 0, MAX_BRIGHTNESS) / float(MAX_BRIGHTNESS)
	_cover.visible = brightness < MAX_BRIGHTNESS


## Returns how bright the screen is shown (0-255).
func get_brightness() -> int:
	return roundi((1.0 - _cover.color.a) * MAX_BRIGHTNESS)


## Shows [param frame] still over the field, like the client fading out without updating anything; null
## shows nothing (e.g. when nothing is rendered).
func freeze(frame: Image) -> void:
	_still.texture = ImageTexture.create_from_image(frame) if frame != null else null
	_still.visible = frame != null


## Shows the live field again.
func unfreeze() -> void:
	_still.visible = false
	_still.texture = null
