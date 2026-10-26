## Shanks, the ship to Victoria Island at Southperry (CW script "npc_15"), following Nexon's "begin7" (OpenMG v12
## Scripts/mapleIsland.s, translated): level 7 and 300 mesos (CW's fare, docs/roadmap/cw-systems.md; Nexon's was
## 150), then Lith Harbor at "maple00". Lines tagged TODO_DIALOG.
extends NpcScript

const LITH_HARBOR: int = 10000000
const ARRIVAL_PORTAL: String = "maple00"
const MIN_LEVEL: int = 7
const FARE: int = 300


func talk() -> void:
	var answer: int = await ask_yes_no(
		todo(
			"Take this ship and you'll head off to a bigger continent. For #e300 "
			+ "mesos#n, I'll take you to #bVictoria Island#k. The thing is, once you leave this place, you can't ever "
			+ "come back. What do you think? Do you want to go to Victoria Island?"
		)
	)
	if answer == NO:
		await say(todo("Hmm... I guess you still have things to do here?"))
		return
	if answer != YES:
		return
	if get_level() < MIN_LEVEL:
		await say(
			todo(
				"Let's see... I don't think you are strong enough. You'll have to be at least #bLevel 7#k to "
				+ "go to Victoria Island."
			)
		)
		return
	if await say(todo("Bored of this place? Here... give me #e300 mesos#n first..."), false, true) != NEXT:
		return
	if not gain_mesos(-FARE):
		await say(todo("What? You're telling me you wanted to go without any money? You're one weirdo..."))
		return
	if await say(todo("Awesome! #e300 mesos#n accepted! Alright, off to #bVictoria Island#k!"), false, true) == CLOSED:
		return
	warp(LITH_HARBOR, ARRIVAL_PORTAL)
