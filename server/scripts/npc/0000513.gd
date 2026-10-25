## Mike, the guard in Perion's dungeon entrance (CW script "mike_513"), following the first line of Nexon's "mike"
## (OpenMG v12 Scripts/victoria2.s, translated; the rest is v83's quest 2048). Tagged TODO_DIALOG.
extends NpcScript


func talk() -> void:
	await say(todo("Go through here and you'll find Victoria Island's Central Dungeon. Be careful..."))
