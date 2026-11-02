## Athena Pierce, the Bowman Instructor (Bowman Instructional School, Henesys; CW script "bowman_221"). Her line to a
## character of another class is CW's (the user's live screenshot, 2026-11-02; docs/dialogue/221.md); the rest are
## v40b's (Development v40 Beta Edition, scripts/npc/1012100.js, AGPL-3.0), tagged TODO_DIALOG until the live CW dialog
## is transcribed.
extends FirstJobInstructor

const NOT_BOWMAN_LINE: String = (
	"Don't you want to feel the excitement of hunting down monsters from afar? Only a Bowman can do that..."
)


func _init() -> void:
	job = 300
	# Beginner's War Bow.
	starting_items = [1452008]
	greeting = todo("So you decided to become a #rBowman#k?")
	too_low = todo("Train a bit more and I can show you the way of the #rBowman#k.")
	final_choice = todo("It is an important and final choice. You will not be able to turn back.")
	offer = todo("Do you want to become a #rBowman#k?")
	declined = todo("Make up your mind and visit me again.")
	advanced = todo("So be it! Now go, and go with pride.")


func talk() -> void:
	# A Warrior, Magician or Thief (any job outside the Bowman line) gets one line with OK.
	if get_job() != 0 and floori(get_job() / 100.0) != floori(job / 100.0):
		await say(NOT_BOWMAN_LINE)
		return
	await super()
