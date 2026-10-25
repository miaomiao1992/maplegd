## The Fourth Mark, the end (CW script "q600008e"): the nameless thief in Kerning City sells the fifth page for 10
## mesos. A permanent event quest (docs/roadmap/features.md §18): CW's script is server-side, so this stand-in follows
## the quest's own text and reward summary (M). Lines tagged TODO_DIALOG.
extends EventQuestScript

const PRICE: int = 10
const PAGE: int = 2430051


func talk() -> void:
	if await ask_yes_no(todo("Lookin' for a page of some old journal? It's yours for #b10 mesos#k.")) != YES:
		return
	if not gain_mesos(-PRICE):
		await say(todo("No mesos, no page."))
		return
	if not complete_with([[PAGE, 1]]):
		gain_mesos(PRICE)
