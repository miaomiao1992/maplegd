## A Strange and Familiar Wood, the start (CW script "q500000s"): Arwen asks the character to take her Strange Mushroom
## Spore to Grendel. A permanent event quest (docs/roadmap/features.md §18): CW's script is server-side, so this stand-
## in follows the quest's own text and reward summary (M). Lines tagged TODO_DIALOG.
extends EventQuestScript

const SPORE: int = 4031080
const GRENDEL: int = 313


func talk() -> void:
	if await say(
		todo(
			"Oh, a visitor! Could you help me? I found this #b#i%d# #t%d##k deep in the forest, and I have "
			% [SPORE, SPORE]
			+ "never seen anything like it."
		),
		false,
		true,
	) != NEXT:
		return
	if await ask_accept(
		todo(
			"Would you take it to #b#p%d##k so he can analyze it? Then come back and tell me what " % GRENDEL
			+ "he says."
		)
	) != YES:
		return
	if start_quest() and not give_quest_item(SPORE):
		await say(todo("Please make room in your Etc. inventory first."))
