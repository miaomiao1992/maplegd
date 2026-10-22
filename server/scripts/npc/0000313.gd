## Grendel the Really Old, the Magician Instructor (Magic Library, Ellinia; CW script "magician_313"). A new
## Magician gets a Beginner's Wooden Wand (docs/roadmap/cw-systems.md §4). The lines are placeholders until the live
## dialog is transcribed.
extends FirstJobInstructor


func _init() -> void:
	job = 200
	starting_item = 1372008
	greeting = todo("Grendel: introduces the Magician class (Next).")
	too_low = todo("Grendel: not ready, come back at level 10.")
	offer = todo("Grendel: asks whether to become a Magician (Yes / No).")
	advanced = PackedStringArray([
		todo("Grendel: you are now a Magician (HP / MP raised, SP to spend)."),
		todo("Grendel: gives the #t1372008#, come back at level 30."),
	])
	declined = todo("Grendel: declined, come back when decided.")
	own_class = todo("Grendel: advice to a Magician.")
	other_class = todo("Grendel: to another class's character.")
