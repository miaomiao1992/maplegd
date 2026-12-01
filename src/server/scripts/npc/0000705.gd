## The Fully Bloomed Bluebell in Forgotten Hollow (CW script "bluebell_705"): the way to its twin (NPC 321) in The
## Field Up North of Ellinia.
extends HollowBluebell


const TWIN_MAP: int = 10002050


func _init() -> void:
	flower_name = "Fully Bloomed Bluebell"
	map_id = TWIN_MAP
	spot = Vector2i(-1431, 1879)


static func get_teleports(_from_map: int) -> Array[int]:
	return [TWIN_MAP]
