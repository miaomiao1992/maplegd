## The stand-in for a quest script not written yet: it says so (searchable [TODO_QUEST_SCRIPT]) and changes nothing.
class_name TodoQuestScript
extends QuestScript

var script_name: String = ""


func talk() -> void:
	await say("[TODO_QUEST_SCRIPT] %s" % script_name)
