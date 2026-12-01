## Purin, the crewmember in the waiting room for Orbis (CW script "goOutWaitingRoom"), following Nexon's
## "goOutWaitingRoom" (OpenMG v12 Scripts/contimove.s, translated): back to Ellinia Station. Lines tagged
## TODO_DIALOG.
extends NpcScript

const ELLINIA_STATION: int = 10002090


func talk() -> void:
	var answer: int = await ask_yes_no(
		todo(
			"Do you want to leave the waiting room? You can, but there's NO ticket "
			+ "refund. Are you sure you want to leave this room?"
		)
	)
	if answer == NO:
		await say(
			todo(
				"You'll reach your destination soon. Go ahead and talk to other people, and before you know "
				+ "it you'll be there."
			)
		)
	elif answer == YES:
		warp(ELLINIA_STATION)


static func get_teleports(_from_map: int) -> Array[int]:
	return [ELLINIA_STATION]
