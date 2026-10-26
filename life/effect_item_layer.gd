## An effect item's layer on a character (cash 501xxxx; decomp/spec/ui-windows.md item keys, "501xxxx effects"):
## Item/Cash/0501.img/<id>/effect/default looping behind the body (z −1) at the head (pos 1), in every action
## (prone, ladder, rope, sit, jump): the frame origin (+4, −53) from a standing character's feet (the RE's template
## match on the live capture 17-33-38), moving with the current frame's brow point. It doesn't flip with the
## character (the user, live; the code would mirror it). Hidden while transformed (M: CW hides it for morphs with
## morphEffect, and on mounts).
@tool
class_name EffectItemLayer
extends SpriteAnimationPlayer

const STAND_OFFSET := Vector2(4, -53)
const BROW: String = "brow"

var avatar: Avatar
## Whether the character faces left.
var is_facing_left: Callable = func() -> bool:
	return false
## The brow point of the last standing frame (unflipped), the base the head's moves are taken from.
var _stand_brow: Variant = null


func _process(delta: float) -> void:
	super._process(delta)
	if avatar == null:
		return
	visible = not avatar.is_morph_shown()
	var brow := Vector2(avatar.get_anchor(BROW))
	if str(avatar.action).begins_with("stand") or _stand_brow == null:
		_stand_brow = brow
	# The head's move from its standing place is mirrored with the character (the points are drawn facing left).
	var head_move: Vector2 = brow - (_stand_brow as Vector2)
	if not is_facing_left.call():
		head_move.x = -head_move.x
	position = STAND_OFFSET + head_move
