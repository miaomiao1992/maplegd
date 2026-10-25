## The hidden portal of quest 600006 (CW script "pt_600006"): [JournalPortal]. Its line is TODO_DIALOG.
extends JournalPortal


func _init() -> void:
	quest_id = 600006
	reward = 2430049
	found = NpcScript.todo("The monsters here really were holding the next sheet.")
