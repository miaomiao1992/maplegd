## A rainbow snail shell that makes wishes come true!?, the end (CW script "q10130e", new in CW with no older
## script): placeholder text (TODO_DIALOG, the user's call 2026-10-23). It runs when the character holds the shell
## (the complete check): NPC 218 takes it, the quest completes, and gives 2,021 EXP, 658 mesos and a Shoes Speed
## Scroll: Chaos (players' reports on MeowDB's quest tracker, 2026-10-29; CW's Act is empty). CW's real lines are
## unknown.
extends QuestScript

const RAINBOW_SHELL: int = 2210000
const REWARD_EXP: int = 2021
const REWARD_MESOS: int = 658
const SHOES_SPEED_CHAOS: int = 2040707


func talk() -> void:
	if await say(todo("You brought back the #b#t2210000##k! Let me have a look at it..."), false, true) != NEXT:
		return
	await say(todo("So that's what it does... Thanks for checking for me. You can keep the lesson."), true, false)
	# The completion checks the shell is held, so it goes first.
	if not complete_quest():
		return
	take_item(RAINBOW_SHELL)
	gain_exp(REWARD_EXP)
	gain_mesos(REWARD_MESOS)
	give_quest_item(SHOES_SPEED_CHAOS)
