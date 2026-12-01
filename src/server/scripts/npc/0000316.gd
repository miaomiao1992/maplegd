## A pile of herbs, the end of the Forest of Patience's second path (CW script "patience_herb_316"), following
## Nexon's "bush2" (OpenMG v12 Scripts/victoria1.s, translated): above level 49, with Sabitrama's anti-aging medicine
## quest (10510) started it gives the Double-Rooted Red Ginseng; once that quest is done, 2 Diamond, Black Crystal or
## Gold Ore (Nexon's 1-in-30 Red-Hearted Earrings isn't in CW, so its roll gives Gold Ore). Either way the character
## goes back to Ellinia. Lines tagged TODO_DIALOG.
extends NpcScript

const QUEST: int = 10510
const QUEST_ITEM: int = 4031026
const MIN_LEVEL: int = 50
const ELLINIA: int = 10002000
const DIAMOND_ORE: int = 4020007
const BLACK_CRYSTAL_ORE: int = 4020008
const GOLD_ORE: int = 4010006
const REWARD_COUNT: int = 2
const ETC_FULL: String = "Your Etc. inventory seems to be full. Please make room so you can take the item."


func talk() -> void:
	if get_level() < MIN_LEVEL:
		await say(
			todo(
				"Among the herb bushes you find roots with a mysterious energy, but a strange aura around "
				+ "them makes it impossible to pick them."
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
			# Nexon: 1-10 Diamond, 11-20 Black Crystal, 21-30 Gold (30 was the earrings).
			var roll: int = randi_range(1, 30)
			var reward: int = DIAMOND_ORE if roll <= 10 else (BLACK_CRYSTAL_ORE if roll <= 20 else GOLD_ORE)
			if not give_item(reward, REWARD_COUNT):
				await say(
					todo(
						"You need to make room in your Equip and Etc. inventories to keep the items you find "
						+ "in the herb bushes. Please check again after making room."
					)
				)
				return
			warp(ELLINIA)
		_:
			await say(
				todo(
					"Among the herb bushes you find roots with a mysterious energy, but since #b#p603##k "
					+ "didn't explain anything about them, there's no way to know which root to take..."
				)
			)


static func get_teleports(_from_map: int) -> Array[int]:
	return [ELLINIA]
