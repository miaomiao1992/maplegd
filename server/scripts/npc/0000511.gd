## Dances with Balrog, the Warrior Instructor (Warriors' Sanctuary, Perion; CW script "warrior_511"). The lines are
## placeholders until the live dialog is transcribed.
extends FirstJobInstructor


func _init() -> void:
	job = 100
	greeting = todo("Dances with Balrog: introduces the Warrior class (Next).")
	too_low = todo("Dances with Balrog: not ready, come back at level 10.")
	offer = todo("Dances with Balrog: asks whether to become a Warrior (Yes / No).")
	advanced = PackedStringArray([
		todo("Dances with Balrog: you are now a Warrior (HP / MP raised, SP to spend)."),
		todo("Dances with Balrog: closing advice, come back at level 30."),
	])
	declined = todo("Dances with Balrog: declined, come back when decided.")
	own_class = todo("Dances with Balrog: advice to a Warrior.")
	other_class = todo("Dances with Balrog: to another class's character.")
