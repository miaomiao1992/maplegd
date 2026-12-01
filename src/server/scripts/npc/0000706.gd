## The Bluebell Bud in Forgotten Hollow (CW script "bluebell_706"): the way to its twin (NPC 616) in Sleepy
## Dungeon I.
extends HollowBluebell


const TWIN_MAP: int = 10005050


func _init() -> void:
	flower_name = "Bluebell Bud"
	map_id = TWIN_MAP
	spot = Vector2i(724, 1624)


static func get_teleports(_from_map: int) -> Array[int]:
	return [TWIN_MAP]
