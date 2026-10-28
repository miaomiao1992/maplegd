## Athena Pierce, the Bowman Instructor (Bowman Instructional School, Henesys; CW script "bowman_221"). The lines are
## v40b's (Development v40 Beta Edition, scripts/npc/1012100.js, AGPL-3.0), tagged TODO_DIALOG until the live CW dialog
## is transcribed.
extends FirstJobInstructor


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
