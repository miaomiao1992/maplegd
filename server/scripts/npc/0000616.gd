## The Bluebell Bud in Sleepy Dungeon I (CW script "bluebell_616"). Its line is CW's (the user's live screenshot,
## 2026-10-30; docs/dialogue/616.md); CW gives the bud no quest, so it is all it says.
extends NpcScript


func talk() -> void:
	await say("(There's a Bluebell Bud here, but nothing happened when I touched it.)")
