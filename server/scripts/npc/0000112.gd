## Pason, the tour guide to Florina Beach at Lith Harbor (CW script "pason_112"), following Nexon's "florina2"
## (OpenMG v12 Scripts/florina0.s, translated): 1,500 mesos to the beach's "st00", remembering Lith Harbor for
## Pison's way back. The VIP-ticket option is left out (its item, 4031134, is a Maple Leaf in CW). Lines tagged
## TODO_DIALOG.
extends NpcScript

const FLORINA_BEACH: int = 10007000
const FARE: int = 1500


func talk() -> void:
	var choice: int = await ask_menu(
		todo(
			"Have you heard of the beach with a spectacular view of the ocean called "
			+ "#b#m%d##k, located near #m%d#? I can take you there right now for #b1,500 mesos#k.\r\n\r\n#b#L0# "
			+ "I'll pay 1,500 mesos.#l"
		)
		% [FLORINA_BEACH, get_map_id()]
	)
	if choice != 0:
		return
	var answer: int = await ask_yes_no(
		todo(
			"So you want to pay #b1,500 mesos#k and leave for #m%d#? Alright then, "
			+ "but be aware that you may be running into some monsters around there, too. Okay, would you like to "
			+ "head over to #m%d# right now?"
		)
		% [FLORINA_BEACH, FLORINA_BEACH]
	)
	if answer == NO:
		await say(
			todo(
				"You must have some business to take care of here. You must be tired from all that "
				+ "traveling and hunting. Go take some rest, and if you change your mind, then come talk to me."
			)
		)
	elif answer == YES:
		if not gain_mesos(-FARE):
			await say(
				todo(
					"I think you're lacking mesos. There are many ways to gather up some money, you know... "
					+ "selling your armor... defeating monsters... doing quests... you know what I'm talking about."
				)
			)
			return
		get_character().saved_locations["florina"] = get_map_id()
		warp(FLORINA_BEACH, "st00")


## The map the character stands in.
func get_map_id() -> int:
	return session.field.map_id if session.field != null else 0
