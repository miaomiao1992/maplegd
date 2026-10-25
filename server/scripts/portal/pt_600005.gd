## The hidden portal of quest 600005 (CW script "pt_600005"): [JournalPortal]. Its line is TODO_DIALOG.
extends JournalPortal


func _init() -> void:
	quest_id = 600005
	reward = 2430048
	found = NpcScript.todo("Wedged in a crack in the rocks was the next sheet of the log.")
