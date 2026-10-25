## Joel, Ellinia Station's ticketing usher (CW script "sell_ticket", Nexon's name). Orbis isn't released in CW, so
## no ticket is sold: a stand-in (M; v40b 1032007 and Nexon's "sell_ticket" only sell Orbis rides). Tagged
## TODO_DIALOG.
extends NpcScript


func talk() -> void:
	await say(todo("The ship to Orbis isn't sailing yet. Please check back later."))
