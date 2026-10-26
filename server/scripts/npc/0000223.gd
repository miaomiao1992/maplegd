## Trainer Frod, at the top of the Pet-Walking Road (CW script "trainer_frod_223"), following Nexon's "pet_letter"
## (OpenMG v12 Scripts/victoria2.s, translated): Bartos's letter, with a pet out, gives that pet 2 closeness.
## Lines tagged TODO_DIALOG.
extends NpcScript

const LETTER: int = 4031035
const CLOSENESS: int = 2


func talk() -> void:
	if count_item(LETTER) == 0:
		await say(
			todo(
				"My brother told me to take care of the obstacle course, but... since I'm so far away from "
				+ "him, I can't resist goofing off... hehe. He doesn't see me in person anyway, so I think I can just "
				+ "relax for a few minutes."
			)
		)
		return
	if await say(
		todo(
			"Yay, it's a letter from my brother! Probably scolding me for thinking I'm not working... hm? "
			+ "Ahhh... you followed my brother's advice, trained your pet and came up here, huh? Nice! Since you "
			+ "worked hard to get here, I'll raise your closeness with your pet."
		),
		false,
		true,
	) != NEXT:
		return
	if ServerPets.get_pet(session.character).is_empty():
		await say(
			todo(
				"Hmm... did you really come here with your pet? These obstacles are for pets. What are you "
				+ "doing here without one? You must be kidding!!!"
			)
		)
		return
	if not take_item(LETTER):
		await say(
			todo(
				"Hey, do you really have my brother's letter? Go to your Etc. inventory and check whether the "
				+ "letter is really there!"
			)
		)
		return
	ServerPets.add_closeness(server, session, CLOSENESS)
	await say(
		todo(
			"What do you think? Don't you feel much closer to your pet? If you have time, train your pet on "
			+ "this obstacle course again... with my brother's permission, of course."
		)
	)
