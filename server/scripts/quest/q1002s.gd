## Roger's Apple, the start (CW script "q1002s"), following Nexon's "begin2" (OpenMG v12 Scripts/mapleIsland.s,
## translated): Roger halves the character's HP and gives Roger's Apple to eat. Lines tagged TODO_DIALOG.
extends QuestScript

const ROGERS_APPLE: int = 2010000
const MALE: int = 0


func talk() -> void:
	if get_character().stats.gender == MALE:
		if await say(
			todo(
				"Hey, you there! Can I talk to you for a minute? Haha! I'm #p3#, an instructor who helps "
				+ "new travelers like you."
			),
			false,
			true,
		) != NEXT:
			return
		if await say(
			todo(
				"Who told you to do THAT? HAHAHAH! You're a VERY curious traveler! Well, well, well... I do "
				+ "it because I want to. That's all."
			),
			true,
			true,
		) != NEXT:
			return
	else:
		if await say(
			todo(
				"Hey! You there! Are you free? Hehe... I'm #p3#, the instructor, and I love chatting with "
				+ "nice girls like you and, of course, helping out during the game."
			),
			false,
			true,
		) != NEXT:
			return
		if await say(
			todo(
				"Hey! Give me a minute of your time. I'll give you lots of valuable information. Anything "
				+ "for a cutie like you. Hahaha!!!"
			),
			true,
			true,
		) != NEXT:
			return
	if await say(todo("Alright! Let's have some fun! Yahh!"), true, true) != NEXT:
		return
	@warning_ignore("integer_division")
	change_hp(-get_hp() / 2)
	if await say(
		todo(
			"Surprised? You can't let your HP drop below 0, so I'll give you a #r#t2010000##k to eat. "
			+ "You can recover your strength that way. Open your inventory and double-click it."
		),
		true,
		true,
	) != NEXT:
		return
	await say(
		todo(
			"You'll have to eat every #t2010000# I gave you, but you can also recover HP by standing still, "
			+ "so come talk to me once you've fully recovered your HP."
		),
		true,
		false,
	)
	# The apple only once the start went through (a refused start gives nothing).
	if start_quest() and not give_quest_item(ROGERS_APPLE):
		await say(todo("Didn't you eat a little too much?"))
