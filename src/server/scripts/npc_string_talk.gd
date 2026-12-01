## A stand-in for an NPC whose CW script only talks (the real lines are server-side and unknown, and no older server
## has a script that fits CW): the NPC's own String line, tagged TODO_DIALOG. That is its "d1" once
## [member done_quest] is completed (the line CW shows after its quests), else its "d0".
class_name NpcStringTalk
extends NpcScript

## The quest after which the NPC says its "d1" (0: always "d0").
var done_quest: int = 0


func talk() -> void:
	var data: NpcData = Assets.npc(npc_id)
	if data == null:
		return
	var key: String = (
		"d1"
		if (
			done_quest != 0 and data.dialog_lines.has("d1")
			and get_quest_state(done_quest) == QuestRecords.State.COMPLETED
		)
		else "d0"
	)
	var line: String = str(data.dialog_lines.get(key, ""))
	if not line.is_empty():
		await say(todo(line))
