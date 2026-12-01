## Pison, the tour guide at Florina Beach (CW script "pison_801"): back to where Pason picked the character up (Lith
## Harbor when unknown), at "set00" there. The menu, its two options and every line are CW's (live screenshots,
## 2026-10-30; docs/dialogue/801.md).
extends NpcScript

const FLORINA_BEACH: int = 10007000
const LITH_HARBOR: int = 10000000
## With Florina Beach and the way home.
const MENU: String = (
	"So you want to leave #b#m%d##k? If you want, I can take you back to #b#m%d##k.\r\n"
	+ "#L0##bI would like to go back now.#l\r\n#L1#I want to stay here a little longer.#l#k"
)
const STAY: String = (
	"It seems you still have some business left here. Taking a little more time to relax here at #b#m%d##k isn't a "
	+ "bad idea. Just look at me--I liked it here so much that I decided to settle down! Haha! Anyway, if you ever "
	+ "want to go back, just talk to me."
)
## With the way home twice.
const QUESTION: String = (
	"Are you sure you want to return to #b#m%d##k? All right, we'll have to get going fast. Do you want to head back "
	+ "to #m%d# now?"
)
const DECLINED: String = (
	"You must have some business to take care of here. It's not a bad idea to take some rest at #m%d#. Look at me; I "
	+ "love it here so much that I wound up living here. Hahaha... Anyway, talk to me when you feel like going back."
)


func talk() -> void:
	var home: int = get_character().saved_locations.get("florina", LITH_HARBOR)
	var choice: int = await ask_menu(MENU % [FLORINA_BEACH, home])
	if choice == 1:
		await say(STAY % FLORINA_BEACH)
		return
	if choice != 0:
		return
	var answer: int = await ask_yes_no(QUESTION % [home, home])
	if answer == NO:
		await say(DECLINED % FLORINA_BEACH, false, true)
	elif answer == YES:
		get_character().saved_locations.erase("florina")
		var map: MapData = Assets.map(home) if Assets.has_map(home) else null
		warp(home, "set00" if map != null and map.find_portal("set00") != null else "")


static func get_teleports(_from_map: int) -> Array[int]:
	return [LITH_HARBOR]
