## A 1st-job instructor's conversation, following the v40b instructors' flow (its OdinMS scripts): below level 10 a
## refusal (OK); otherwise the greeting (Next), the "final choice" line (Next goes on, Prev back to the greeting) and
## the Yes / No question. Yes advances the character ([method NpcScript.change_job]) and gives the class's starting
## item, if any (refused, with nothing changed, when the Equip tab is full), then the closing line; No ends with its
## own line. Characters who already have a job get one line. Each instructor's script extends this with its own
## lines. CW's server scripts aren't public, so every line is a v40b line wrapped in [method NpcScript.todo] until the
## live dialog is transcribed.
class_name FirstJobInstructor
extends NpcScript

## The job the instructor teaches (100 Warrior, 200 Magician, 300 Bowman, 400 Thief).
var job: int = 0
## An item given on advancing (0 for none; CW gives only the Magician's wand).
var starting_item: int = 0
## The lines: the greeting, too low a level, the final-choice line, the Yes / No question, after No, the Equip tab
## full, after advancing, and to characters who already have a job.
var greeting: String = ""
var too_low: String = ""
var final_choice: String = ""
var offer: String = ""
var declined: String = ""
var inventory_full: String = todo("Equip tab full: make room and talk again.")
var advanced: String = ""
var has_job: String = todo("You have chosen wisely.")


func talk() -> void:
	if get_job() != 0:
		await say(has_job)
		return
	if get_level() < CharacterGrowth.FIRST_JOB_LEVEL:
		await say(too_low)
		return
	while true:
		if await say(greeting, false, true) != NEXT:
			return
		var choice: int = await say(final_choice, true, true)
		if choice == NEXT:
			break
		if choice != PREV:
			return
	var answer: int = await ask_yes_no(offer)
	if answer == NO:
		await say(declined)
		return
	if answer != YES:
		return
	if starting_item != 0 and get_character().inventory.get_free_slot(ItemData.Tab.EQUIP) == 0:
		await say(inventory_full)
		return
	change_job(job)
	if starting_item != 0:
		give_item(starting_item)
	await say(advanced)
