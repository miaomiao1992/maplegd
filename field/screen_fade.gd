## Darkens the whole screen for map changes, like the v83 client's screen tint: brightness 255 shows the
## field as is, 0 is black (0x776E65 fades out, 0x776B64 fades in).
class_name ScreenFade
extends CanvasLayer

## Drawn above the field and everything on it.
const LAYER: int = 100
## Full brightness.
const MAX_BRIGHTNESS: int = 255

var _cover: ColorRect


func _init() -> void:
	layer = LAYER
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
