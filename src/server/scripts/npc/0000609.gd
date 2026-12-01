## The Mysterious Statue in Sleepywood, the Deep Forest of Patience's entrance (CW script
## "mysterious_statue_609"), following Nexon's "flower_in" (OpenMG v12 Scripts/victoria2.s, translated): with one of
## John's flower quests started or done (white, then blue, then pink first) and none of that path's flowers held, it
## sends the character to the path's first step. Lines tagged TODO_DIALOG.
extends NpcScript

## [quest, flower, first step] per path, the last checked first.
const PATHS: Array = [[10008, 4031044, 10005044], [10007, 4031043, 10005042], [10006, 4031042, 10005040]]


func talk() -> void:
	for path: Array in PATHS:
		if get_quest_state(int(path[0])) == QuestRecords.State.NOT_STARTED:
			continue
		if count_item(int(path[1])) > 0:
			await say(
				todo(
					"I put my hand on the statue, but nothing happened. It must be because of the #t%d# I "
					% int(path[1])
					+ "have, since it seems to interfere with the statue's power."
				)
			)
			return
		var answer: int = await ask_yes_no(
			todo(
				"When I put my hand on the statue, a strange light surrounds me, and "
				+ "it feels like I'm being sucked in somewhere. Is it okay to be moved to an unknown place like this?"
			)
		)
		if answer == NO:
			await say(todo("When I take my hand off the statue, it goes still, as if nothing happened."))
		elif answer == YES:
			warp(int(path[2]))
		return
	# CW's line (a live recording, 2026-10-29: without any of John's flower quests).
	await say("I laid my hand on the statue, but nothing happened.")


static func get_teleports(_from_map: int) -> Array[int]:
	var maps: Array[int] = []
	for path: Array in PATHS:
		maps.append(int(path[2]))
	return maps
