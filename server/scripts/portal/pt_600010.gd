## The hidden portal of quest 600010 (CW script "pt_600010"): [JournalPortal]. Its line is TODO_DIALOG.
extends JournalPortal


func _init() -> void:
	quest_id = 600010
	reward = 1002994
	found = NpcScript.todo("The trail finally ran out, and the treasure was lying there waiting.")
