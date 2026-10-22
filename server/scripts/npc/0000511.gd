## Dances with Balrog, the Warrior Instructor (Warriors' Sanctuary, Perion; CW script "warrior_511").
extends FirstJobInstructor


func _init() -> void:
	job = 100
	greeting = "You want to become a #bWarrior#k? Warriors fight up close with swords, axes, maces and spears. " \
			+ "They have the most strength and HP of any class."
	too_low = "You don't look strong enough yet. Train until you reach #blevel 10#k, then come see me."
	offer = "Once you choose this path, you can't turn back. Do you want to become a #bWarrior#k?"
	advanced = PackedStringArray([
		"From this moment on, you are a #bWarrior#k! Your Max HP and MP have increased, and you have #bSP#k to " \
				+ "spend in your #bSkill#k window.",
		"Get stronger, and come back to me when you reach #blevel 30#k.",
	])
	declined = "Come back when you're ready to fight."
	own_class = "Keep training, #h0#. A Warrior's strength comes from battle."
	other_class = "You've already chosen your own path. I can't help you."
