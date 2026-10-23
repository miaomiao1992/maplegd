## A rainbow snail shell that makes wishes come true!?, the end (CW script "q10130e", new in CW with no older
## script): placeholder text (TODO_DIALOG, the user's call 2026-10-23). It runs when the character holds the shell
## (the complete check): NPC 218 takes it and the quest completes. CW's real lines and any reward are unknown.
extends QuestScript

const RAINBOW_SHELL: int = 2210000


func talk() -> void:
	if await say(todo("You brought back the #b#t2210000##k! Let me have a look at it..."), false, true) != NEXT:
		return
	await say(todo("So that's what it does... Thanks for checking for me. You can keep the lesson."), true, false)
	# The completion checks the shell is held, so it goes first.
	if complete_quest():
		take_item(RAINBOW_SHELL)
