## Casey, the Master of MiniGame in Henesys (CW script "casey_228"), following Nexon's "minigame00" greeting
## (OpenMG v12 Scripts/minigame.s, translated); CW makes the Omok sets and Match Cards through her quests
## 80001-80007. Lines tagged TODO_DIALOG.
extends NpcScript


func talk() -> void:
	await say(
		todo(
			"Hey, looks like you need a little break from hunting. You should be enjoying life like me. Well, "
			+ "if you have some items, I can trade you an item used to play minigames."
		)
	)
