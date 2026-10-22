## The draw order inside one map layer's life container (decomp/spec/map-rendering.md 13): by
## −10 × zMass + kind, where zMass is the foothold group the thing stands on (0 on a ladder or rope; in the air it
## keeps its last one) and kind puts mob < character < drop. Equal keys keep their order (insertion order).
## NPCs draw under all other life of the layer: the spec's NPC z (above characters) contradicts live play, where
## the character walks in front of NPCs (accuracy.md P3-06).
## Nodes pinned to an owner ([constant OWNER_META]) draw right before or after it ([constant SIDE_META] −1 / +1);
## anything else (effects, projectiles) draws above the layer's life, in its own order.
class_name LifeDrawOrder
extends RefCounted

## Kind offsets within a zMass (the client's 29990 + k).
const KIND_MOB: int = 1
const KIND_CHARACTER: int = 2
## NPCs: below every life key of the layer (see the class notes).
const KIND_NPC: int = -(1 << 20)
const KIND_DROP: int = 9
## Effects and other nodes without a kind draw above every life key of the layer.
const KIND_OTHER: int = 1 << 20
## Metadata: the node this one is drawn next to, and on which side (−1 before, +1 after).
const OWNER_META: StringName = &"draw_owner"
const SIDE_META: StringName = &"draw_side"
## Metadata: the last zMass a mover stood on, and a drop's (from its landing foothold).
const Z_MASS_META: StringName = &"z_mass"


## Reorders [param container]'s children by the client's z rules, moving only what is out of place.
static func sort(container: Node) -> void:
	var children: Array[Node] = container.get_children()
	var entries: Array = []
	for index: int in children.size():
		var node: Node = children[index]
		var owner_node: Node = node.get_meta(OWNER_META, null) as Node if node.has_meta(OWNER_META) else null
		if owner_node != null and (not is_instance_valid(owner_node) or owner_node.get_parent() != container):
			owner_node = null
		var anchor: Node = owner_node if owner_node != null else node
		var side: int = int(node.get_meta(SIDE_META, 0)) if owner_node != null else 0
		entries.append([get_key(anchor), anchor.get_index(), side, index, node])
	entries.sort_custom(func(a: Array, b: Array) -> bool:
			for field: int in 4:
				if a[field] != b[field]:
					return a[field] < b[field]
			return false)
	for index: int in entries.size():
		var node: Node = entries[index][4]
		if node.get_index() != index:
			container.move_child(node, index)


## The draw key of [param node]: −10 × zMass + its kind; [constant KIND_OTHER] for nodes that aren't life.
static func get_key(node: Node) -> int:
	var kind: int = _get_kind(node)
	if kind == KIND_OTHER or kind == KIND_NPC:
		return kind
	return -10 * _get_z_mass(node) + kind


static func _get_kind(node: Node) -> int:
	if node is Mob:
		return KIND_MOB
	if node is Player:
		return KIND_CHARACTER
	if node is Npc:
		return KIND_NPC
	if node is DropView:
		return KIND_DROP
	return KIND_OTHER


## The foothold group [param node] stands on, remembered for when it is in the air.
static func _get_z_mass(node: Node) -> int:
	var controller: MovementController = null
	if node is Player:
		controller = (node as Player).controller
	elif node is Mob:
		controller = (node as Mob).playback
	elif node is Npc:
		controller = (node as Npc).playback
	if controller != null:
		if controller.ladder_rope != null:
			node.set_meta(Z_MASS_META, 0)
		elif controller.foothold != null:
			node.set_meta(Z_MASS_META, controller.foothold.group)
	return int(node.get_meta(Z_MASS_META, 0))
