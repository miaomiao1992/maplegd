## A pile of flowers at the end of a Deep Forest of Patience path, following Nexon's "viola_pink" / "viola_blue" /
## "viola_white" (OpenMG v12 Scripts/victoria2.s, translated; CW's quests are John's 10006-10008): with the path's
## quest started and none of its flowers held, it gives [member flower_count] of them; once the quest is done, 2 of a
## random [member rewards] ore. Either way the character goes back to Sleepywood. Lines tagged TODO_DIALOG.
class_name DeepForestFlower
extends NpcScript

const SLEEPYWOOD: int = 10005000
const REWARD_COUNT: int = 2
## John, who asks for the flowers (Lith Harbor).
const JOHN: int = 100
const LITH_HARBOR: int = 10000000

var quest: int = 0
var flower: int = 0
var flower_count: int = 0
var rewards: Array[int] = []


func talk() -> void:
	match get_quest_state(quest):
		QuestRecords.State.NOT_STARTED:
			await say(todo("Lots of flowers are blooming here, except for the #b#t%d##k." % flower))
		QuestRecords.State.COMPLETED:
			if not give_item(rewards.pick_random(), REWARD_COUNT):
				await say(
					todo(
						"Your Etc. inventory is full, so you can't receive any more items there. Please leave "
						+ "at least one slot free."
					)
				)
				return
			warp(SLEEPYWOOD)
		_:
			if count_item(flower) > 0:
				await say(
					todo(
						"Lots of #b#t%d##k are blooming, but you already have some, so you can't take them " % flower
						+ "for now. You need to bring the flowers to #p%d# of #m%d#." % [JOHN, LITH_HARBOR]
					)
				)
				return
			if not give_item(flower, flower_count):
				await say(
					todo(
						"Sorry, but your Etc. inventory is full, so you can't keep the flowers. Leave at least "
						+ "one slot free for the flowers."
					)
				)
				return
			warp(SLEEPYWOOD)


static func get_teleports(_from_map: int) -> Array[int]:
	return [SLEEPYWOOD]
