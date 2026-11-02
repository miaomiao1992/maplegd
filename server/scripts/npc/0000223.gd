## Trainer Frod, at the top of the Pet-Walking Road (CW script "trainer_frod_223"): Bartos's letter, with a pet out,
## gives that pet 8 closeness (the user's note) and is taken. Live lines: no letter, the letter's two pages (the user's
## screenshots, 2026-11-02; docs/dialogue/223.md). Stand-ins (Nexon's "pet_letter", OpenMG v12 Scripts/victoria2.s,
## translated; tagged TODO_DIALOG): no pet out, the letter missing at the end.
extends NpcScript

const LETTER: int = 4031035
const CLOSENESS: int = 8
const NO_LETTER: String = (
	"My brother told me to take care of the pet obstacle course, but...since I'm so far away from him, I can't help "
	+ "but want to goof around... Hehe, since I don't see him, might as well just chill for a few minutes."
)
## The letter's pages: the closeness is raised between them.
const LETTER_PAGES: Array[String] = [
	(
		"Eh, that's my brother's letter! Probably scolding me, because he thinks I'm being lazy or something... Eh? "
		+ "Ahhh... You followed my brother's advice and trained your pet and got up here, huh? Nice!! Since you worked "
		+ "hard to get here, I'll raise your closeness level with your pet."
	),
	(
		"What do you think? Wouldn't you say you've gotten much closer with your pet? If you have time, train your pet "
		+ "again on this obstacle course...with my brother's permission, of course."
	),
]


func talk() -> void:
	if count_item(LETTER) == 0:
		await say(NO_LETTER)
		return
	if await say(LETTER_PAGES[0], false, true) != NEXT:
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
	# Live, the second page has Back and Next; Back shows the first page again (without another raise) and Next on
	# the second ends the chat (neither is recorded).
	var index: int = 1
	while true:
		var answer: int = await say(LETTER_PAGES[index], index > 0, true)
		if answer == PREV:
			index = 0
		elif answer == NEXT and index == 0:
			index = 1
		else:
			return
