## The Marks We Leave Behind, the start (CW script "q600004s"): Jay hands over the Adventurer's Journal, which starts
## and finishes the quest as its "OBTAINED!" page shows. A permanent event quest (docs/roadmap/features.md §18); the
## lines are the user's live recordings (2026-10-29, [AdventurerJournal]) but the No answer's (TODO_DIALOG).
extends EventQuestScript

const JOURNAL: int = AdventurerJournal.JOURNAL


func talk() -> void:
	# Jay speaks on the right (live).
	param = NpcDialogs.PARAM_NPC_RIGHT
	if await say_pages(AdventurerJournal.JAY_BEFORE) != NEXT:
		return
	var answer: int = await ask_yes_no(AdventurerJournal.JAY_QUESTION)
	if answer == NO:
		await say(todo("Come back if you change your mind. The journal isn't going anywhere."))
	if answer != YES:
		return
	var pages: Array = AdventurerJournal.JAY_AFTER + [AdventurerJournal.obtained(AdventurerJournal.JAY_GIVE, JOURNAL)]
	var given: bool = false
	var index: int = 0
	while index < pages.size():
		var last: bool = index == pages.size() - 1
		# The journal comes as its page shows (live).
		if last and not given:
			if not (start_quest() and complete_with([[JOURNAL, 1]])):
				await say(todo("Please make room in your Use inventory first."))
				return
			given = true
		var reply: int = await say(str(pages[index]), index > 0, not last)
		if reply == CLOSED or (last and reply != PREV):
			return
		index += -1 if reply == PREV else 1
