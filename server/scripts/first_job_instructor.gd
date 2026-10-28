## A 1st-job instructor's conversation, following the v40b instructors' flow (its OdinMS scripts): below level 10 a
## refusal (OK); otherwise the greeting (Next), the "final choice" line (Next goes on, Prev back to the greeting) and
## the Yes / No question. Yes advances the character ([method NpcScript.change_job]) and gives the class's beginner
## weapons (refused, with nothing changed, without room for them in the Equip tab), then the closing line; No ends with its
## own line. Characters who already have a job get one line. Each instructor's script extends this with its own
## lines. CW's server scripts aren't public, so every line is a v40b line wrapped in [method NpcScript.todo] until the
## live dialog is transcribed.
class_name FirstJobInstructor
extends NpcScript

## The job the instructor teaches (100 Warrior, 200 Magician, 300 Bowman, 400 Thief).
var job: int = 0
## The weapons given on advancing: the class's "Beginner's" weapon (the user, 2026-10-28: live gives one; the
## Thief gets both the dagger and the claw, and which ones each class gets is assumed from the item names).
var starting_items: Array[int] = []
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
	if _get_free_equip_slots() < starting_items.size():
		await say(inventory_full)
		return
	change_job(job)
	for item_id: int in starting_items:
		give_item(item_id)
	await say(advanced)


## How many Equip-tab slots are free.
func _get_free_equip_slots() -> int:
	var inventory: Inventory = get_character().inventory
	var slots: Dictionary = inventory.tabs[ItemData.Tab.EQUIP]
	var free: int = 0
	for slot: int in range(1, inventory.get_slot_count(ItemData.Tab.EQUIP) + 1):
		if not slots.has(slot):
			free += 1
	return free
