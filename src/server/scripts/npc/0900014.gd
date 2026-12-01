## Chun Ji, in Kerning City's Construction Site (CW script "chunji_900014"), following the refusal of Nexon's
## "Event04" (OpenMG v12 Scripts/event.s, translated); her event trade is skipped. Tagged TODO_DIALOG.
extends NpcScript


func talk() -> void:
	await say(todo("A nobody... Leave me alone..."))
