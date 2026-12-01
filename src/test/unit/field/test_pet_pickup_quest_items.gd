## A pet ignores a quest item's drop once its owner holds the amount the item's quest asks for (decomp/spec/pets.md
## "Pickup" 2, drops.md 23a): it neither walks to it nor picks it up. Fewer than that, other items and mesos are
## looted as before.
extends "res://test/fixtures/cw_test.gd"

const Helpers: GDScript = preload("res://test/unit/physics/physics_helpers.gd")
## Orange Mushroom Cap: no quest item.
const PLAIN_ITEM: int = 4000001
const PET_X: int = 400
const DROP_X: int = 450

var _field: Field
var _pets: PetClient
## A quest item a quest asks for, and how many.
var _quest_item: int = 0
var _need: int = 0


func before_all() -> void:
	super()
	var index: QuestIndexData = Assets.quest_index()
	var ids: Array = index.quest_ids.duplicate()
	ids.sort()
	for quest_id: int in ids:
		for entry: Dictionary in QuestData.get_entries(Assets.quest(quest_id).complete_check, "item"):
			var item: ItemData = Assets.item(int(entry.get("id", 0)))
			if _quest_item == 0 and item != null and int(item.info.get("quest", 0)) != 0 and int(entry["count"]) > 1:
				_quest_item = item.id
				_need = int(entry["count"])


func before_each() -> void:
	_field = autofree(Field.new())
	_field.space = Helpers.space_of(Helpers.HENESYS)
	_field.remotes = RemoteCharacters.new(_field)
	_field.field_drops = FieldDrops.new(_field)
	_pets = PetClient.new(_field)
	_pets.record = { "skill": Pets.SKILL_PICKUP_ITEM | Pets.SKILL_DROP_SWEEP }
	var ground: Foothold = _field.space.get_foothold(150)
	var pet_owner: PlayerMovementController = Helpers.player_at(_field.space, PET_X, ground)
	var controller := PetMovementController.new(_field.space, pet_owner)
	controller.place_by_owner()
	_pets.set(&"_controller", controller)


## A landed drop of [param item_id] (or [param meso]) 50 px from the pet, or under it.
func _drop(item_id: int, meso: int = 0, at_x: int = DROP_X) -> DropView:
	var drop: DropView = autofree(DropView.new())
	drop.id = _field.drops.size() + 1
	drop.item_id = item_id
	drop.meso = meso
	drop.state = DropView.State.GROUND
	drop.landing = Vector2i(at_x, _field.space.get_foothold(150).height_at(at_x))
	_field.drops[drop.id] = drop
	return drop


func _hold(item_id: int, count: int) -> void:
	_field.inventory = { ItemData.get_tab(item_id): { 1: [item_id, count] } }


## Whether the pet heads for a drop (Auto Move).
func _walks_to_a_drop() -> bool:
	_pets.call(&"_pick_drop_target", 0)
	var controller: PetMovementController = _pets.get(&"_controller")
	return not is_nan(controller.drop_x)


## Whether the pet asked to pick [param drop] up (the per-drop retry time is set with the request).
func _picks_up(drop: DropView) -> bool:
	var retries: Dictionary = _pets.get(&"_pick_retry_ms")
	retries.clear()
	_pets.call(&"_try_pick_up", 0)
	return retries.has(drop.id)


func test_the_need_is_the_first_quests_amount() -> void:
	assert_gt(_quest_item, 0, "the data has a quest item a quest asks for")
	assert_eq(QuestItemNeeds.get_need(_quest_item), _need)
	assert_eq(QuestItemNeeds.get_need(PLAIN_ITEM), 0, "not a quest item")
	assert_false(QuestItemNeeds.is_enough(_quest_item, _need - 1))
	assert_true(QuestItemNeeds.is_enough(_quest_item, _need))
	assert_true(QuestItemNeeds.is_enough(_quest_item, _need + 5))
	assert_false(QuestItemNeeds.is_enough(PLAIN_ITEM, 9999), "an item no quest lists is never enough")
	# The first quest that lists the item decides; its state doesn't matter.
	var first := QuestData.new()
	first.id = 1
	first.complete_check = { "item": { "0": { "id": 4031000, "count": 3 }, "1": { "id": 4031001, "count": 1 } } }
	var second := QuestData.new()
	second.id = 2
	second.complete_check = { "item": { "0": { "id": 4031000, "count": 50 }, "1": { "id": 4031002, "count": 7 } } }
	var quests: Array[QuestData] = [first, second]
	assert_eq(QuestItemNeeds.build(quests), { 4031000: 3, 4031001: 1, 4031002: 7 })


func test_a_pet_takes_a_quest_item_the_owner_holds_fewer_of() -> void:
	_hold(_quest_item, _need - 1)
	_drop(_quest_item)
	assert_true(_walks_to_a_drop())
	var under: DropView = _drop(_quest_item, 0, PET_X)
	assert_true(_picks_up(under))
	_field.inventory = { }
	assert_true(_walks_to_a_drop(), "holding none")
	assert_true(_picks_up(under))


func test_a_pet_ignores_a_quest_item_the_owner_holds_enough_of() -> void:
	_hold(_quest_item, _need)
	_drop(_quest_item)
	assert_false(_walks_to_a_drop(), "it doesn't walk to it")
	var under: DropView = _drop(_quest_item, 0, PET_X)
	assert_false(_picks_up(under), "nor pick it up")
	_hold(_quest_item, _need + 3)
	assert_false(_walks_to_a_drop())
	assert_false(_picks_up(under))


func test_other_items_and_mesos_are_unaffected() -> void:
	_hold(PLAIN_ITEM, 500)
	_drop(PLAIN_ITEM)
	assert_true(_walks_to_a_drop(), "no quest item")
	assert_true(_picks_up(_drop(PLAIN_ITEM, 0, PET_X)))
	_field.drops.clear()
	_hold(_quest_item, _need)
	_drop(0, 100)
	assert_true(_walks_to_a_drop(), "mesos")
	assert_true(_picks_up(_drop(0, 100, PET_X)))
