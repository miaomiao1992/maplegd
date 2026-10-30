## Arwen the Fairy, in Ellinia (CW script "arwen_304"), the fairies' master alchemist: she makes a Moon Rock, a Star
## Rock or a Black Feather from their materials and mesos. Her lines, the trades and the pages' buttons are CW's (the
## user's live screenshots, 2026-10-30; docs/dialogue/304.md) but for two stand-ins from Nexon's "owen" (OpenMG v12
## Scripts/victoria2.s, translated), tagged TODO_DIALOG: who gets the trades (a job and level 40 or more; anyone else
## gets one refusal) and the line after a successful trade.
extends NpcScript

const MIN_LEVEL: int = 40
const INTRO: String = (
	"Yeah... I am the fairies' master alchemist. The fairies aren't supposed to be in contact with humans for long... "
	+ "A strong person like you will be fine, though. I'll make you a special item if you get me the materials."
)
const MENU: String = "What do you want to make?\r\n#b#L0##t4010107##l\r\n#L1##t4020109##l\r\n#L2##t4031033##l#k"
## Per menu item: [product, mesos, [[material, count]...], offer, after No, without the materials, whether that
## last page has OK (else Next)].
const TRADES: Array = [
	[
		4010107,
		10000,
		[[4010100, 1], [4010101, 1], [4010102, 1], [4010103, 1], [4010104, 1], [4010105, 1], [4010106, 1]],
		(
			"So you want to make a Moon Rock? To do that, I need one each of these refined materials: #b#t4010100#, "
			+ "#t4010101#, #t4010102#, #t4010103#, #t4010104#, #t4010105#, and #t4010106##k. Throw in 10,000 Mesos "
			+ "and I'll make it for you."
		),
		"It's not easy to make a Moon Rock. Please get the materials ready.",
		(
			"Are you sure you have everything? Please check if you have enough mesos and one of each of the refined "
			+ "#b#t4010100#, #t4010101#, #t4010102#, #t4010103#, #t4010104#, #t4010105#, and #t4010106##k."
		),
		false,
	],
	[
		4020109,
		15000,
		[
			[4020100, 1],
			[4020101, 1],
			[4020102, 1],
			[4020103, 1],
			[4020104, 1],
			[4020105, 1],
			[4020106, 1],
			[4020107, 1],
			[4020108, 1],
		],
		(
			"So you want to make a Star Rock? To do that, I need one each of these refined materials: #b#t4020100#, "
			+ "#t4020101#, #t4020102#, #t4020103#, #t4020104#, #t4020105#, #t4020106#, #t4020107#, and "
			+ "#t4020108##k. Throw in 15,000 Mesos and I'll make it for you."
		),
		"It's not easy to make a Star Rock. Please get the materials ready.",
		(
			"Are you sure you have everything? Please check if you have enough Mesos and one of each of the refined "
			+ "#b#t4020100#, #t4020101#, #t4020102#, #t4020103#, #t4020104#, #t4020105#, #t4020106#, #t4020107#, "
			+ "and #t4020108##k."
		),
		false,
	],
	[
		4031033,
		30000,
		[[4001008, 1], [4010107, 1], [4020108, 1]],
		(
			"So you want to make a Black Feather? To do that, I need #b1 #t4001008#, 1 #t4010107#, and 1 "
			+ "#t4020108##k. Throw in 30,000 Mesos and I'll make it for you. Oh yeah, this feather is a very special "
			+ "item, so it'll disappear if you drop it. You also won't be able to give it away to someone else."
		),
		"It's not easy to make a Black Feather. Please get the materials ready.",
		(
			"Are you sure you have everything? Please check if you have enough Mesos, #b1 #t4001008#, 1 #t4010107#, "
			+ "and 1 #t4020108##k ready for me."
		),
		true,
	],
]


func talk() -> void:
	if get_job() == 0 or get_level() < MIN_LEVEL:
		await say(todo("I make valuable and rare items, but unfortunately I can't make them for a stranger like you."))
		return
	if await say(INTRO, false, true) != NEXT:
		return
	var choice: int = await ask_menu(MENU)
	if choice < 0 or choice >= TRADES.size():
		return
	var trade: Array = TRADES[choice]
	var answer: int = await ask_yes_no(str(trade[3]))
	if answer == NO:
		await say(str(trade[4]), false, true)
		return
	if answer != YES:
		return
	var product: int = int(trade[0])
	if not exchange(int(trade[1]), trade[2], product):
		await say(str(trade[5]), false, not bool(trade[6]))
		return
	await say(
		todo(
			"Nice, take this #t%d#. It's well made; it's important to use good materials. If you ever need my "
			% product
			+ "help, count on me, okay?"
		)
	)
