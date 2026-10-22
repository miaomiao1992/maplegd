## The draw order inside one map layer's life container, in bands: drops, then mobs (by −10 × zMass, zMass being
## the foothold group they stand on: 0 on a ladder or rope, kept in the air; decomp/spec/map-rendering.md 13),
## then other nodes (effects, projectiles) in their own order, then NPCs, then the character on top. Equal keys
## keep their order. Nodes pinned to an owner ([constant OWNER_META]) draw right before or after it
## ([constant SIDE_META] −1 / +1).
##
## Only the mobs' zMass order follows the spec: its NPC, drop and character z (NPCs and drops above characters)
## contradict live play, so the bands keep the order checked against the clients before (accuracy.md P3-06).
class_name LifeDrawOrder
extends RefCounted

## Band bases: far apart so a mob's −10 × zMass key stays inside its band.
const BAND_DROP: int = -(2 << 20)
const BAND_MOB: int = 0
const BAND_OTHER: int = 1 << 20
const BAND_NPC: int = 2 << 20
const BAND_CHARACTER: int = 3 << 20
## Metadata: the node this one is drawn next to, and on which side (−1 before, +1 after).
const OWNER_META: StringName = &"draw_owner"
const SIDE_META: StringName = &"draw_side"
## Metadata: the last zMass a mover stood on.
const Z_MASS_META: StringName = &"z_mass"


## Reorders [param container]'s children by their keys, moving only what is out of place.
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


## The draw key of [param node]: its band, and for mobs −10 × zMass within it.
static func get_key(node: Node) -> int:
	if node is Mob:
		return BAND_MOB - 10 * _get_z_mass((node as Mob).playback, node)
	if node is Player:
		return BAND_CHARACTER
	if node is Npc:
		return BAND_NPC
	if node is DropView:
		return BAND_DROP
	return BAND_OTHER


## The foothold group the mover stands on, remembered for when it is in the air.
static func _get_z_mass(controller: MovementController, node: Node) -> int:
	if controller != null:
		if controller.ladder_rope != null:
			node.set_meta(Z_MASS_META, 0)
		elif controller.foothold != null:
			node.set_meta(Z_MASS_META, controller.foothold.group)
	return int(node.get_meta(Z_MASS_META, 0))
