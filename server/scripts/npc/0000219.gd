## Cloy, the Pet Master in Henesys Park (CW script "cloy_219"): a greeting, then a menu of twelve questions about
## pets, each answered in a few pages; the last one sells the Pet Ability Transfer Scroll for 250,000 mesos. Every
## line is CW's (the user's live screenshots, 2026-11-02; docs/dialogue/219.md). Not recorded: what Next on an
## answer's last page does (the clone ends the chat), and what follows a bought scroll or No (the chat ends).
extends NpcScript

const TRANSFER_SCROLL: int = 4160000
const TRANSFER_PRICE: int = 250000
const GREETING: String = (
	"Hmm...are you raising one of my kids, by any chance? I perfected a spell that uses #t5180000# to bring life to "
	+ "a doll. People call it a #bPet#k. If you have one with you, feel free to ask me questions."
)
const MENU: String = (
	"What do you want to know more about?\r\n#b#L0#Tell me more about pets.#l\r\n#L1#How do I raise pets?#l\r\n"
	+ "#L2#Do pets die too?#l\r\n#L3#What are the commands for #t5000000# and #t5000004#?#l\r\n"
	+ "#L4#What are the commands for #t5000001#?#l\r\n#L5#What are the commands for #t5000002# and #t5000005#?#l\r\n"
	+ "#L6#What are the commands for #t5000003#?#l\r\n#L7#What are the commands for #t5000007#?#l\r\n"
	+ "#L8#What are the commands for #t5000008#?#l\r\n#L9#What are the commands for #t5000006#?#l\r\n"
	+ "#L10#What are the commands for #t5000009# and #t5000010#?#l\r\n"
	+ "#L11#Please teach me about transferring pet ability points.#l#k"
)
## The commands pages' common start, after the pet's name.
const COMMANDS_INTRO: String = (
	"#k. The level mentioned next to the command shows the pet level required for it to respond."
)
## The answers' pages, in [constant MENU]'s order (the transfer scroll's is [constant TRANSFER_PAGE]).
const ANSWERS: Array[Array] = [
	[
		(
			"So you want to know more about Pets. Long ago I made a doll, sprayed #t5180000# on it, and cast a "
			+ "spell on it to create a magical animal. I know it sounds unbelievable, but that doll became an actual "
			+ "living thing, and other dolls can too. They understand and follow people very well."
		),
		(
			"But only a little #t5180000# comes out at the very bottom of the World Tree, so I can't give a Pet too "
			+ "much time to live... I know, it's very unfortunate... but even if it becomes a doll again, I can "
			+ "always bring it back to life. So be good to it while you have it with you."
		),
		(
			"Oh yeah, they'll react when you give them special commands. You can scold them, love them...it all "
			+ "depends on how you take care of them. They are afraid to leave their masters, so be nice to them, and "
			+ "show them love. They can get sad and lonely fast..."
		),
	],
	[
		(
			"Depending on the command you give, pets can love it, hate, and display other kinds of reactions to it. "
			+ "If you give the pet a command and it follows you well, your closeness goes up. Double-click on the pet "
			+ "and you can check its closeness, level, fullness and other stats."
		),
		(
			"Talk to the pet, pay attention to it, and its intimacy level will go up and eventually its overall level "
			+ "will go up too. As the intimacy level rises, the pet's overall level will rise soon after. As the "
			+ "overall level rises, one day the pet may even talk like a person a little bit, so try hard raising it. "
			+ "Of course, it won't be easy doing so..."
		),
		(
			"A pet may be a doll brought to life, but as a living thing, it can feel hunger. #bFullness#k shows the "
			+ "pet's level of hunger. 100 is the max, and the lower it gets, the hungrier the pet becomes. After a "
			+ "while, it won't even follow your commands, and it'll be on the offensive, so watch out for that."
		),
		(
			"Oh yes! Pets can't eat normal human food. Instead, my disciple #b#p209##k sells #b#t2120000##k at the "
			+ "Henesys market, so if you need food for your pet, go there. Other merchants should be selling "
			+ "#t2120000# as well. It'll be a good idea to buy the food in advance and feed the pet before it gets "
			+ "really hungry."
		),
		(
			"Oh, and if you don't feed your pet for a long period of time, it goes back home by itself. You can take "
			+ "it out of its home and feed it, but it's not really good for the pet's health, so try feeding it on a "
			+ "regular basis so it doesn't go down to that level, all right? I think this will do."
		),
	],
	[
		(
			"Dying... Well, they aren't technically ALIVE per se, so I don't know if 'dying' is the right term to "
			+ "use. They are dolls brought to life, of a sort, with the #t5180000# and my own enchantments. But WHILE "
			+ "they're with us, please treat them as you would any other living creature."
		),
		(
			"After some time...that's correct, they stop moving. They just turn back to being a doll, after the "
			+ "effect of magic dies down and the #t5180000# dries out. But that doesn't mean it's stopped forever, "
			+ "because if you pour more #t5180000# over it, it'll to be back alive."
		),
		(
			"It's sad to see them stop moving, even if they could move again someday. Please be nice to them while "
			+ "they're with you. Feed them well, too. Isn't it nice to know that there's a living creature that "
			+ "follows and listens to only you?"
		),
	],
	[
		(
			"These are the commands for #r#t5000000# and #t5000004#" + COMMANDS_INTRO
			+ "\r\n#bsit#k(level 1 ~ 30)\r\n#bbad, no, badgirl, badboy#k(level 1 ~ 30)"
			+ "\r\n#bstupid, ihateyou, dummy#k(level 1 ~ 30)\r\n#biloveyou#k(level 1 ~ 30)\r\n#bpoop#k(level 1 ~ 30)"
			+ "\r\n#btalk, say, chat#k(level 10 ~ 30)\r\n#bcutie#k(level 10 ~ 30)\r\n#bup, stand, rise#k(level 20 ~ 30)"
		),
	],
	[
		(
			"These are the commands for #r#t5000001#" + COMMANDS_INTRO
			+ "\r\n#bsit#k(level 1 ~ 30)\r\n#bbad, no, badgirl, badboy#k(level 1 ~ 30)"
			+ "\r\n#bstupid, ihate you, baddog, dummy#k(level 1 ~ 30)\r\n#biloveyou#k(level 1 ~ 30)"
			+ "\r\n#bpee#k(level 1 ~ 30)\r\n#btalk, say, chat#k(level 10 ~ 30)\r\n#bdown#k(level 10 ~ 30)"
			+ "\r\n#bup, stand, rise#k(level 20 ~ 30)"
		),
	],
	[
		(
			"These are the commands for #r#t5000002# and #t5000005#" + COMMANDS_INTRO
			+ "\r\n#bsit#k(level 1 ~ 30)\r\n#bbad, no, badgirl, badboy#k(level 1 ~ 30)"
			+ "\r\n#bup, stand, rise#k(level 1 ~ 30)\r\n#biloveyou#k(level 1 ~ 30)\r\n#bpoop#k(level 1 ~ 30)"
			+ "\r\n#btalk, say, chat#k(level 10 ~ 30)\r\n#bhug#k(level 10 ~ 30)"
			+ "\r\n#bsleep, sleepy, gotobed#k(level 20 ~ 30)"
		),
	],
	[
		(
			"These are the commands for #r#t5000003#" + COMMANDS_INTRO
			+ "\r\n#bsit#k(level 1 ~ 30)\r\n#bbad, no, badgirl, badboy#k(level 1 ~ 30)"
			+ "\r\n#bup, stand, rise#k(level 1 ~ 30)\r\n#biloveyou#k(level 1 ~ 30)\r\n#bpee#k(level 1 ~ 30)"
			+ "\r\n#btalk, say, chat#k(level 10 ~ 30)\r\n#bthelook, charisma#k(level 10 ~ 30)"
			+ "\r\n#bdown#k(level 10 ~ 30)\r\n#bgoodboy, goodgirl#k(level 20 ~ 30)"
		),
	],
	[
		(
			"These are the commands for #r#t5000007#" + COMMANDS_INTRO
			+ "\r\n#bsit#k(level 1 ~ 30)\r\n#bbad, no, badgirl, badboy#k(level 1 ~ 30)\r\n#bpoop#k(level 1 ~ 30)"
			+ "\r\n#biloveyou#k(level 1 ~ 30)\r\n#bhand#k(level 1 ~ 30)\r\n#bstupid, ihateyou, dummy#k(level 1 ~ 30)"
			+ "\r\n#btalk, chat, say#k(level 10 ~ 30)\r\n#bsmile#k(level 10 ~ 30)"
			+ "\r\n#bthelook, charisma#k(level 20 ~ 30)"
		),
	],
	[
		(
			"These are the commands for #r#t5000008#" + COMMANDS_INTRO
			+ "\r\n#bsit#k(level 1 ~ 30)\r\n#bchill, relax#k(level 1 ~ 30)\r\n#bbad, no, badgirl, badboy#k(level 1 ~ 30)"
			+ "\r\n#bpoop#k(level 1 ~ 30)\r\n#biloveyou#k(level 1 ~ 30)\r\n#bup, stand, rise#k(level 1 ~ 30)"
			+ "\r\n#btalk, chat, say#k(level 10 ~ 30)\r\n#bletsplay#k(level 10 ~ 30)\r\n#bmeh, bleh#k(level 10 ~ 30)"
			+ "\r\n#bsleep#k(level 20 ~ 30)"
		),
	],
	[
		(
			"These are the commands for #r#t5000006#" + COMMANDS_INTRO
			+ "\r\n#bsit#k(level 1 ~ 30)\r\n#bbad, no, badgirl, badboy#k(level 1 ~ 30)"
			+ "\r\n#bstupid, ihateyou, baddog, dummy#k(level 1 ~ 30)\r\n#bhand#k(level 1 ~ 30)\r\n#bpoop#k(level 1 ~ 30)"
			+ "\r\n#biloveyou#k(level 1 ~ 30)\r\n#bdown#k(level 10 ~ 30)\r\n#btalk, chat, say#k(level 10 ~ 30)"
			+ "\r\n#bup, stand, rise#k(level 20 ~ 30)"
		),
	],
	[
		(
			"These are the commands for #r#t5000009# and #t5000010#" + COMMANDS_INTRO
			+ "\r\n#bsit#k(Level 1 ~ 30)\r\n#bbad, no, badboy, badgirl#k(Level 1 ~ 30)\r\n#biloveyou#k(Level 1 ~ 30)"
			+ "\r\n#bpoop#k(Level 1 ~ 30)\r\n#bsmile, laugh#k(Level 1 ~ 30)\r\n#bstupid, ihateyou, dummy#k(Level 1 ~ 30)"
			+ "\r\n#btalk, chat, say#k(Level 10 ~ 30)\r\n#bcutie#k(Level 10 ~ 30)\r\n#bsleep, nap, sleepy#k(Level 20 ~ 30)"
		),
	],
]
const TRANSFER_PAGE: String = (
	"In order to transfer the pet's closeness and level, a #t4160000# is required. If you take this scroll to "
	+ "#p317# in Ellinia, she will transfer the level and closeness of one pet to another. I am offering it "
	+ "especially to you because I can feel your fondness for your pet. However, I can't give it out for free. It's "
	+ "yours for 250,000 Mesos. Oh, I almost forgot! Even if you have this scroll, it is of no use if you do not "
	+ "have a new pet to transfer the level and closeness to."
)


func talk() -> void:
	if await say(GREETING, false, true) != NEXT:
		return
	var choice: int = await ask_menu(MENU)
	if choice >= 0 and choice < ANSWERS.size():
		# Next on an answer's last page isn't recorded; the chat ends.
		await say_pages(ANSWERS[choice])
	elif choice == ANSWERS.size():
		await _sell_transfer_scroll()


func _sell_transfer_scroll() -> void:
	if await say(TRANSFER_PAGE, false, true) != NEXT:
		return
	if await ask_yes_no("250,000 mesos will be deducted. Do you really want to buy it?") != YES:
		return
	# A bought scroll's line (if any) isn't recorded; the chat ends.
	if not exchange(TRANSFER_PRICE, [], TRANSFER_SCROLL):
		await say("Please check if your inventory has an empty slot or you don't have enough mesos.")
