## Pason, the tour guide to Florina Beach at Lith Harbor (CW script "pason_112"): 1,500 mesos to the beach's "st00",
## remembering Lith Harbor for Pison's way back. The menu, its two options and every line are CW's (live screenshots,
## 2026-10-30 and 2026-11-02; docs/dialogue/112.md), as is the opening that turns characters under level 10 away
## (recorded on a Beginner; gated on the level, as the line says, assumed). Older servers' VIP-ticket option isn't in
## CW's menu.
extends NpcScript

const FLORINA_BEACH: int = 10007000
const FARE: int = 1500
## Below this level Pason says [constant TOO_WEAK] instead of [constant MENU].
const MIN_LEVEL: int = 10
## With Florina Beach and the map the character stands in.
const TOO_WEAK: String = (
	"Have you heard about the beach with a stunning ocean view called #b#m%d##k, located near #m%d#? I can take you "
	+ "there right now for just a few Mesos. Hmm...but you look far too weak. Yeah...you'll need to be at least "
	+ "level 10 to endure the voyage there. Come back once you've grown a bit stronger!"
)
## With Florina Beach and the map the character stands in.
const MENU: String = (
	"Have you heard about the beach with a stunning ocean view called #b#m%d##k, located near #m%d#? I can take you "
	+ "there right now for just #b1500 Mesos#k.\r\n#L0##bI'll pay 1500 Mesos.#l\r\n#L1#Not interested.#l#k"
)
const NOT_INTERESTED: String = (
	"It seems you still have things to take care of here. You'll probably need quite a bit of preparation before "
	+ "heading there."
)
## With Florina Beach twice.
const QUESTION: String = (
	"So you want to pay #b1500 Mesos#k and leave for #m%d#? All right then, but just be aware that you may run into "
	+ "some monsters around there--they're at least #blevel 38#k. Okay, would you like to head over to #m%d# right "
	+ "now?"
)
const DECLINED: String = (
	"You must have things to take care of here. You're probably tired from all that traveling and hunting. Get some "
	+ "rest, and if you change your mind, just come talk to me."
)
const NO_MESOS: String = (
	"I think you're lacking Mesos. There are many ways to gather up some money, you know, like...selling your "
	+ "armor...defeating monsters...doing quests... You know what I'm talking about."
)


func talk() -> void:
	if get_level() < MIN_LEVEL:
		await say(TOO_WEAK % [FLORINA_BEACH, get_map_id()], false, true)
		return
	var choice: int = await ask_menu(MENU % [FLORINA_BEACH, get_map_id()])
	if choice == 1:
		await say(NOT_INTERESTED)
		return
	if choice != 0:
		return
	var answer: int = await ask_yes_no(QUESTION % [FLORINA_BEACH, FLORINA_BEACH])
	if answer == NO:
		await say(DECLINED, false, true)
	elif answer == YES:
		if not gain_mesos(-FARE):
			await say(NO_MESOS, false, true)
			return
		get_character().saved_locations["florina"] = get_map_id()
		warp(FLORINA_BEACH, "st00")


## The map the character stands in.
func get_map_id() -> int:
	return session.field.map_id if session.field != null else 0


static func get_teleports(_from_map: int) -> Array[int]:
	return [FLORINA_BEACH]
