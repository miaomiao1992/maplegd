@tool
## A pet equip's worn look (Character/PetEquip/<id>.img; decomp/spec/pets.md "Commands and food" 2a): for each pet
## it fits, that pet's actions drawn over the pet. The inventory side is its [ItemData].
class_name PetEquipData
extends Resource

@export var id: int = 0
## Pet item id → {action name → animation}; a pet missing here can't wear it.
@export var pets: Dictionary = { }


## Whether the equip fits pet [param pet_id].
func fits(pet_id: int) -> bool:
	return pets.has(pet_id)
