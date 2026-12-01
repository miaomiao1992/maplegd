## Grendel the Really Old, the Magician Instructor (Magic Library, Ellinia; CW script "magician_313"). A new Magician
## gets a Beginner's Wooden Wand (docs/roadmap/cw-systems.md §4). The lines are v40b's (Development v40 Beta Edition,
## scripts/npc/1032001.js, AGPL-3.0), tagged TODO_DIALOG until the live CW dialog is transcribed.
extends FirstJobInstructor


func _init() -> void:
	job = 200
	# Beginner's Wooden Wand.
	starting_items = [1372008]
	greeting = todo("So you decided to become a #rMagician#k?")
	too_low = todo("Train a bit more and I can show you the way of the #rMagician#k.")
	final_choice = todo("It is an important and final choice. You will not be able to turn back.")
	offer = todo("Do you want to become a #rMagician#k?")
	declined = todo("Make up your mind and visit me again.")
	advanced = todo("So be it! Now go, and go with pride.")
