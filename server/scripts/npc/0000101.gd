## Phil, Lith Harbor's cab driver (CW script "npc_101"): a menu of the town guide, the ride and the job guide. Every
## line, the destinations and fares are CW's (the user's screenshots, 2026-10-30 and 2026-11-02; docs/dialogue/101.md),
## the Beginner destination menu included. The job guide turns characters under level 10 away (assumed: the level, not
## the job, as the line says). The ride is [RegularCab]'s with Phil's own lines.
extends RegularCab

const MAIN_MENU: String = (
	"Is there anything you need?\r\n#L0##bWhat kind of towns are here in Victoria Island?#k#l\r\n"
	+ "#L1##bPlease take me somewhere else.#k#l\r\n#L2##bI want to change my job.#k#l"
)
const TOWN_MENU: String = (
	"There are 6 big towns here in Victoria Island. Which of those do you want to know more of?\r\n"
	+ "#L0##bLith Harbor#k#l\r\n#L1##bPerion#k#l\r\n#L2##bEllinia#k#l\r\n#L3##bHenesys#k#l\r\n#L4##bKerning City#k#l"
)
## The town guide's pages, in [constant TOWN_MENU]'s order.
const TOWNS: Array[Array] = [
	[
		(
			"The town you are at is Lith Harbor! All right, I'll explain to you more about #b Lith Harbor#k. It's the "
			+ "place you landed on Victoria Island by riding the Victoria. That's Lith Harbor. A lot of Beginners who "
			+ "just got here from Maple Island start their journey here."
		),
		(
			"It's a quiet town with a wide body of water on the back of it, thanks to the fact that the harbor is "
			+ "located at the west end of the island. Most of the people here are, or used to be, fishermen, so they "
			+ "may look intimidating, but if you strike up a conversation with them, they'll be friendly to you."
		),
		(
			"Around town lies a beautiful prairie. Most of the monsters there are small and gentle, perfect for "
			+ "beginners. If you haven't chosen your job yet, this is a good place to boost up your level."
		),
	],
	[
		(
			"All right, I'll explain to you more about #bPerion#k. It's a warrior town located at the northernmost "
			+ "part of Victoria Island, surrounded by rocky mountains. With an unfriendly atmosphere, only the strong "
			+ "survive there."
		),
		(
			"Around the highland you'll find a really skinny tree, wild hogs running around the place, and monkeys "
			+ "that live all over the island. There's also a deep valley, and when you go deep into it, you'll find a "
			+ "humongous dragon with the power to match his size. Better go in there very carefully, or don't go at "
			+ "all."
		),
		(
			"If you want to be a #bWarrior#k, then find #rDances with Balrog#k, the chief of Perion. If you're level "
			+ "10 or higher, he may make you a warrior after all. If not, better keep training yourself until you "
			+ "reach that level."
		),
	],
	[
		(
			"All right, I'll explain to you more about #bEllinia#k. It's a magician town located at the far east of "
			+ "Victoria Island, and covered in tall, mystic trees. You'll find some fairies there, too; They don't "
			+ "like humans in general so it'll be best for you to be on their good side and stay quiet."
		),
		(
			"Near the forest you'll find green slimes, walking mushrooms, monkeys and zombie monkeys all residing "
			+ "there. Walk deeper into the forest and you'll find witches with the flying broomstick navigating the "
			+ "skies. A word of warning: unless you are really strong, I recommend you don't go near them."
		),
		(
			"If you want to be a #bMagician#k, search for #rGrendel the Really Old#k, the head wizard of Ellinia. He "
			+ "may make you a wizard if you're at or above level 10. If that's not the case, you may have to hunt "
			+ "more and train yourself to get there."
		),
	],
	[
		(
			"All right, I'll explain to you more about #bHenesys#k. It's a bowman town located at the southernmost "
			+ "part of the island, made on a flatland in the midst of a deep forest and prairies. The weather's just "
			+ "right, and everything is plentiful around that town, perfect for living. Go check it out."
		),
		(
			"Around the prairie, you'll find weak monsters such as snails, mushrooms, and pigs. According to what I "
			+ "hear, though, in the deepest part of the Pig Park, which is connected to the town somewhere, you'll "
			+ "find a humongous, powerful mushroom called Mushmom every now and then."
		),
		(
			"If you want to be a #bBowman#k, you need to go see #rAthena Pierce#k at Henesys. With a level at or "
			+ "above 10, she may make you one afterall. If not, go train yourself, make yourself stronger, then try "
			+ "again."
		),
	],
	[
		(
			"All right, I'll explain to you more about #bKerning City#k. It's a thief town located at the northwest "
			+ "part of Victoria Island, and there are buildings up there that have just this strange feeling around "
			+ "them. It's mostly covered in black clouds, but if you can go up to a really high place, you'll be able "
			+ "to see a very beautiful sunset there."
		),
		(
			"From Kerning City, you can go into several dungeons. You can go to a swamp where alligators and snakes "
			+ "abound, or hit the subway full of ghosts and bats. In the deepest part of the underground, you'll find "
			+ "Lace, who is just as big and dangerous as a dragon."
		),
		(
			"If you want to be a #bThief#k, seek the #rDark Lord#k of Kerning City. He may well make you a Thief if "
			+ "you're at or above level 10. If not, go hunt and train yourself to reach there."
		),
	],
]
const JOB_MENU: String = (
	"Once you reach level 10, you'll be able to take on a job in one of the villages on Victoria Island. Is there a "
	+ "particular job you'd like to learn more about?\r\n#L0##bSwordsman#k#l\r\n#L1##bMagician#k#l\r\n"
	+ "#L2##bArcher#k#l\r\n#L3##bRogue#k#l"
)
## The job guide below this level says [constant LEVEL_TOO_LOW] instead of [constant JOB_MENU].
const JOB_LEVEL: int = 10
const LEVEL_TOO_LOW: String = "You need to reach at least level 10 for job advancement."
## The job guide's line per [constant JOB_MENU] item.
const JOBS: Array[String] = [
	"If you want to become a Swordsman, head to #bPerion#k, the village of the Warriors, and meet #bDances with Balrog#k.",
	(
		"If you want to become a Magician, head to #bEllinia#k, the village of the forest fairies, and meet "
		+ "#bGrendel the Really Old#k."
	),
	"If you want to become an Archer, head to #bHenesys#k, the village of the Archers, and meet #bAthena Pierce#k.",
	"If you want to become a Rogue, head to #bKerning City#k, the city of Thieves, and meet #bDark Lord#k.",
]


