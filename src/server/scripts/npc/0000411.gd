## Dark Lord, the Thief Instructor (Thieves' Hideout, Kerning City; CW script "thief_411"). The lines are v40b's
## (Development v40 Beta Edition, scripts/npc/1052001.js, AGPL-3.0), tagged TODO_DIALOG until the live CW dialog is
## transcribed.
extends FirstJobInstructor


func _init() -> void:
	job = 400
	# Beginner's Triangular Zamadar (dagger) and Beginner's Garnier (claw).
	starting_items = [1332017, 1472022]
	greeting = todo("So you decided to become a #rThief#k?")
	too_low = todo("Train a bit more and I can show you the way of the #rThief#k.")
	final_choice = todo("It is an important and final choice. You will not be able to turn back.")
	offer = todo("Do you want to become a #rThief#k?")
	declined = todo("You know there is no other choice...")
	advanced = todo("So be it! Now go, and go with pride.")
