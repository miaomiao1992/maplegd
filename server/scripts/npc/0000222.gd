## Trainer Bartos, at the start of the Pet-Walking Road (CW script "trainer_bartos_222"), following Nexon's
## "pet_lifeitem" (OpenMG v12 Scripts/victoria2.s, translated): his letter for the obstacle course (the Life Scroll
## branch is v83's pet revival, which CW does with the Water of Life alone). Lines tagged TODO_DIALOG.
extends NpcScript

const LETTER: int = 4031035
const FROD: int = 223


func talk() -> void:
	if count_item(LETTER) > 0:
		await say(
			todo(
				"Take that letter, jump over the obstacles with your pet and bring the letter to my brother "
				+ "#p%d#. Give him the letter and something good will happen to your pet." % FROD
			)
		)
		return
	var answer: int = await ask_yes_no(
		todo(
			"This is a road where you can go for a walk with your pet. You can just "
			+ "walk along it, or you can train your pet to get through obstacles. If you don't feel very close to "
			+ "your pet yet, that could be a problem, since it won't obey you much... so, what do you think? Do you "
			+ "want to train your pet?"
		)
	)
	if answer == NO:
		await say(todo("Hmm... too busy to do it right now? Anyway, if you want to, come back and find me."))
	elif answer == YES:
		if not give_item(LETTER):
			await say(
				todo(
					"Your Etc. inventory is full! I can't give you the letter unless there's room in your "
					+ "inventory. Free up a slot and then talk to me."
				)
			)
			return
		await say(
			todo(
				"All right, here's the letter. He wouldn't know I sent you if you went there directly. Get "
				+ "through the obstacles with your pet, go all the way to the top and then talk to #p%d# to give "
				% FROD
				+ "him the letter. It won't be hard if you pay attention to your pet as you go through the obstacles. "
				+ "Good luck!"
			)
		)
