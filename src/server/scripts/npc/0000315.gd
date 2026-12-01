## A pile of flowers, the end of the Forest of Patience's first path (CW script "patience_flower_315"), following
## Nexon's "bush1" (OpenMG v12 Scripts/victoria1.s, translated): above level 24, with Sabitrama's diet medicine
## quest (10509) started it gives the Pink Anthurium; once that quest is done, 2 of a random ore. Either way the
## character goes back to Ellinia. Lines tagged TODO_DIALOG.
extends NpcScript

const QUEST: int = 10509
const QUEST_ITEM: int = 4031025
const MIN_LEVEL: int = 25
const ELLINIA: int = 10002000
## Bronze to Orihalcon, then Garnet to Topaz ore.
const REWARDS: Array[int] = [
	4010000,
	4010001,
	4010002,
	4010003,
	4010004,
	4010005,
	4020000,
	4020001,
	4020002,
	4020003,
	4020004,
	4020005,
	4020006,
]
const REWARD_COUNT: int = 2
const ETC_FULL: String = "Your Etc. inventory seems to be full. Please make room so you can take the item."


func talk() -> void:
	if get_level() < MIN_LEVEL:
		await say(
			todo(
				"Among these flowers you find some with a mysterious aura around them. You can't pick them "
				+ "because of the aura around them."
			)
		)
		return
	match get_quest_state(QUEST):
		QuestRecords.State.STARTED:
			if await ask_yes_no(todo("Are you sure you want to take the #b#t%d##k with you?" % QUEST_ITEM)) != YES:
				return
			if not give_item(QUEST_ITEM):
				await say(todo(ETC_FULL))
				return
			warp(ELLINIA)
		QuestRecords.State.COMPLETED:
			if not give_item(REWARDS.pick_random(), REWARD_COUNT):
				await say(
					todo(
						"You need at least one free slot in your Etc. inventory to keep what you found among "
						+ "the flowers. Make some room and try again."
					)
				)
				return
			warp(ELLINIA)
		_:
			await say(
				todo(
					"Among all these flowers you find some with a mysterious aura around them, but you can't "
					+ "pick them since you haven't heard any explanation from #b#p603##k about which ones to take..."
				)
			)


static func get_teleports(_from_map: int) -> Array[int]:
	return [ELLINIA]
