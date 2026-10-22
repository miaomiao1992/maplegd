## Dances with Balrog, the Warrior Instructor (Warriors' Sanctuary, Perion; CW script "warrior_511"). The lines are
## v83's from Cosmic (scripts/npc/1022000.js, AGPL-3.0), tagged TODO_DIALOG until the live CW dialog is transcribed.
extends FirstJobInstructor


func _init() -> void:
	job = 100
	greeting = todo("Do you want to become a #rwarrior#k? You need to meet some criteria in order to do so.#b You " \
			+ "should be at least in level 10#k. Let's see...")
	too_low = todo("Train a bit more until you reach the base requirements and I can show you the way of the " \
			+ "#rWarrior#k.")
	confirm = todo("It is an important and final choice. You will not be able to turn back.")
	inventory_full = todo("Make some room in your inventory and talk back to me.")
	advanced = PackedStringArray([
		todo("From here on out, you are going to the Warrior path. This is not an easy job, but if you have " \
				+ "discipline and confidence in your own body and skills, you will overcome any difficulties in " \
				+ "your path. Go, young Warrior!"),
		todo("You've gotten much stronger now. Plus every single one of your inventories have added slots. A " \
				+ "whole row, to be exact. Go see for it yourself. I just gave you a little bit of #bSP#k. When you " \
				+ "open up the #bSkill#k menu on the lower left corner of the screen, there are skills you can learn " \
				+ "by using SP's. One warning, though: You can't raise it all together all at once. There are also " \
				+ "skills you can acquire only after having learned a couple of skills first."),
		todo("Now a reminder. Once you have chosen, you cannot change up your mind and try to pick another path. " \
				+ "Go now, and live as a proud Warrior."),
	])
	has_job = todo("You have chosen wisely.")
