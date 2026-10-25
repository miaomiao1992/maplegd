## The hidden portal of quest 600009 (CW script "pt_600009"): [JournalPortal]. Its line is TODO_DIALOG.
extends JournalPortal


func _init() -> void:
	quest_id = 600009
	reward = 2430052
	found = NpcScript.todo("The four scraps line up into a single sheet again. One page left!")
