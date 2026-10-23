## A rainbow snail shell that makes wishes come true!?, the fail script (CW script "q10130f", new in CW with no
## older script): runs when the complete check fails (no shell held). Placeholder text (TODO_DIALOG, the user's call
## 2026-10-23); it changes nothing. CW's real handling of a used shell is unknown.
extends QuestScript


func talk() -> void:
	await say(todo("Did you get the #b#t2210000##k from #o0700004# at #b#m010000013##k yet? Bring it to me!"))
