## Athena Pierce, the Bowman Instructor (Bowman Instructional School, Henesys; CW script "bowman_221"). The lines
## are placeholders until the live dialog is transcribed.
extends FirstJobInstructor


func _init() -> void:
	job = 300
	greeting = todo("Athena Pierce: introduces the Bowman class (Next).")
	too_low = todo("Athena Pierce: not ready, come back at level 10.")
	offer = todo("Athena Pierce: asks whether to become a Bowman (Yes / No).")
	advanced = PackedStringArray([
		todo("Athena Pierce: you are now a Bowman (HP / MP raised, SP to spend)."),
		todo("Athena Pierce: closing advice, come back at level 30."),
	])
	declined = todo("Athena Pierce: declined, come back when decided.")
	own_class = todo("Athena Pierce: advice to a Bowman.")
	other_class = todo("Athena Pierce: to another class's character.")
