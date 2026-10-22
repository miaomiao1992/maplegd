## A 1st-job instructor's conversation (docs/roadmap/cw-systems.md §4): a Beginner of level 10 or more is offered the
## class; on yes the character advances ([method NpcScript.change_job]) and gets the class's starting item, if any
## (refused, with nothing changed, when the Equip tab is full). Characters already of the class get advice, others a
## short refusal. Each instructor's script extends this with its own lines. CW's server scripts aren't public, so
## every line is a [method NpcScript.todo] placeholder until the live dialog is transcribed.
class_name FirstJobInstructor
extends NpcScript

## The job the instructor teaches (100 Warrior, 200 Magician, 300 Bowman, 400 Thief).
var job: int = 0
## An item given on advancing (0 for none).
var starting_item: int = 0
## [Say text] lines: the greeting, too low a level, the offer (yes / no), after advancing, declined, the class's
## own characters, other classes.
var greeting: String = ""
var too_low: String = ""
var offer: String = ""
var advanced: PackedStringArray = []
var declined: String = ""
var own_class: String = ""
var other_class: String = ""


func talk() -> void:
	var current: int = get_job()
	if current != 0:
		@warning_ignore("integer_division")
		await say(own_class if current / 100 == job / 100 else other_class)
		return
	if get_level() < CharacterGrowth.FIRST_JOB_LEVEL:
		await say(too_low)
		return
	if await say(greeting, false, true) != NEXT:
		return
	var answer: int = await ask_yes_no(offer)
	if answer == CLOSED:
		return
	if answer == NO:
		await say(declined)
		return
	if starting_item != 0 and get_character().inventory.get_free_slot(ItemData.Tab.EQUIP) == 0:
		await say(todo("Equip tab full: make room and talk again."))
		return
	change_job(job)
	if starting_item != 0:
		give_item(starting_item)
	# The closing lines page back and forth with Prev / Next.
	var index: int = 0
	while index < advanced.size():
		var answer_line: int = await say(advanced[index], index > 0, index < advanced.size() - 1)
		if answer_line == CLOSED:
			return
		index = index - 1 if answer_line == PREV else index + 1
