## The draw order inside one map layer's life container (decomp/spec/map-rendering.md 13, 13a): by
## −10 × zMass + kind, where zMass is the foothold group the thing stands on (0 on a ladder or rope; kept in the
## air) and kind puts mob < other players < NPC < the local character < drop (the local character's movement
## object is made with the flag that picks +7 over +2). NPCs take their foothold's layer and group; drops their
## landing foothold's. Equal keys keep their order (insertion order).
## Nodes pinned to an owner ([constant OWNER_META]) draw right before or after it ([constant SIDE_META] −1 / +1);
## anything else (effects, projectiles) draws above the layer's life, in its own order.
class_name LifeDrawOrder
extends RefCounted

## Kind offsets within a zMass (the client's 29990 + k).
const KIND_MOB: int = 1
const KIND_CHARACTER: int = 2
const KIND_NPC: int = 5
const KIND_LOCAL_CHARACTER: int = 7
const KIND_DROP: int = 9
## A pet with Pets Back off (map-rendering.md 13: 29993, 29998 while it chases a drop).
const KIND_PET: int = 3
const KIND_PET_CHASING: int = 8
## Reactors draw at 30000 · page − 10 · zMass + 29990 (map-rendering.md 13): kind 0, under the mobs of their zMass
## (the life keys above already leave out the client's shared 29990 base).
const KIND_REACTOR: int = 0
## Effects and other nodes without a kind draw above every life key of the layer.
const KIND_OTHER: int = 1 << 20
## Metadata: the node this one is drawn next to, and on which side (−1 before, +1 after).
const OWNER_META: StringName = &"draw_owner"
const SIDE_META: StringName = &"draw_side"
## Metadata: the last zMass a mover stood on, and a drop's (from its landing foothold).
const Z_MASS_META: StringName = &"z_mass"
## Metadata: an owned effect's z relative to its owner (map-rendering.md 13b); with [constant OWNER_META] the node
## sorts at the owner's key + this, among the layer's life (equal keys: the later node on top).
const RELATIVE_Z_META: StringName = &"relative_z"


## Reorders [param container]'s children by the client's z rules, moving only what is out of place.
static func sort(container: Node) -> void:
	var children: Array[Node] = container.get_children()
	var entries: Array = []
	for index: int in children.size():
		var node: Node = children[index]
		var owner_node: Node = node.get_meta(OWNER_META, null) as Node if node.has_meta(OWNER_META) else null
		if owner_node != null and (not is_instance_valid(owner_node) or owner_node.get_parent() != container):
			owner_node = null
		if owner_node != null and node.has_meta(RELATIVE_Z_META):
			entries.append(
				[get_key(owner_node) + int(node.get_meta(RELATIVE_Z_META)), node.get_index(), 0, index, node]
			)
			continue
		var anchor: Node = owner_node if owner_node != null else node
		var side: int = int(node.get_meta(SIDE_META, 0)) if owner_node != null else 0
		entries.append([get_key(anchor), anchor.get_index(), side, index, node])
	entries.sort_custom(
		func(a: Array, b: Array) -> bool:
			for field: int in 4:
				if a[field] != b[field]:
					return a[field] < b[field]
			return false,
	)
	for index: int in entries.size():
		var node: Node = entries[index][4]
		if node.get_index() != index:
			container.move_child(node, index)


## The draw key of [param node]: −10 × zMass + its kind; [constant KIND_OTHER] for nodes that aren't life.
static func get_key(node: Node) -> int:
	if node is Mob:
		return -10 * _get_z_mass((node as Mob).playback, node) + KIND_MOB
	if node is Player:
		return -10 * _get_z_mass((node as Player).controller, node) + KIND_LOCAL_CHARACTER
	if node is Npc:
		return -10 * _get_z_mass((node as Npc).playback, node) + KIND_NPC
	if node is RemoteCharacter:
		return -10 * _get_z_mass((node as RemoteCharacter).playback, node) + KIND_CHARACTER
	if node is PetView and not node.has_meta(SIDE_META):
		var pet := node as PetView
		var chasing: bool = (
			pet.movement is PetMovementController and not is_nan((pet.movement as PetMovementController).drop_x)
		)
		return -10 * _get_z_mass(pet.movement, node) + (KIND_PET_CHASING if chasing else KIND_PET)
	if node is DropView:
		return -10 * int(node.get_meta(Z_MASS_META, 0)) + KIND_DROP
	if node is ReactorView:
		return -10 * int(node.get_meta(Z_MASS_META, 0)) + KIND_REACTOR
	return KIND_OTHER


## The foothold group a mover stands on, remembered for when it is in the air.
static func _get_z_mass(controller: MovementController, node: Node) -> int:
	if controller != null:
		if controller.ladder_rope != null:
			node.set_meta(Z_MASS_META, 0)
		elif controller.foothold != null:
			node.set_meta(Z_MASS_META, controller.foothold.group)
	return int(node.get_meta(Z_MASS_META, 0))
