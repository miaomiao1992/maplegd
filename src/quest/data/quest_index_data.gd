## Every converted quest's id, the quests each NPC starts or completes, and Quest/QuestCategory.img (the quest
## window's groups and the NPC quest icons; decomp/spec/quests.md "NPC quest icons and lists", "Quest window").
class_name QuestIndexData
extends Resource

@export var quest_ids: Array = []
## NPC template id → the ids of the quests it starts or completes.
@export var npc_quests: Dictionary = { }
@export var categories: Dictionary = { }
