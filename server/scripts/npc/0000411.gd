## Dark Lord, the Thief Instructor (Thieves' Hideout, Kerning City; CW script "thief_411"). The lines are
## placeholders until the live dialog is transcribed.
extends FirstJobInstructor


func _init() -> void:
	job = 400
	greeting = todo("Dark Lord: introduces the Thief class (Next).")
	too_low = todo("Dark Lord: not ready, come back at level 10.")
	offer = todo("Dark Lord: asks whether to become a Thief (Yes / No).")
	advanced = PackedStringArray([
		todo("Dark Lord: you are now a Thief (HP / MP raised, SP to spend)."),
		todo("Dark Lord: closing advice, come back at level 30."),
	])
	declined = todo("Dark Lord: declined, come back when decided.")
	own_class = todo("Dark Lord: advice to a Thief.")
	other_class = todo("Dark Lord: to another class's character.")
