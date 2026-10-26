## Pison, the tour guide at Florina Beach (CW script "pison_801"), following Nexon's "florina1" (OpenMG v12
## Scripts/florina0.s, translated): back to where Pason picked the character up (Lith Harbor when unknown), at
## "set00" there. Lines tagged TODO_DIALOG.
extends NpcScript

const LITH_HARBOR: int = 10000000


func talk() -> void:
	var home: int = get_character().saved_locations.get("florina", LITH_HARBOR)
	var choice: int = await ask_menu(
		todo(
			"So you want to leave #b#m10007000##k? If you want, I can take you back "
			+ "to #b#m%d##k.\r\n\r\n#b#L0# I'd like to go back now.#l"
		)
		% home
	)
	if choice != 0:
		return
	var answer: int = await ask_yes_no(
		todo(
			"Are you sure you want to return to #b#m%d##k? Alright, we'll have to "
			+ "hurry. Do you want to head back to #m%d# now?"
		)
		% [home, home]
	)
	if answer == NO:
		await say(
			todo(
				"You must have some business to take care of here. It's not a bad idea to take some rest at "
				+ "#m10007000#. Look at me; I love it here so much that I wound up living here. Hahaha... anyway, "
				+ "talk to me when you feel like going back."
			)
		)
	elif answer == YES:
		get_character().saved_locations.erase("florina")
		var map: MapData = Assets.map(home) if Assets.has_map(home) else null
		warp(home, "set00" if map != null and map.find_portal("set00") != null else "")
