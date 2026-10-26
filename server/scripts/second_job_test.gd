## The 2nd-job test's quest scripts at the Job Instructor (quest 20x02; decomp/spec/field.md "Ships and instanced
## maps" 2), one class each ([member class_job]); [member part] picks the script:
## - "start" (q20x02s): the offer, then the quest starts and the character goes into a free copy of the test map;
## - "fail" (q20x02f, fewer than 30 Dark Marbles): the reminder, then back into the test;
## - "end" (q20x02e, 30 Dark Marbles): the quest completes and the marbles are taken (x03 then gives the Proof of a
##   Hero through its own Act/0).
## The lines follow v40b's Job Instructors (Development v40 Beta Edition, scripts/npc/1072000-1072007.js, AGPL-3.0),
## tagged TODO_DIALOG until CW's are transcribed.
class_name SecondJobTest
extends QuestScript

var class_job: int = 0
var part: String = ""


func talk() -> void:
	var path: Dictionary = SecondJob.get_class_path(class_job)
	if path.is_empty():
		return
	var collect: String = todo(
		"You will have to collect me #b%d #t%d##k. Good luck." % [SecondJob.MARBLES, int(path["marble"])]
	)
	match part:
		"start":
			if await say(todo("So you want to prove your skills? Very well..."), false, true) != NEXT:
				return
			if await ask_accept(todo("I will give you a chance if you're ready.")) != YES:
				return
			if not start_quest():
				return
			await say(collect)
			_enter_test(int(path["test_map"]))
		"fail":
			await say(collect)
			_enter_test(int(path["test_map"]))
		"end":
			await say(todo("You're a true hero! Take this and #p%d# will acknowledge you." % int(path["town_npc"])))
			if complete_quest():
				take_item(int(path["marble"]), SecondJob.MARBLES)


## Sends the character into a free copy of [param test_map], or says the test is full.
func _enter_test(test_map: int) -> void:
	if not warp_to_instance(test_map):
		await say(todo("Every test room is in use right now. Please come back a little later."))
