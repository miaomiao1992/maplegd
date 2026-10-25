## The Marks We Leave Behind, the start (CW script "q600004s"): Jay hands over the Adventurer's Journal, which starts
## and finishes the quest. A permanent event quest (docs/roadmap/features.md §18): CW's script is server-side, so this
## stand-in follows the quest's own text and reward summary (M). Lines tagged TODO_DIALOG.
extends EventQuestScript

const JOURNAL: int = 2430047


func talk() -> void:
	if await say(todo(get_info_line(quest, "1")), false, true) != NEXT:
		return
	if await ask_accept(todo("An adventurer like you could pick the trail back up. Will you take the journal?")) != YES:
		return
	if start_quest() and not complete_with([[JOURNAL, 1]]):
		await say(todo("Please make room in your Use inventory first."))
