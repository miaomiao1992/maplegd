## Dark Lord, the Thief Instructor (Thieves' Hideout, Kerning City; CW script "thief_411").
extends FirstJobInstructor


func _init() -> void:
	job = 400
	greeting = "You want to become a #bThief#k? Thieves are quick and quiet. They use daggers or throwing stars, " \
			+ "and they rely on luck and speed more than strength."
	too_low = "You're not ready to join us. Come back when you've reached #blevel 10#k."
	offer = "Once you're one of us, there's no going back. Do you want to become a #bThief#k?"
	advanced = PackedStringArray([
		"Welcome to the crew. You're a #bThief#k now. Your Max HP and MP have gone up, and you have #bSP#k to " \
				+ "spend in your #bSkill#k window.",
		"Keep your blade sharp and your steps quiet. Come back when you've reached #blevel 30#k.",
	])
	declined = "Suit yourself. Come back if you change your mind."
	own_class = "Stay out of sight and keep training, #h0#."
	other_class = "You've already chosen a different path. We have nothing to discuss."
