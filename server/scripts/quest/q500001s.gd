## Beyond the Unknown, the start (CW script "q500001s"): Arwen sends the character to the bizarre cave entrance in the
## Tree Tunnel north of Ellinia. A permanent event quest (docs/roadmap/features.md §18): CW's script is server-side, so
## this stand-in follows the quest's own text and reward summary (M). Lines tagged TODO_DIALOG.
extends EventQuestScript

const TREE_TUNNEL: int = 10002071


func talk() -> void:
	if await say(
		todo(
			"About the #b#t4031080##k from last time... I think it came from a #bbizarre cave entrance#k "
			+ "someone saw in #m%d#." % TREE_TUNNEL
		),
		false,
		true,
	) != NEXT:
		return
	if (
		await ask_accept(todo("Could you go there and look around the entrance for me? Bring back anything you find."))
		!= YES
	):
		return
	start_quest()
