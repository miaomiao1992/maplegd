## A New Adventure Awaits, the start (CW script "q500008s"): the research report for Cherry at Ellinia Station. A
## permanent event quest (docs/roadmap/features.md §18): CW's script is server-side, so this stand-in follows the
## quest's own text and reward summary (M). Lines tagged TODO_DIALOG.
extends EventQuestScript

const CHERRY: int = 323
const ELLINIA_STATION: int = 10002090


func talk() -> void:
	if (
		await say(todo("I've just finished my latest research, and it needs to go across the sea."), false, true)
		!= NEXT
	):
		return
	if await ask_accept(
		todo(
			"Could you deliver my report to #b#p%d##k, the sailor who voyages to and from Ossyria? " % CHERRY
			+ "You can find her at #m%d#." % ELLINIA_STATION
		)
	) != YES:
		return
	start_quest()
