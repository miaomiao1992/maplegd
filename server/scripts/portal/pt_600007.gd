## The hidden portal of quest 600007 (CW script "pt_600007"): [JournalPortal]. Its line is TODO_DIALOG.
extends JournalPortal


func _init() -> void:
	quest_id = 600007
	reward = 2430050
	found = NpcScript.todo("High up in the old tree, the next sheet had been kept all this time.")
