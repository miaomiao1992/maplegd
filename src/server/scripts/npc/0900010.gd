## Paul, the Event Assistant in Lith Harbor (CW script "paul_900010"), following the player branch of Nexon's
## "Event00" (OpenMG v12 Scripts/event.s, translated). The clone runs no GM events, so it always refuses. Tagged
## TODO_DIALOG.
extends NpcScript


func talk() -> void:
	await say(
		todo(
			"Either the event hasn't started yet, or you've already joined this event in the last 24 hours. "
			+ "Please try again later!"
		)
	)
