## Rain, in Amherst (CW script "npc_19"), following Nexon's "rein" (OpenMG v12 Scripts/mapleIsland.s, translated).
## Lines tagged TODO_DIALOG.
extends NpcScript

const PAGES: Array[String] = [
	"This town is called #b#m1010##k, and it's in the northeast part of Maple Island. You know Maple Island is only "
			+ "for beginners, right? I'm glad there are only weak monsters around here.",
	"If you want to get stronger, go to #b#m60##k, where there's a harbor. There you can board a giant ship and land "
			+ "in a place called #bVictoria Island#k. It's much bigger than this tiny little island.",
	"On Victoria Island you can choose your career. It's called #b#m10004000##k...? I heard there's a bare, "
			+ "open-air town where the warriors live. What kind of place would that be?",
]


func talk() -> void:
	var index: int = 0
	while index < PAGES.size():
		var answer: int = await say(todo(PAGES[index]), index > 0, index < PAGES.size() - 1)
		if answer == PREV:
			index -= 1
		elif answer == NEXT and index < PAGES.size() - 1:
			index += 1
		else:
			return
