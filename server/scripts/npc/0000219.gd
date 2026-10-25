## Cloy, the Pet Master in Henesys Park (CW script "cloy_219"), following Nexon's "petmaster" (OpenMG v12
## Scripts/victoria2.s, translated): its first three topics (the per-pet command lists cover pets CW doesn't have).
## Lines tagged TODO_DIALOG.
extends NpcScript

## Doofus (209) sells the Pet Food in Henesys (10001000).
const TOPICS: Array = [
	[
		"So you want to know more about pets. A long time ago I made a doll, sprinkled #t5180000# on it and cast a "
				+ "spell to create a magical animal. I know it sounds unbelievable, but they're dolls that truly came "
				+ "to life. They understand and obey people very well.",
		"But #t5180000# only appears a little, right at the base of the World Tree, so I can't give them much time to "
				+ "live... I know, it's very sad... but even if it becomes a doll again, I can always bring it back to "
				+ "life. Be nice to it while it's with you.",
		"Oh yes! They'll react when you give them special commands. You can scold them, pet them... it all depends on "
				+ "how you take care of them. They're afraid of being separated from their owners, so be nice to them "
				+ "and show them you love them. They can suddenly get sad...",
	],
	[
		"Depending on the command you give, pets may love it, hate it, or react in other ways. If you give a command "
				+ "and the pet obeys properly, closeness goes up. Double-click the pet to see its closeness, level, "
				+ "fullness and so on.",
		"Talk to your pet, pay attention to it, and its closeness will grow. Eventually its level will rise too. As "
				+ "the level rises, one day the pet may even talk a little, like a person. So try hard to raise it! "
				+ "Of course, it won't be that easy...",
		"They may just be living dolls, but they have a normal life, like us. So they get hungry too. #bFullness#k "
				+ "shows how hungry the pet is. 100 is the maximum, and the lower it gets, the hungrier the pet is. "
				+ "After a while it won't even obey your commands, so be careful about that.",
		"Oh yes! Pets can't eat people food. My disciple #b#p209##k sells #b#t2120000##k at the #m10001000# market. "
				+ "If you need food for your pet, go to #m10001000#. It's a good idea to keep a stock of food and feed "
				+ "your pet before it gets too hungry.",
	],
	[
		"Dying... well, they aren't technically ALIVE; they were given life by someone else, so I don't know if death "
				+ "is the right word. They're dolls with my magic power, and the power of #t5180000# makes objects "
				+ "alive. Of course, while alive, they're like a normal animal...",
		"After some time... this is certain, they stop moving. They simply go back to being dolls once the magic "
				+ "weakens and #t5180000# runs out. But that doesn't mean it stopped forever, because if you pour "
				+ "#t5180000# on it, it will come back to life.",
		"Even if they move again, it's sad to see them totally still. Be kind to them while they're alive, okay? Feed "
				+ "them well, too. Isn't it nice to know there's something alive that keeps you company and obeys only "
				+ "you?",
	],
]


func talk() -> void:
	if await say(todo("Hmm... are you by any chance raising one of my children? I perfected a spell that uses "
			+ "#t5180000# to breathe life into a doll. People call it a #bpet#k. If you have one, you can ask me "
			+ "anything."), false, true) != NEXT:
		return
	var topic: int = await ask_menu(todo("What would you like to know more about?\r\n#b#L0# Tell me more about pets."
			+ "#l\r\n#L1# How do I raise pets?#l\r\n#L2# Do pets die too?#l"))
	if topic < 0 or topic >= TOPICS.size():
		return
	var pages: Array = TOPICS[topic]
	var index: int = 0
	while index < pages.size():
		var answer: int = await say(todo(pages[index]), index > 0, index < pages.size() - 1)
		if answer == PREV:
			index -= 1
		elif answer == NEXT and index < pages.size() - 1:
			index += 1
		else:
			return
