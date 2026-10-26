## Roger's Apple, the end (CW script "q1002e"), following Nexon's "begin2" (OpenMG v12 Scripts/mapleIsland.s,
## translated): with no apple left (the complete check) and full HP, Roger gives EXP and 3 Red and 3 Blue Potions
## (Nexon's rewards; CW's Act/1 is empty and its script isn't public). Lines tagged TODO_DIALOG.
extends QuestScript

const REWARD_EXP: int = 2
const RED_POTION: int = 2000000
const BLUE_POTION: int = 2000003
const POTIONS: int = 3


func talk() -> void:
	if get_hp() < get_max_hp():
		await say(
			todo(
				"You haven't fully recovered your strength. Did you really eat the #t2010000# I gave you? Are "
				+ "you sure?"
			)
		)
		return
	if await say(
		todo(
			"What do you do if you want to pick an item up? It's easy, right? You can set it as a "
			+ "#bhotkey#k in the bottom right corner of the screen. You didn't know that, did you? Hahaha!"
		),
		false,
		true,
	) != NEXT:
		return
	if await say(
		todo(
			"Alright! You've learned a lot, so here's a little gift. You don't need to thank me for "
			+ "learning a skill. Use it when you need it."
		),
		true,
		true,
	) != NEXT:
		return
	await say(
		todo("That's all I can teach you. It's sad, but I have to say goodbye. Take care out there. See you..."),
		true,
		false,
	)
	# The rewards only once the completion went through.
	if not complete_quest():
		return
	gain_exp(REWARD_EXP)
	give_quest_item(RED_POTION, POTIONS)
	give_quest_item(BLUE_POTION, POTIONS)
