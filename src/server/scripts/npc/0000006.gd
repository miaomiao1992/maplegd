## Peter, on Maple Island (CW script "quest_1005"). Once Todd's How-to-Hunt (1005) is completed he sends the
## character on to Snail Hunting Ground I (its spawn points, all at the map's bottom-left); before that he only
## talks about the weather. Both are CW's lines (live screenshots, 2026-11-02; docs/dialogue/6.md).
extends NpcScript

const TODDS_HOW_TO_HUNT: int = 1005
const SNAIL_HUNTING_GROUND_I: int = 40
const WEATHER: String = "Great weather today!"
const SEND_OFF: Array[String] = [
	(
		"You've come so far... Incredible! You can start traveling around right this minute! Okay, I'll take you to "
		+ "the next stop."
	),
	(
		"I must warn you, though. Once you leave this place, you'll be left outside where many monsters await, and "
		+ "you won't be able to return here. With that said... see ya!"
	),
]


func talk() -> void:
	if get_quest_state(TODDS_HOW_TO_HUNT) != QuestRecords.State.COMPLETED:
		await say(WEATHER)
		return
	if await say_pages(SEND_OFF) == NEXT:
		warp(SNAIL_HUNTING_GROUND_I)


static func get_teleports(_from_map: int) -> Array[int]:
	return [SNAIL_HUNTING_GROUND_I]
