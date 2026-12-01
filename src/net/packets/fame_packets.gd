## Character info and fame's messages (characters.md "Fame"): the fame results and their builders.
## The ops stay in [Packet], the op registry.
class_name FamePackets
extends RefCounted

## A fame request's "result".
const RESULT_GIVEN: int = 0
const RESULT_BAD_NAME: int = 1
const RESULT_LOW_LEVEL: int = 2
const RESULT_TODAY: int = 3
const RESULT_THIS_MONTH: int = 4
const RESULT_RECEIVED: int = 5


## [param show_pet]: the request came from a double-click on the pet, and the reply opens its panel (pets.md "The pet
## panel").
static func character_info_request(character_id: int, show_pet: bool = false) -> Dictionary:
	return { "op": Packet.CHARACTER_INFO_REQUEST, "character_id": character_id, "show_pet": show_pet }


## [param citizenship]: the character's citizenship record text ([constant Citizenship.RECORD]);
## [param account_citizen]: whether any character of its account has citizenship; [param pet_info]: the summoned pet
## ({"item_id", "name", "level", "closeness", "fullness", "equip"}; empty without one; ui-windows.md 846);
## [param home_names]: each citizenship record's home name ([method Citizenship.get_home_names]).
static func character_info(
	character_id: int,
	character_name: String,
	level: int,
	job: int,
	fame_value: int,
	look: Array,
	items: Array,
	citizenship: String = "",
	account_citizen: bool = false,
	pet_info: Dictionary = { },
	home_names: Array[String] = Citizenship.get_home_names(0, ""),
) -> Dictionary:
	return {
		"op": Packet.CHARACTER_INFO,
		"character_id": character_id,
		"name": character_name,
		"level": level,
		"job": job,
		"fame": fame_value,
		"look": look,
		"items": items,
		"citizenship": citizenship,
		"account_citizen": account_citizen,
		"pet": pet_info,
		"home_names": home_names,
	}


static func fame(character_id: int, up: bool) -> Dictionary:
	return { "op": Packet.FAME, "character_id": character_id, "up": up }


static func fame_result(
	result: int,
	character_name: String = "",
	up: bool = true,
	new_fame: int = 0,
	character_id: int = 0,
) -> Dictionary:
	return {
		"op": Packet.FAME_RESULT,
		"result": result,
		"name": character_name,
		"up": up,
		"fame": new_fame,
		"character_id": character_id,
	}
