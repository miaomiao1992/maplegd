## A Strange and Familiar Wood, the end (CW script "q500000e"): once Grendel has analyzed the spore ([constant
## ANALYZED]), Arwen gives the Strange Mushroom Spore Ring. A permanent event quest (docs/roadmap/features.md §18): CW's
## script is server-side, so this stand-in follows the quest's own text and reward summary (M). Lines tagged
## TODO_DIALOG.
extends EventQuestScript

## Grendel's analysis (quest 500000's npcSpeech), kept in the quest's progress (M).
const ANALYZED: String = "1"
const RING: int = 1112108


func talk() -> void:
	if session.character.quests.started.get(quest.id, "") != ANALYZED:
		await say(todo("Please go and speak with #b#p313##k."))
		return
	if await say(
		todo(
			"So that's what #p313# found... Thank you so much for going all that way. Please take this "
			+ "as a token of my thanks."
		),
		false,
		true,
	) != NEXT:
		return
	complete_with([[RING, 1]])
