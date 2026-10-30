## Mike, the guard in Perion's dungeon entrance (CW script "mike_513"). His line is CW's (the user's live screenshot,
## 2026-10-30, without any quest; docs/dialogue/513.md). Nexon's "mike" (OpenMG v12 Scripts/victoria2.s) goes on
## about v83's quest 2048 after it; CW gives Mike no quests.
extends NpcScript


func talk() -> void:
	await say(
		"Go through here and you'll find the Center Dungeon of Victoria Island. Please be careful...",
		false,
		true,
	)
