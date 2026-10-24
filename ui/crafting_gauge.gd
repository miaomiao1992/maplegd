## The craft gauge over the crafting character (ui-windows.md 84 "Crafting"; UI/Crafting.img/Guage): Guage/1's
## frame at −origin with its 1 × 5 fill stretched across the inside (x 2-39, y 3; assumed) to [member progress], and
## once full Guage/2's glowing frame and fill, shown flashCount times for flashTime ms (WZ 1 / 300; M: which bar is
## which). Its position is the top of the character's head (assumed).
class_name CraftingGauge
extends Node2D

const UI_NAME: String = "Crafting"
const FILL_AT := Vector2(2, 3)
const FILL_WIDTH: float = 38.0

## 0 … 1.
var progress: float = 0.0:
	set(value):
		progress = value
		queue_redraw()


func _ready() -> void:
	z_index = 10


func _draw() -> void:
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	if layout == null:
		return
	var done: bool = progress >= 1.0
	var frame: SpriteData = layout.get_canvas("Guage/%d/graduation" % (2 if done else 1))
	var fill: SpriteData = layout.get_canvas("Guage/%d/gauge" % (2 if done else 1))
	var inner: SpriteData = layout.get_canvas("Guage/1/graduation")
	if frame == null or fill == null or inner == null:
		return
	draw_texture(frame.texture, -Vector2(frame.origin))
	var width: float = floorf(FILL_WIDTH * clampf(progress, 0.0, 1.0))
	if width > 0.0:
		draw_texture_rect(fill.texture, Rect2(-Vector2(inner.origin) + FILL_AT, Vector2(width, fill.texture.get_height())),
				false)
