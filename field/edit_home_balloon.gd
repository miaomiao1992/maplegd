## "Editing Home..." over a house owner in edit mode (decomp/spec/housing.md 15; UI/Housing.img/HomeDecoration/Edit,
## SP 6276): the "w" / "c" (stretched) / "e" frame 20 px tall at posEditingIcon (0, −75) over the character, the text
## (Arial 12 white) and the animated icon (2 frames × 500 ms) after it. The text's and icon's padding is assumed.
class_name EditHomeBalloon
extends Node2D

const UI_NAME: String = "Housing"
const ROOT: String = "HomeDecoration/"
const TEXT: String = "Editing Home..."
const PAD: float = 6.0
const ICON_GAP: float = 4.0

var _icon_ms: float = 0.0


func _ready() -> void:
	z_index = 20
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	position = Vector2(layout.get_vector(ROOT + "vector:posEditingIcon")) if layout != null else Vector2(0, -75)


func _process(delta: float) -> void:
	_icon_ms += delta * 1000.0
	queue_redraw()


func _draw() -> void:
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	var font: Font = Assets.ui_font(12)
	if layout == null or font == null:
		return
	var w: SpriteData = layout.get_canvas(ROOT + "Edit/w")
	var c: SpriteData = layout.get_canvas(ROOT + "Edit/c")
	var e: SpriteData = layout.get_canvas(ROOT + "Edit/e")
	var icon: SpriteAnimationData = layout.get_animation(ROOT + "Edit/icon")
	if w == null or c == null or e == null:
		return
	var text_width: float = font.get_string_size(TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	var icon_width: float = 14.0
	var width: float = PAD + text_width + ICON_GAP + icon_width + PAD
	var left: float = -floorf(width / 2.0)
	var height: float = w.texture.get_height()
	draw_texture(w.texture, Vector2(left, -height))
	draw_texture_rect(c.texture, Rect2(left + w.texture.get_width(), -height,
			width - w.texture.get_width() - e.texture.get_width(), height), true)
	draw_texture(e.texture, Vector2(left + width - e.texture.get_width(), -height))
	draw_string(font, Vector2(left + PAD, -height + 3 + font.get_ascent(12)), TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 12,
			Color.WHITE)
	if icon != null and not icon.frames.is_empty():
		var frame: SpriteData = icon.frames[int(_icon_ms / 500.0) % icon.frames.size()]
		draw_texture(frame.texture, Vector2(left + PAD + text_width + ICON_GAP, -height + 3))
