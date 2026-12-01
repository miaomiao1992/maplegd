## Cherry, Ellinia Station's boarding usher (CW script "get_ticket", Nexon's name). Orbis isn't released in CW, so
## no one boards: a stand-in (M). Tagged TODO_DIALOG.
extends NpcScript


func talk() -> void:
	await say(todo("We're not boarding passengers for Orbis yet. Please check back later."))
