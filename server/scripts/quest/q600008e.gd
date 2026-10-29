## The Fourth Mark, the end (CW script "q600008e"): Mong from Kong sells the fifth page for 10 mesos, taking the
## fourth. A permanent event quest (docs/roadmap/features.md §18); the lines are the user's live recordings
## (2026-10-29, [AdventurerJournal]) but the too-few-mesos and full-inventory ones (TODO_DIALOG).
extends EventQuestScript

const PRICE: int = 10
const PAGE: int = 2430051
const OLD_PAGE: int = 2430050


func talk() -> void:
	# Mong speaks on the right (live).
	param = NpcDialogs.PARAM_NPC_RIGHT
	if await say(AdventurerJournal.MONG_PITCH, false, true) != NEXT:
		return
	var answer: int = await ask_yes_no(AdventurerJournal.MONG_PRICE)
	if answer == NO:
		await say(AdventurerJournal.MONG_NO)
	if answer != YES:
		return
	var pages: Array = [AdventurerJournal.MONG_YES, AdventurerJournal.obtained(AdventurerJournal.MONG_GIVE, PAGE)]
	var paid: bool = false
	var index: int = 0
	while index < pages.size():
		var last: bool = index == pages.size() - 1
		# The page comes as its "OBTAINED!" page shows (live).
		if last and not paid:
			if not gain_mesos(-PRICE):
				await say(todo("No mesos, no page."))
				return
			if not complete_with([[PAGE, 1]]):
				gain_mesos(PRICE)
				await say(todo("Make some room in your Use inventory first."))
				return
			take_item(OLD_PAGE)
			paid = true
		var reply: int = await say(str(pages[index]), index > 0, not last)
		if reply == CLOSED or (last and reply != PREV):
			return
		index += -1 if reply == PREV else 1
