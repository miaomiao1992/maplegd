## The house pets' Roam Freely behavior tree as Classic World stores it (Etc/HousingPetBehavior.img/root;
## decomp/spec/pets.md "House roaming" 10–14), values unclamped. [PetBehaviorTree] builds and runs it.
class_name PetBehaviorData
extends Resource

## The root node. A node is {"type": 0–11, "args": {argument index 0–3 → value} (the ones the image has), "weight"
## (a weighted random's child), "children": its nodes in order}; absent keys are absent in the image.
@export var root: Dictionary = { }
