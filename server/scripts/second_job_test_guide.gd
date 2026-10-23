## The guide inside a 2nd-job test map (NPCs 800003-800006; decomp/spec/field.md "Ships and instanced maps" 2): the
## test maps have no exit portal, so the guide offers the way out, to the map's return map (the Job Instructor's).
## Placeholder lines (TODO_DIALOG): no older server has this NPC.
class_name SecondJobTestGuide
extends NpcScript


func talk() -> void:
	if await ask_yes_no(todo("Do you want to leave the test? You can come back by talking to the instructor.")) != YES:
		return
	var back: int = get_return_map()
	if back != 0:
		warp(back)
