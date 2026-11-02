## Pio, in Amherst (CW script "npc_18"): before his Collecting Recycled Goods (quest 1012) is completed, two pages
## about Amherst and Southperry and Sid's hammer, CW's lines (the user's live screenshots, 2026-11-02;
## docs/dialogue/18.md); after it, his String "d1" ([NpcStringTalk], tagged TODO_DIALOG: not recorded yet).
extends NpcStringTalk

const PAGES: Array[String] = [
	(
		"Here in Amherst, there are weapon stores and grocery stores, and at Southperry, a harbor that has a humongous "
		+ "ship called the Victoria. That's where you can also find an armor store."
	),
	(
		"A few days ago I borrowed a hammer from Sid from the weapon store, and the hammer broke instead. What should "
		+ "I do??"
	),
]


func _init() -> void:
	done_quest = 1012


func talk() -> void:
	if get_quest_state(done_quest) == QuestRecords.State.COMPLETED:
		await super.talk()
		return
	await say_pages(PAGES, false, false)
