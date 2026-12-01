## How many of a quest item its quest asks for (decomp/spec/pets.md "Pickup" 2, drops.md 23a): a pet ignores a
## quest item's drop once its owner holds that many. The item must have the "quest" flag; the first quest that lists
## it decides (the lowest quest id, by its completion's item requirements: assumed, the client's item → quests table
## wasn't traced). The quest's state isn't checked. (An item "max" value would replace the count for
## "reqQuestComplete" items and set the need of other items; no CW item has one, so it isn't read.)
class_name QuestItemNeeds
extends RefCounted

## Item id → the amount its first quest asks for, built on first use from every converted quest, per asset root.
static var _needs: Dictionary[int, int] = { }
static var _built_root: String = ""


## The amount of [param item_id] its quest asks for; 0 for an item that isn't a quest item or that no quest lists.
static func get_need(item_id: int) -> int:
	var item: ItemData = Assets.item(item_id)
	if item == null or int(item.info.get("quest", 0)) == 0:
		return 0
	if _built_root != Assets.root:
		_built_root = Assets.root
		_needs = build(_load_quests())
	return _needs.get(item_id, 0)


## Whether [param held] of [param item_id] is all its quest asks for (never for an item with no need).
static func is_enough(item_id: int, held: int) -> bool:
	var need: int = get_need(item_id)
	return need > 0 and held >= need


## Item id → the amount the first of [param quests] that lists it asks for.
static func build(quests: Array[QuestData]) -> Dictionary[int, int]:
	var needs: Dictionary[int, int] = { }
	for quest: QuestData in quests:
		for entry: Dictionary in QuestData.get_entries(quest.complete_check, "item"):
			var item_id: int = int(entry.get("id", 0))
			if item_id != 0 and not needs.has(item_id):
				needs[item_id] = int(entry.get("count", 0))
	return needs


static func _load_quests() -> Array[QuestData]:
	var quests: Array[QuestData] = []
	var index: QuestIndexData = Assets.quest_index()
	if index == null:
		return quests
	var ids: Array = index.quest_ids.duplicate()
	ids.sort()
	for quest_id: int in ids:
		var quest: QuestData = Assets.quest(quest_id)
		if quest != null:
			quests.append(quest)
	return quests
