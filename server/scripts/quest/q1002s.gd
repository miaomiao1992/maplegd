## Roger's Apple, the start (CW script "q1002s"): two pages, then Accept / Decline; on Accept the quest starts, Roger
## halves the character's HP and gives a Roger's Apple to eat. The pages, the question, the Decline line and the two
## pages after Accept are CW's (the user's live screenshots, 2026-11-02; docs/dialogue/q1002.md). The female
## opening is still Nexon's "begin2" (OpenMG v12 Scripts/mapleIsland.s, translated; tagged TODO_DIALOG): the
## recording's character's gender wasn't noted, and its opening matches Nexon's male one.
extends QuestScript

const ROGERS_APPLE: int = 2010000
const MALE: int = 0
const OPENING: Array[String] = [
	"Hey you, can I see you for a second? Hahah! I'm #b#p3##k, an instructor that helps out new travelers like you.",
	(
		"Who told me to do THIS? HAHAHAH! YOU are one very curious traveler! Good, good, good... I'm doing this "
		+ "because I want to, that's all."
	),
]
const QUESTION: String = "All right, let's have some fun. Yahh!"
const DECLINED: String = "I can't believe I just got turned down!"
const AFTER_ACCEPT: Array[String] = [
	(
		"Surprised? Can't have your HP down to 0. Alright, I'll give you a #r#t2010000##k so eat it. You'll regain "
		+ "health by doing that. Open your item inventory and double-click on it."
	),
	(
		"You have to eat all the #t2010000#s that I gave you, but you can actually recover HP just by standing "
		+ "still, so talk to me when you have fully recovered your HP."
	),
]


func talk() -> void:
	var opening: Array[String] = OPENING
	if get_character().stats.gender != MALE:
		opening = [
			todo(
				"Hey! You there! Are you free? Hehe... I'm #p3#, the instructor, and I love chatting with "
				+ "nice girls like you and, of course, helping out during the game."
			),
			todo(
				"Hey! Give me a minute of your time. I'll give you lots of valuable information. Anything "
				+ "for a cutie like you. Hahaha!!!"
			),
		]
	if await say_pages(opening) != NEXT:
		return
	var answer: int = await ask_accept(QUESTION)
	if answer == NO:
		await say(DECLINED, false, true)
		return
	# The HP drop and the apple only once the start went through.
	if answer != YES or not start_quest():
		return
	@warning_ignore("integer_division")
	change_hp(-get_hp() / 2)
	if not give_quest_item(ROGERS_APPLE):
		await say(todo("Didn't you eat a little too much?"))
		return
	await say_pages(AFTER_ACCEPT, false, false)
