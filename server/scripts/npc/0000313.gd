## Grendel the Really Old, the Magician Instructor (Magic Library, Ellinia; CW script "magician_313"). A new
## Magician gets a Beginner's Wooden Wand (docs/roadmap/cw-systems.md §4). The lines are v83's from Cosmic
## (scripts/npc/1032001.js, AGPL-3.0), tagged TODO_DIALOG until the live CW dialog is transcribed.
extends FirstJobInstructor


func _init() -> void:
	job = 200
	starting_item = 1372008
	confirm_with_yes_no = true
	greeting = todo("Want to be a #rmagician#k? There are some standards to meet. because we can't just accept " \
			+ "EVERYONE in... #bYour level should be at least 8#k. Let's see.")
	too_low = todo("Train a bit more until you reach the base requirements and I can show you the way of the " \
			+ "#rMagician#k.")
	confirm = todo("Oh...! You look like someone that can definitely be a part of us... all you need is a little " \
			+ "sinister mind, and... yeah... so, what do you think? Wanna be the Magician?")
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
		todo("But remember, skills aren't everything. Your stats should support your skills as a Magician, also. " \
				+ "Magicians use INT as their main stat, and LUK as their secondary stat. If raising stats is " \
				+ "difficult, just use #bAuto-Assign#k"),
		todo("Now, one more word of warning to you. If you fail in battle from this point on, you will lose a " \
				+ "portion of your total EXP. Be extra mindful of this, since you have less HP than most."),
		todo("This is all I can teach you. Good luck on your journey, young Magician."),
	])
	has_job = todo("You have chosen wisely.")
