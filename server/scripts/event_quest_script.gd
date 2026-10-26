## A permanent event quest's script (docs/roadmap/features.md §18): CW's are server-side, so the stand-ins follow each
## quest's own text, and give its reward summary's items on completion (its Act/1 is empty) (M).
class_name EventQuestScript
extends QuestScript


## Completes the quest and gives [param rewards] ([item id, count] each); false (nothing given) when it didn't.
func complete_with(rewards: Array) -> bool:
	if not complete_quest():
		return false
	for reward: Array in rewards:
		give_quest_item(int(reward[0]), int(reward[1]))
	return true


## The quest's line [param key] ("0" before, "1" in progress, "2" done) with its escaped breaks made real.
static func get_info_line(quest_data: QuestData, key: String) -> String:
	return str(quest_data.info.get(key, "")) \
			.replace("\\r\\n", "\r\n") \
			.replace("\\n", "\r\n") \
			.replace("\\r", "\r") \
			.replace("\\\"", "\"")