func _init() -> void:
	destinations = [[10004000, 1200], [10002000, 1200], [10001000, 800], [10003000, 1000]]
	beginner_menu = "There's a special 90% discount for all beginners. All right, where would you want to go?"
	beginner_unit = "Mesos"
	menu = (
		"Oh you aren't a beginner, huh? Then I'm afraid I may have to charge you full price. Where would you like to "
		+ "go?"
	)
	question = (
		"I guess you don't need to be here. Do you really want to move to #b#m%d##k? Well it'll cost you "
		+ "#b%d meso#k. What do you think?"
	)
	declined = "There's a lot to see in this town, too. Let me know if you want to go somewhere else."
	no_mesos = "You don't have enough mesos. With your abilities, you should have more than that!"


func talk() -> void:
	match await ask_menu(MAIN_MENU):
		0:
			var town_index: int = await ask_menu(TOWN_MENU)
			if town_index >= 0 and town_index < TOWNS.size():
				await say_pages(TOWNS[town_index])
		1:
			await ride()
		2:
			if get_level() < JOB_LEVEL:
				await say(LEVEL_TOO_LOW, false, true)
				return
			var job: int = await ask_menu(JOB_MENU)
			if job >= 0 and job < JOBS.size():
				await say(JOBS[job], false, true)
