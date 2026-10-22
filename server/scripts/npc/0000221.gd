## Athena Pierce, the Bowman Instructor (Bowman Instructional School, Henesys; CW script "bowman_221").
extends FirstJobInstructor


func _init() -> void:
	job = 300
	greeting = "So you want to become a #bBowman#k? Bowmen strike from afar with bows and crossbows, picking off " \
			+ "monsters before they ever get close. It takes a sharp eye and steady hands."
	too_low = "You wish to become a Bowman? You aren't ready yet. Train until you reach #blevel 10#k, then come " \
			+ "back to me."
	offer = "Once you choose this path, there is no turning back. Do you want to become a #bBowman#k?"
	advanced = PackedStringArray([
		"From now on, you are a #bBowman#k. I've raised your Max HP and MP, and you have #bSP#k to spend in " \
				+ "your #bSkill#k window.",
		"Keep training, and keep your arrows close. When you reach #blevel 30#k, come and see me again.",
	])
	declined = "Take your time. Come back whenever you've made up your mind."
	own_class = "Keep honing your aim, #h0#. A true Bowman never wastes an arrow."
	other_class = "You have already chosen your own path. There is nothing more I can teach you."
