## Athena Pierce, the Bowman Instructor (Bowman Instructional School, Henesys; CW script "bowman_221"). The lines are
## v83's from Cosmic (scripts/npc/1012100.js, AGPL-3.0), tagged TODO_DIALOG until the live CW dialog is transcribed.
extends FirstJobInstructor


func _init() -> void:
	job = 300
	greeting = todo("So you decided to become a #rbowman#k? There are some standards to meet, y'know... #bYour " \
			+ "level should be at least 10#k. Let's see.")
	too_low = todo("Train a bit more until you reach the base requirements and I can show you the way of the " \
			+ "#rBowman#k.")
	confirm = todo("It is an important and final choice. You will not be able to turn back.")
	inventory_full = todo("Make some room in your inventory and talk back to me.")
	advanced = PackedStringArray([
		todo("Alright, from here out, you are a part of us! You'll be living the life of a wanderer at ..., but " \
				+ "just be patient as soon, you'll be living the high life. Alright, it ain't much, but I'll give " \
				+ "you some of my abilities... HAAAHHH!!!"),
		todo("You've gotten much stronger now. Plus every single one of your inventories have added slots. A " \
				+ "whole row, to be exact. Go see for it yourself. I just gave you a little bit of #bSP#k. When you " \
				+ "open up the #bSkill#k menu on the lower left corner of the screen, there are skills you can learn " \
				+ "by using SP's. One warning, though: You can't raise it all together all at once. There are also " \
				+ "skills you can acquire only after having learned a couple of skills first."),
		todo("Now a reminder. Once you have chosen, you cannot change up your mind and try to pick another path. " \
				+ "Go now, and live as a proud Bowman."),
	])
	has_job = todo("You have chosen wisely.")
