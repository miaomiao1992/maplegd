## The Crumbling Statue on every Deep Forest of Patience step (CW script "crumbling_statue_610"), following Nexon's
## "flower_out" (OpenMG v12 Scripts/victoria2.s, translated): back to Sleepywood. Lines tagged TODO_DIALOG.
extends NpcScript

const SLEEPYWOOD: int = 10005000


func talk() -> void:
	var answer: int = await ask_yes_no(
		todo(
			"When I put my hand on the statue, a strange light surrounds me, and it "
			+ "feels like I'm being sucked in somewhere. Is it okay to go back to #m%d#?" % SLEEPYWOOD
		)
	)
	if answer == NO:
		await say(todo("When I take my hand off the statue, it goes still, as if nothing happened."))
	elif answer == YES:
		warp(SLEEPYWOOD)


static func get_teleports(_from_map: int) -> Array[int]:
	return [SLEEPYWOOD]
