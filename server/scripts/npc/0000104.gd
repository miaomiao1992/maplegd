## The VIP Cab to the Ant Tunnel Park (CW script "cab_ant_104", also NPC 302 in Ellinia), following Nexon's "mTaxi"
## (OpenMG v12 Scripts/taxi.s, translated): 10,000 mesos, 1,000 for Beginners. Lines tagged TODO_DIALOG.
extends NpcScript

const ANT_TUNNEL_PARK: int = 10005070
const FARE: int = 10000
const BEGINNER_FARE: int = 1000


func talk() -> void:
	if await say(
		todo(
			"Hi there! This cab is for VIP customers only. Instead of just taking you to different towns "
			+ "like the regular cabs, we offer a much better service worthy of VIP class. It's a bit pricey, but... "
			+ "for only 10,000 mesos, we'll take you safely to the #bant tunnel#k."
		),
		false,
		true,
	) != NEXT:
		return
	var beginner: bool = get_job() == 0
	var fare: int = BEGINNER_FARE if beginner else FARE
	var question: String = (
		"We have a special 90% discount for beginners. "
		if beginner
		else "The regular fee applies for all non-beginners. "
	)
	var answer: int = await ask_yes_no(
		todo(
			question + "The ant tunnel is located deep inside the dungeon at the "
			+ "center of Victoria Island. Would you like to go there for #b%s mesos#k?" % RegularCab.format_amount(fare)
		)
	)
	if answer == NO:
		await say(
			todo(
				"This town also has a lot to offer. Find us if and when you feel the need to go to the ant "
				+ "tunnel park."
			)
		)
	elif answer == YES:
		if not gain_mesos(-fare):
			await say(
				todo(
					"It looks like you don't have enough mesos. Sorry, but you won't be able to use this "
					+ "without it."
				)
			)
			return
		warp(ANT_TUNNEL_PARK)
