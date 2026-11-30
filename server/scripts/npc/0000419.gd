## The Exit device of the Line 3 Construction Site floors (CW script "exit_419"), Nexon's "subway_out" (OpenMG v12
## Scripts/victoria3.s, translated): giving up returns to the ticketing booth. Lines tagged TODO_DIALOG.
extends NpcScript

const TICKETING_BOOTH: int = 10003060


func talk() -> void:
	if await ask_yes_no(
		todo(
			"This device is connected to the outside. Will you give up and leave this place? You'll "
			+ "have to start from the beginning the next time you come here..."
		)
	) == YES:
		warp(TICKETING_BOOTH)


static func get_teleports(_from_map: int) -> Array[int]:
	return [TICKETING_BOOTH]
