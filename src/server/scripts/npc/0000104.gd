## The VIP Cab to the Ant Tunnel Park (CW script "cab_ant_104", also NPC 302 in Ellinia): 10,000 mesos, 1,000 for
## Beginners, who are warned once more before they go. Every line is CW's (live screenshots, 2026-10-30 and 2026-11-02;
## docs/dialogue/104.md). No on the Beginner's warning says the parting line (assumed), and the fare is paid after the
## warning (assumed).
extends NpcScript

const ANT_TUNNEL_PARK: int = 10005070
## The 24 Hr Mobile Store NPC, named in the question.
const MOBILE_STORE: int = 614
const FARE: int = 10000
const BEGINNER_FARE: int = 1000
const GREETING: String = (
	"Hi there! This cab is for VIP customers only. Instead of just taking you to different towns like the regular "
	+ "cabs, we offer a much better service worthy of VIP class. It's a bit pricey, but...for only 10,000 Mesos, we'll "
	+ "take you safely to the #bAnt Tunnel#k."
)
const REGULAR_FEE: String = "The regular fee applies for all non-beginners. The Ant Tunnel"
const BEGINNER_DISCOUNT: String = "We have a special 90% discount for beginners. The Ant Tunnel Park"
## Follows [constant REGULAR_FEE] or [constant BEGINNER_DISCOUNT], with the Mobile Store NPC and the fare.
const QUESTION: String = (
	" is located deep inside in the dungeon at the center of Victoria Island, where #b#p%d##k is. Would you like to "
	+ "go there for #b%s mesos#k?"
)
## The Beginner's second Yes / No.
const WARNING: String = (
	"You still seem rather weak. If you go there now, it may be difficult to return with your current strength. You "
	+ "should think it over carefully. Do you truly wish to enter the Ant Tunnel?"
)
const DECLINED: String = (
	"This town also has a lot to offer. Find us if and when you feel the need to go to the Ant Tunnel Park."
)
const NO_MESOS: String = "It looks like you don't have enough mesos. Sorry but you won't be able to use this without it."


func talk() -> void:
	if await say(GREETING, false, true) != NEXT:
		return
	var beginner: bool = get_job() == 0
	var fare: int = BEGINNER_FARE if beginner else FARE
	var opening: String = BEGINNER_DISCOUNT if beginner else REGULAR_FEE
	var answer: int = await ask_yes_no(opening + QUESTION % [MOBILE_STORE, TextFormat.group_digits(fare)])
	if answer == YES and beginner:
		answer = await ask_yes_no(WARNING)
	if answer == NO:
		await say(DECLINED, false, true)
	elif answer == YES:
		if not gain_mesos(-fare):
			await say(NO_MESOS, false, true)
			return
		warp(ANT_TUNNEL_PARK)


static func get_teleports(_from_map: int) -> Array[int]:
	return [ANT_TUNNEL_PARK]
