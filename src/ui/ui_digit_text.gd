@tool
## Text drawn with a UI image font: one canvas per character (e.g. the status bar's "gauge/number" digits or
## "Basic.img/LevelNo"), left to right from this node's top-left.
class_name UiDigitText
extends Control

## Glyph names for characters a WZ node can't be named after.
const GLYPH_NAMES: Dictionary = { "/": "slash" }

## Character (or its glyph name) → [SpriteData].
@export var glyphs: Dictionary = { }:
	set(value):
		glyphs = value
		_refresh()
@export var text: String = "":
	set(value):
		if value != text:
			text = value
			_refresh()
## Pixels between glyphs (on top of each glyph's own width).
@export var spacing: int = 0:
	set(value):
		spacing = value
		_refresh()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## The width [param measured] would take in this font.
func measure(measured: String) -> int:
	var width: int = 0
	for character: String in measured:
		var glyph: SpriteData = _glyph(character)
		if glyph != null and glyph.texture != null:
			width += glyph.texture.get_width() + spacing
	return width


func _refresh() -> void:
	size = Vector2(measure(text), 0.0)
	queue_redraw()


func _draw() -> void:
	var x: float = 0.0
	for character: String in text:
		var glyph: SpriteData = _glyph(character)
		if glyph != null and glyph.texture != null:
			draw_texture(glyph.texture, Vector2(x, 0.0))
			x += glyph.texture.get_width() + spacing


func _glyph(character: String) -> SpriteData:
	return glyphs.get(GLYPH_NAMES.get(character, character)) as SpriteData
