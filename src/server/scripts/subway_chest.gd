## A treasure chest at the end of a Line 3 Construction Site jump quest (CW scripts "treasure_chest_420" – "422"),
## following Nexon's "subway_get1" – "subway_get3" (OpenMG v12 Scripts/victoria3.s, translated): with Shumi's quest
## for that floor started it gives the quest item once; otherwise a random ore from its list, 2 once the quest is
## done and 1 before; then back to the ticketing booth. Each chest extends this with its quest, item, ores and
## lines. CW's server scripts aren't public, so the lines are tagged TODO_DIALOG.
class_name SubwayChest
extends NpcScript

const TICKETING_BOOTH: int = 10003060
const ETC_FULL: String = (
	"You can't keep the item you found because your Etc. inventory is full. Make room for "
	+ "the item and then come back."
)

## Shumi's quest for this floor and the item it wants.
var quest_id: int = 0
var quest_item: int = 0
## The ores given without the quest item.
var ores: Array[int] = []
## What the character finds (the quest item's line), and the "already have it" line.
var found_line: String = ""
var already_line: String = ""
var full_line: String = ""


func talk() -> void:
	if count_item(quest_item) >= 1:
		await say(todo(already_line))
		warp(TICKETING_BOOTH)
		return
	var state: QuestRecords.State = get_quest_state(quest_id)
	if state == QuestRecords.State.STARTED:
		if not give_item(quest_item):
			await say(todo(full_line))
			return
		await say(todo(found_line))
		warp(TICKETING_BOOTH)
		return
	var count: int = 2 if state == QuestRecords.State.COMPLETED else 1
	if not give_item(ores.pick_random(), count):
		await say(todo(ETC_FULL))
		return
	warp(TICKETING_BOOTH)


static func get_teleports(_from_map: int) -> Array[int]:
	return [TICKETING_BOOTH]
