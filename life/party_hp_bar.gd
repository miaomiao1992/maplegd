## The HP bar over another party member in the map (social.md "Party" 12; formulas "Party HP bar fill"): a
## 52 × 10 box of ColorRects: black, white at (1, 1, 50, 8), black at (2, 2, 48, 6), then the fill: red #FF0000 at (3, 3, w, 4)
## with a #A00000 line at (3, 6, w, 1), w = floor(46 × min(hp, max) / max). It sits at the feet + (−26, −89), among
## the character's own layers like the name tag. Never over the local character.
class_name PartyHpBar
extends Node2D

const AT := Vector2(-26, -89)
const SIZE := Vector2(52, 10)
const FILL_WIDTH: int = 46
const FILL_COLOR := Color8(0xFF, 0x00, 0x00)
const LINE_COLOR := Color8(0xA0, 0x00, 0x00)

var hp: int = 0
var max_hp: int = 0
var _fill: ColorRect
var _line: ColorRect


func _init() -> void:
	name = &"PartyHpBar"
	position = AT
	_add_rect(Rect2(Vector2.ZERO, SIZE), Color.BLACK)
	_add_rect(Rect2(1, 1, 50, 8), Color.WHITE)
	_add_rect(Rect2(2, 2, 48, 6), Color.BLACK)
	_fill = _add_rect(Rect2(3, 3, 0, 4), FILL_COLOR)
	_line = _add_rect(Rect2(3, 6, 0, 1), LINE_COLOR)
	_show_fill()


## Shows [param new_hp] of [param new_max_hp].
func set_hp(new_hp: int, new_max_hp: int) -> void:
	hp = new_hp
	max_hp = new_max_hp
	_show_fill()


## The fill width: floor(46 × min(hp, max) / max), 0 before any HP arrived.
func get_fill_width() -> int:
	if max_hp <= 0:
		return 0
	@warning_ignore("integer_division")
	return FILL_WIDTH * clampi(hp, 0, max_hp) / max_hp


## The red fill and its dark line, [method get_fill_width] wide (hidden at 0).
func _show_fill() -> void:
	var width: int = get_fill_width()
	for rect: ColorRect in [_fill, _line]:
		rect.visible = width > 0
		rect.size.x = width


func _add_rect(area: Rect2, color: Color) -> ColorRect:
	var rect := ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.color = color
	rect.position = area.position
	rect.size = area.size
	add_child(rect, false, Node.INTERNAL_MODE_FRONT)
	return rect
