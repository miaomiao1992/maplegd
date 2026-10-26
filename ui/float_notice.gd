## The weather items' floating notice (decomp/spec/field.md "Weather" 2): UI/UIWindow.img "FloatNotice/<type>"'s
## left (0), tiled middle (1) and right (2) slices at alpha 192, the middle as wide as the text, centered across the
## screen at y 160; the text Arial 14 white, centered in the middle at the node's "y". It shows for the given
## seconds. Assumed: the middle's width is the text's, and y 160 is the slices' top.
class_name FloatNotice
extends Control

const UI_NAME: String = "UIWindow"
const NODE: String = "FloatNotice/%d"
const TOP: float = 160.0
const ALPHA: float = 192.0 / 255.0
const FONT_SIZE: int = 14

var _left := TextureRect.new()
var _middle := TextureRect.new()
var _right := TextureRect.new()
var _text := UiText.new()
var _serial: int = 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	modulate.a = ALPHA
	_middle.stretch_mode = TextureRect.STRETCH_TILE
	_middle.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	for piece: Control in [_left, _middle, _right, _text]:
		piece.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(piece)
	_text.color = Color.WHITE
	_text.font_size = FONT_SIZE


## Shows [param text] in style [param float_type] for [param seconds], centered across a [param screen_width]
## screen.
func show_text(text: String, float_type: int, seconds: float, screen_width: float) -> void:
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	var node: String = NODE % float_type
	if layout == null or layout.get_canvas(node + "/0") == null:
		node = NODE % 0
	var pieces: Array[SpriteData] = []
	for index: int in 3:
		pieces.append(layout.get_canvas("%s/%d" % [node, index]) if layout != null else null)
	if pieces.has(null):
		return
	_text.font = Assets.ui_font(FONT_SIZE)
	_text.text = text
	var width: float = ceilf(_text.font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x)
	_left.texture = pieces[0].texture
	_middle.texture = pieces[1].texture
	_right.texture = pieces[2].texture
	_left.position = Vector2.ZERO
	_middle.position = Vector2(_left.texture.get_width(), 0)
	_middle.size = Vector2(width, _middle.texture.get_height())
	_right.position = Vector2(_middle.position.x + width, 0)
	_text.position = Vector2(_middle.position.x, int(layout.get_value(node + "/y", 0)) - FONT_SIZE / 2.0).floor()
	_text.size = Vector2(width, FONT_SIZE)
	size = Vector2(_right.position.x + _right.texture.get_width(), _left.texture.get_height())
	position = Vector2(floorf((screen_width - size.x) / 2.0), TOP)
	visible = true
	_serial += 1
	var serial: int = _serial
	get_tree().create_timer(seconds).timeout.connect(
		func() -> void:
			if serial == _serial:
				visible = false,
	)


func hide_notice() -> void:
	_serial += 1
	visible = false
