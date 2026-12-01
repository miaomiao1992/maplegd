## Shanks, the ship to Victoria Island at Southperry (CW script "npc_15"): 150 mesos (CW's fare, as his lines say)
## to Lith Harbor at "maple00". The question, the No line, the fare page and the paid and too-few-mesos pages are CW's
## (live screenshots, 2026-11-02; docs/dialogue/15.md): Back on the last two goes to the fare page, and the fare is
## taken on the last Next. The level 7 check and its line are still Nexon's "begin7" (OpenMG v12 Scripts/mapleIsland.s,
## translated; tagged TODO_DIALOG: not recorded).
extends NpcScript

const LITH_HARBOR: int = 10000000
const ARRIVAL_PORTAL: String = "maple00"
const MIN_LEVEL: int = 7
const FARE: int = 150
const QUESTION: String = (
	"Take this ship and you'll head off to a bigger continent. For #e150 Mesos#n, I'll take you to #bVictoria "
	+ "Island#k. The thing is, once you leave this place, you will never be able to return. So the choice is yours. "
	+ "Do you want to go to Victoria Island?"
)
const DECLINED: String = "Hmmm...I guess you still have things to do here."
const FARE_PAGE: String = "Bored of this place? Here...give me #e150 mesos#n first..."
const PAID: String = "Awesome! #e150 Mesos#n accepted! All right, off to #bVictoria Island#k!"
const NO_MESOS: String = "What? You're telling me you wanted to go without any money? Get outta here, kiddo!"


func talk() -> void:
	var answer: int = await ask_yes_no(QUESTION)
	if answer == NO:
		await say(DECLINED, false, true)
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
	while true:
		if await say(FARE_PAGE, false, true) != NEXT:
			return
		var paid: bool = get_mesos() >= FARE
		# The last page: Back goes to the fare page again.
		var last: int = await say(PAID if paid else NO_MESOS, true, paid)
		if last == PREV:
			continue
		if last == NEXT and paid and gain_mesos(-FARE):
			warp(LITH_HARBOR, ARRIVAL_PORTAL)
		return


static func get_teleports(_from_map: int) -> Array[int]:
	return [LITH_HARBOR]
