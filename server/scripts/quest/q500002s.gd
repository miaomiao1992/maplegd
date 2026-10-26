## The One Who Sealed the Darkness, the start (CW script "q500002s"): Grendel, worried about the World Tree, sends the
## character to Dances with Balrog. A permanent event quest (docs/roadmap/features.md §18): CW's script is server-side,
## so this stand-in follows the quest's own text and reward summary (M). Lines tagged TODO_DIALOG.
extends EventQuestScript

const DANCES_WITH_BALROG: int = 502
const PERION: int = 10004000


func talk() -> void:
	if await say(
		todo("That bizarre cave entrance... I fear something is wrong beneath the #bWorld Tree#k."),
		false,
		true,
	) != NEXT:
		return
	if await ask_accept(
		todo(
			"Go to #m%d# and ask #b#p%d##k about it. But do not expect too much, as he is an "
			% [PERION, DANCES_WITH_BALROG]
			+ "incredibly taciturn man."
		)
	) != YES:
		return
	start_quest()
