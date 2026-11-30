## Louis, the way out of every Forest of Patience step (CW script "patience_out_314"), following Nexon's "herb_out"
## (OpenMG v12 Scripts/victoria1.s, translated): back to Ellinia, starting over. Lines tagged TODO_DIALOG.
extends NpcScript

const ELLINIA: int = 10002000


func talk() -> void:
	var answer: int = await ask_yes_no(
		todo(
			"Want to get out of here? Well... this place can really wear you "
			+ "down... I'm used to it, I'm fine. Anyway, remember that if you leave through me, you'll have to start "
			+ "the mission over. Still want to go?"
		)
	)
	if answer == NO:
		await say(
			todo(
				"Isn't it awful that you'd have to restart the whole thing? Keep trying... the more you "
				+ "explore, the better you'll know this whole place. Soon you'll be walking around here with your eyes "
				+ "closed, hehe."
			)
		)
	elif answer == YES:
		warp(ELLINIA)


static func get_teleports(_from_map: int) -> Array[int]:
	return [ELLINIA]
