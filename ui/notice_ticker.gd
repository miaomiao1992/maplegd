## The scrolling server notice at the top of the screen (decomp/spec/social.md "Server notices" 4a; a GM's /notice),
## on its scene (res://ui/<client>/NoticeTicker.tscn, made by [method build_extras]): a full-width 23 px bar,
## black at α 128, with the text in Arial 12 #FFFF20 at y 5. The text's left edge runs from x = W to −1 − w
## (w its width) over 15 × (w + 800) ms, then comes in from the right again, until a new text restarts it or an
## empty one clears it.
class_name NoticeTicker
extends Control

const UI_NAME: String = "NoticeTicker"
const HEIGHT: float = 23.0
const BAR_COLOR := Color(0, 0, 0, 128 / 255.0)
const TEXT_COLOR := Color8(0xFF, 0xFF, 0x20)
const TEXT_SIZE: int = 12
const TEXT_Y: float = 5.0
## ms per pixel of the run, and the fixed extra pixels (CW's 15 × (w + 800)).
const MS_PER_PIXEL: float = 15.0
const EXTRA_PIXELS: float = 800.0

var _elapsed_ms: float = 0.0
var _width: float = 0.0


static func create() -> NoticeTicker:
	var path: String = UiSceneBuilder.get_scene_path(Assets.root, UI_NAME)
	if ResourceLoader.exists(path):
		return load(path).instantiate() as NoticeTicker
	var ticker := NoticeTicker.new()
	ticker.name = UI_NAME
	ticker.build_extras()
	return ticker


## Adds the bar and the text (saved with the scene).
func build_extras() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_TOP_WIDE)
	offset_bottom = HEIGHT
	clip_contents = true
	var bar := ColorRect.new()
	bar.name = "Bar"
	bar.color = BAR_COLOR
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bar)
	var text := UiText.new()
	text.name = "Text"
	text.font = Assets.ui_font(TEXT_SIZE)
	text.font_size = TEXT_SIZE
	text.color = TEXT_COLOR
	text.position = Vector2(0, TEXT_Y)
	add_child(text)


func _ready() -> void:
	visible = false


## Shows [param shown] from the right edge (a new text restarts the run); empty hides the bar.
func show_text(shown: String) -> void:
	var text: UiText = get_node(^"Text")
	text.text = shown
	visible = not shown.is_empty()
	var font: Font = text.font
	_width = font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE).x if font != null else 0.0
	_elapsed_ms = 0.0
	_place()


func _process(delta: float) -> void:
	if not visible:
		return
	_elapsed_ms += delta * 1000.0
	_place()


func _place() -> void:
	var run_ms: float = MS_PER_PIXEL * (_width + EXTRA_PIXELS)
	var progress: float = fmod(_elapsed_ms, run_ms) / run_ms if run_ms > 0.0 else 0.0
	var start: float = size.x
	var end: float = -1.0 - _width
	(get_node(^"Text") as UiText).position.x = floorf(start + (end - start) * progress)
