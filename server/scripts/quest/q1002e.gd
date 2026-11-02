## Roger's Apple, the end (CW script "q1002e"): with no apple left (the complete check) and full HP, three pages,
## the last listing the rewards, and Next on it completes the quest for 3 Apples and 2 EXP (CW's Act/1 is empty, so
## the script gives them, as the page shows). Below full HP Roger asks whether the apple was eaten. Every line and
## the rewards are CW's (the user's live screenshots, 2026-11-02; docs/dialogue/q1002.md).
extends QuestScript

const REWARD_EXP: int = 2
const APPLE: int = 2010001
const APPLES: int = 3
const NOT_RECOVERED: String = (
	"You haven't regained full strength. Did you really eat the #t2010000# that I gave you? Are you sure?"
)
const PAGES: Array[String] = [
	(
		"What do you do if you want to use the item? It's easy! You can even designate it as a #bHotKey#k at the "
		+ "bottom right corner of the screen. Didn't know that did you? Hahaha!"
	),
	(
		"All right! You've learned plenty, so here's a little present for you. You should thank me for teaching you "
		+ "an important skill. Use it when necessary."
	),
	(
		"This is all I can teach you. Sad to say, but I must bid you farewell. Anyway, take good care of yourself. So "
		+ "long...\r\n\r\n#fUI/QuestIcon.img/4/0#\r\n#v2010001:# 3 #t2010001:#\r\n#fUI/QuestIcon.img/8/0# 2 exp"
	),
]


func talk() -> void:
	if get_hp() < get_max_hp():
		await say(NOT_RECOVERED, false, true)
		return
	# The rewards only once the completion went through.
	if await say_pages(PAGES) != NEXT or not complete_quest():
		return
	gain_exp(REWARD_EXP)
	give_quest_item(APPLE, APPLES)
