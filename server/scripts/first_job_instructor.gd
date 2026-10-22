## A 1st-job instructor's conversation, following the v83 instructors' flow (Cosmic's scripts): the greeting (Next),
## then for a Beginner below level 10 a refusal (OK), else the confirmation: a Yes / No question, or a "final choice"
## line where Next accepts and Prev goes back to the greeting. Accepting advances the character
## ([method NpcScript.change_job]) and gives the class's starting item, if any (refused, with nothing changed, when
## the Equip tab is full); the closing lines follow. Characters who already have a job get one line. Each instructor's
## script extends this with its own lines. CW's server scripts aren't public, so every line is a v83 line from Cosmic
## wrapped in [method NpcScript.todo] until the live dialog is transcribed.
class_name FirstJobInstructor
extends NpcScript

## The job the instructor teaches (100 Warrior, 200 Magician, 300 Bowman, 400 Thief).
var job: int = 0
## An item given on advancing (0 for none; CW gives only the Magician's wand).
var starting_item: int = 0
## Whether the confirmation is a Yes / No question (else a Next / Prev line).
var confirm_with_yes_no: bool = false
## The lines: the greeting, too low a level, the confirmation, the Equip tab full, after advancing (paged with Prev /
## Next), and to characters who already have a job.
var greeting: String = ""
var too_low: String = ""
var confirm: String = ""
var inventory_full: String = ""
var advanced: PackedStringArray = []
var has_job: String = ""


func talk() -> void:
	if get_job() != 0:
		await say(has_job)
		return
	while true:
		if await say(greeting, false, true) != NEXT:
			return
		if get_level() < CharacterGrowth.FIRST_JOB_LEVEL:
			await say(too_low)
			return
		if confirm_with_yes_no:
			if await ask_yes_no(confirm) != YES:
				return
			break
		var choice: int = await say(confirm, true, true)
		if choice == NEXT:
			break
		if choice != PREV:
			return
	if starting_item != 0 and get_character().inventory.get_free_slot(ItemData.Tab.EQUIP) == 0:
		await say(inventory_full, false, true)
		return
	change_job(job)
	if starting_item != 0:
		give_item(starting_item)
	var index: int = 0
	while index < advanced.size():
		var answer_line: int = await say(advanced[index], index > 0, true)
		if answer_line == CLOSED:
			return
		index = maxi(index - 1, 0) if answer_line == PREV else index + 1
