## Roam Freely runs only in a house map (field type 10) with its house info loaded and the pet setting on Roam
## Freely; the decoration mode pauses it (decomp/spec/pets.md "House roaming (Roam Freely)" 1).
extends "res://test/fixtures/cw_test.gd"


func _housing_in(map_id: int, pet_setting: int) -> HousingClient:
	var field: Field = autofree(Field.new())
	field.data = Assets.map(map_id)
	var housing := HousingClient.new(field)
	housing.house = { "pet": pet_setting, "is_owner": true }
	return housing


func test_roams_in_a_house_set_to_roam_freely() -> void:
	assert_true(_housing_in(88001000, Housing.PET_ROAM).is_pet_roaming())


func test_follows_with_the_default_setting() -> void:
	assert_false(_housing_in(88001000, Housing.PET_DEFAULT).is_pet_roaming())


func test_follows_until_the_house_info_is_loaded() -> void:
	var housing: HousingClient = _housing_in(88001000, Housing.PET_ROAM)
	housing.house = { }
	assert_false(housing.is_pet_roaming())


## The field type decides, not the house info alone.
func test_follows_outside_a_house_map() -> void:
	assert_false(_housing_in(100000000, Housing.PET_ROAM).is_pet_roaming())


func test_decorating_pauses_it() -> void:
	var housing: HousingClient = _housing_in(88001000, Housing.PET_ROAM)
	assert_false(housing.is_decorating())
	housing.editor = HouseEditor.new(housing.field, null, housing)
	housing.editor.active = true
	assert_true(housing.is_decorating())
