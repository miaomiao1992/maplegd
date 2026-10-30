## Eurek the Alchemist, in Sleepywood (CW script "eureh_the_alchemist_605"): he makes 5 Magic Rocks or 5 Summoning
## Rocks, four ways each, from mob drops, a jewel or an ingot and 5,000 mesos. His lines, the recipes and the pages'
## buttons are CW's (the user's live screenshots, 2026-10-30; docs/dialogue/605.md), as is the flow, which follows
## Nexon's "make_ston" (OpenMG v12 Scripts/make7.s); the line after a successful trade wasn't recorded and is that
## script's, translated and tagged TODO_DIALOG.
extends NpcScript

const MESOS: int = 5000
const ROCKS: Array[int] = [4006000, 4006001]
const INTRO: String = (
	"Alright, mix up the frog's tongue with the squirrel's tooth and... oh yeah! Forgot to put in the sparkling white "
	+ "powder!! Man, that could have been really bad... Whoa!! How long have you been standing there? I maaaay have "
	+ "been a little carried away with my work... hehe."
)
const MENU: String = (
	"As you can see, I'm just a traveling alchemist. I may be in training, but I can still make a few things that "
	+ "you may need. Do you want to take a look?\r\n\r\n#b#L0#Make #t4006000##l\r\n#L1#Make #t4006001##l#k"
)
## Each rock's menu of recipes.
const RECIPE_MENUS: Array[String] = [
	(
		"Haha... #b#t4006000##k is a mystical rock that only I can make. Many travelers seem to need this for the "
		+ "most powerful skills that require more than just MP and HP. There are 4 ways to make #t4006000#. Which "
		+ "way do you want to make it?\r\n\r\n#b#L0#Make it using #t4000047# and #t4000045##l\r\n"
		+ "#L1#Make it using #t4000044# and #t4000125##l\r\n#L2#Make it using #t4000060# and #t4000124##l\r\n"
		+ "#L3#Make it using #t4000136# and #t4000133##l#k"
	),
	(
		"Haha... #b#t4006001##k is a mystical rock that only I can make. Many travelers seem to need this for the "
		+ "most powerful skills that require more than just MP and HP. There are 4 ways to make #t4006001#. Which "
		+ "way do you want to make it?\r\n\r\n#b#L0#Make it using #t4000046# and #t4000045##l\r\n"
		+ "#L1#Make it using #t4000036# and #t4000056##l\r\n#L2#Make it using #t4000060# and #t4000118##l\r\n"
		+ "#L3#Make it using #t4000141# and #t4000130##l#k"
	),
]
## Each rock's recipes: [[drop, count], [drop, count], [jewel or ingot, 1]].
const RECIPES: Array = [
	[
		[[4000047, 20], [4000045, 20], [4020101, 1]],
		[[4000044, 20], [4000125, 20], [4020106, 1]],
		[[4000060, 15], [4000124, 15], [4020105, 1]],
		[[4000136, 10], [4000133, 10], [4020103, 1]],
	],
	[
		[[4000046, 20], [4000045, 20], [4010101, 1]],
		[[4000036, 20], [4000056, 20], [4010103, 1]],
		[[4000060, 15], [4000118, 15], [4010104, 1]],
		[[4000141, 10], [4000130, 10], [4010105, 1]],
	],
]
## The mesos line's icon (the meso bag).
const MESO_ICON: String = "#fUI/QuestIcon.img/7/0#"
const NOT_ENOUGH: String = (
	"Not enough materials, huh? No worries. Just come see me once you gather up the necessary items. There are "
	+ "numerous ways to obtain them, whether it be hunting or purchasing them from others, so keep going."
)
## Live breaks the line after "needed," though "or" would fit.
const CANT_CRAFT: String = (
	"Please check and see if you have all the items needed,\r\nor if your Etc inventory is full or not."
)


func talk() -> void:
	if await say(INTRO, false, true) != NEXT:
		return
	var rock_index: int = await ask_menu(MENU)
	if rock_index < 0 or rock_index >= ROCKS.size():
		return
	var choice: int = await ask_menu(RECIPE_MENUS[rock_index])
	var recipes: Array = RECIPES[rock_index]
	if choice < 0 or choice >= recipes.size():
		return
	var rock: int = ROCKS[rock_index]
	var materials: Array = recipes[choice]
	var answer: int = await ask_yes_no(get_offer(rock, materials))
	if answer == NO:
		await say(NOT_ENOUGH, false, true)
		return
	if answer != YES:
		return
	if not exchange(MESOS, materials, rock, 5):
		await say(CANT_CRAFT, false, true)
		return
	await say(
		todo(
			"Here, take the 5 #b#t%d#s#k. Even I have to admit, this is a masterpiece. Alright, if you need my " % rock
			+ "help, just come back and talk to me!"
		)
	)


## The Yes / No page of [param rock]'s recipe [param materials]: the drops counted and plural, the jewel or ingot
## alone, then the mesos.
static func get_offer(rock: int, materials: Array) -> String:
	var text: String = (
		"To make #b5 #t%d#s#k, I'll need the following items. Most of them can be obtained by hunting, so it won't "
		% rock
		+ "be terribly difficult for you to get them. What do you think? Do you want some?\r\n\r\n#b"
	)
	for material: Array in materials:
		var item_id: int = int(material[0])
		var count: int = int(material[1])
		text += (
			"#v%d# %d #t%d#s\r\n" % [item_id, count, item_id] if count > 1 else "#v%d# #t%d#\r\n" % [item_id, item_id]
		)
	return text + "%s %d mesos#k" % [MESO_ICON, MESOS]
