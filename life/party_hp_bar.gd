## The HP bar over another party member in the map (social.md "Party" 12; formulas "Party HP bar fill"): a drawn
## 52 × 10 canvas: black, white at (1, 1, 50, 8), black at (2, 2, 48, 6), then the fill: red #FF0000 at (3, 3, w, 4)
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


func _init() -> void:
	name = &"PartyHpBar"
	position = AT


## Shows [param new_hp] of [param new_max_hp].
func set_hp(new_hp: int, new_max_hp: int) -> void:
	hp = new_hp
	max_hp = new_max_hp
	queue_redraw()


## The fill width: floor(46 × min(hp, max) / max), 0 before any HP arrived.
func get_fill_width() -> int:
	if max_hp <= 0:
		return 0
	@warning_ignore("integer_division")
	return FILL_WIDTH * clampi(hp, 0, max_hp) / max_hp


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, SIZE), Color.BLACK)
	draw_rect(Rect2(1, 1, 50, 8), Color.WHITE)
	draw_rect(Rect2(2, 2, 48, 6), Color.BLACK)
	var width: int = get_fill_width()
	if width > 0:
		draw_rect(Rect2(3, 3, width, 4), FILL_COLOR)
		draw_rect(Rect2(3, 6, width, 1), LINE_COLOR)
