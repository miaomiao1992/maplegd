## The 2nd-job advancement at the town instructor (quest 20x03's end script, q20x03e): with the Proof of a Hero the
## character picks a branch, confirms, and advances ([method NpcScript.change_job]); the proof is taken and the quest
## completes. The lines follow v40b's town instructors (Development v40 Beta Edition, scripts/npc/1022000.js,
## 1032001.js, 1012100.js, 1052001.js, AGPL-3.0), tagged TODO_DIALOG until CW's are transcribed.
class_name SecondJobAdvance
extends QuestScript

var class_job: int = 0


func talk() -> void:
	var path: Dictionary = SecondJob.get_class_path(class_job)
	if path.is_empty() or get_job() != class_job:
		return
	var branches: Array = path["branches"]
	var names: PackedStringArray = []
	var menu: String = todo("What do you want to become?#b")
	for index: int in branches.size():
		names.append("#r%s#k" % branches[index][1])
		menu += "\r\n#L%d#%s#l" % [index, branches[index][1]]
	if await say(
		todo("I see you have done well. I will allow you to take the next step on your long road."),
		false,
		true,
	) != NEXT:
		return
	if await say(todo("You may be ready to take the next step as %s." % " or ".join(names)), true, true) != NEXT:
		return
	var pick: int = await ask_menu(menu + "#k")
	if pick < 0 or pick >= branches.size():
		return
	var branch: Array = branches[pick]
	if await ask_yes_no(todo("Do you want to become a #r%s#k?" % branch[1])) != YES:
		await say(todo("Make up your mind and visit me again."))
		return
	if not complete_quest():
		return
	take_item(int(path["proof"]))
	change_job(int(branch[0]))
	await say(todo("So be it! Now go, and go with pride."))
