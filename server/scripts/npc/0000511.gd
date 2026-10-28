## Dances with Balrog, the Warrior Instructor (Warriors' Sanctuary, Perion; CW script "warrior_511"). The lines are
## v40b's (Development v40 Beta Edition, scripts/npc/1022000.js, AGPL-3.0), tagged TODO_DIALOG until the live CW dialog
## is transcribed.
extends FirstJobInstructor


func _init() -> void:
	job = 100
	# Beginner's Long Sword.
	starting_items = [1302016]
	greeting = todo("So you decided to become a #rWarrior#k?")
	too_low = todo("Train a bit more and I can show you the way of the #rWarrior#k.")
	final_choice = todo("It is an important and final choice. You will not be able to turn back.")
	offer = todo("Do you want to become a #rWarrior#k?")
	declined = todo("Make up your mind and visit me again.")
	advanced = todo("So be it! Now go, and go with pride.")
