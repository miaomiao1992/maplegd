## A bluebell in Forgotten Hollow (CW v2.0.0 scripts "bluebell_705" / "bluebell_706", server-side): it asks whether
## to take a closer look, and Yes carries the character to its twin outside the Hollow ([member map_id], landing at
## [member spot], the twin's place). The question is as it is remembered from live, not transcribed (TODO_DIALOG).
class_name HollowBluebell
extends NpcScript

const QUESTION: String = "It's a %s. Take a closer look?"

## The flower's name in the question.
var flower_name: String = ""
## Where Yes leads: the map and the spot of the twin flower there.
var map_id: int = 0
var spot := Vector2i.ZERO


func talk() -> void:
	if await ask_yes_no(todo(QUESTION % flower_name)) == YES:
		warp_to_spot(map_id, spot)
