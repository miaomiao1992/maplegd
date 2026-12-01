## A drop's Pick-Up Rights (drops.md 14, 20a-20g): the party loot mode it was made under, its pick-up priority, the
## leader rule's lists, and the ownership test the client runs before asking for a drop and the server runs on every
## request. The mode is the drop's own, so a later change of the party's mode leaves the drops on the ground alone.
class_name DropRights
extends RefCounted

## The party's mode when the drop was made ([constant Parties.LOOT_CONTRIBUTION] and so on).
var loot_mode: int = Parties.LOOT_CONTRIBUTION
## Contribution: the character with pick-up priority (0 for none), and whether its priority has ended.
var priority_owner_id: int = 0
var priority_over: bool = true
## CW's flag A: with a member list, the leader rule holds only when this and [member leader_restricted] are both
## set (drops.md 20e; their exact meaning isn't pinned).
var leader_rule: bool = false
## Party Leader mode without a member list: the leader rule applies only while the party's leader is in this list.
var leader_ids: Array[int] = []
## The optional member list: who may loot, its leader, and CW's flag B.
var has_members: bool = false
var list_leader_id: int = 0
var leader_restricted: bool = false
var member_ids: Array[int] = []


## Whether [param character_id] may take a drop with these rights (drops.md 14, 20c-20e). [param kind]: the owner
## type % 3; [param party_id] and [param party_leader_id]: the character's party (0 for none); [param leader_here]:
## that leader is on the character's map and channel.
func may_loot(
	kind: int,
	source_id: int,
	owner_id: int,
	character_id: int,
	party_id: int,
	party_leader_id: int,
	leader_here: bool,
) -> bool:
	if kind == DropPackets.OWN_FREE:
		return true
	if kind == DropPackets.OWN_OWNER:
		return source_id == 0 or owner_id == character_id
	if loot_mode == Parties.LOOT_CONTRIBUTION:
		return source_id == 0 or has_priority_rights(owner_id, character_id, party_id)
	if has_members:
		return (
			character_id in member_ids
			and (
				loot_mode != Parties.LOOT_LEADER or character_id == list_leader_id
				or not leader_rule or not leader_restricted
			)
		)
	if source_id != 0 and owner_id != party_id:
		return false
	if loot_mode != Parties.LOOT_LEADER or party_leader_id not in leader_ids:
		return true
	# The leader rule: a non-leader is refused only while the leader is on its map (drops.md 17).
	return character_id == party_leader_id or not leader_here


## Contribution's test on a party drop (drops.md 20c): the priority owner at once; the others once the priority is
## over, when they are in the member list (without one: in the owning party).
func has_priority_rights(owner_id: int, character_id: int, party_id: int) -> bool:
	if priority_owner_id != 0 and priority_owner_id == character_id:
		return true
	if not priority_over:
		return false
	if has_members:
		return character_id in member_ids
	return owner_id == party_id


## Whether the drop shows dimmed to [param character_id] (drops.md 20f): a party's Contribution drop it has no
## rights on yet.
func is_dimmed(kind: int, source_id: int, owner_id: int, character_id: int, party_id: int) -> bool:
	return (
		kind == DropPackets.OWN_PARTY and loot_mode == Parties.LOOT_CONTRIBUTION
		and source_id != 0 and not has_priority_rights(owner_id, character_id, party_id)
	)


## Replaces the member list (drops.md 20c, the "member list" message).
func set_members(leader_id: int, restricted: bool, ids: Array) -> void:
	has_members = true
	list_leader_id = leader_id
	leader_restricted = restricted
	member_ids.assign(ids)


## The drop-enter message's Pick-Up Rights fields (drops.md 20b), with [param priority_ms] of priority left.
func to_message(priority_ms: int) -> Dictionary:
	return {
		"loot_mode": loot_mode,
		"priority_owner_id": priority_owner_id,
		"priority_ms": priority_ms,
		"leader_rule": leader_rule,
		"leader_ids": _to_plain(leader_ids),
		"has_members": has_members,
		"list_leader_id": list_leader_id,
		"leader_restricted": leader_restricted,
		"member_ids": _to_plain(member_ids),
	}


## [param ids] as the untyped array a message carries.
static func _to_plain(ids: Array[int]) -> Array:
	var plain: Array = []
	plain.assign(ids)
	return plain


## The rights a drop-enter [param message] carries. The priority runs only for a party's Contribution drop that
## came with time left (drops.md 20b); [param kind] is its owner type % 3.
static func from_message(message: Dictionary, kind: int) -> DropRights:
	var rights := DropRights.new()
	rights.loot_mode = int(message.get("loot_mode", Parties.LOOT_CONTRIBUTION))
	rights.priority_owner_id = int(message.get("priority_owner_id", 0))
	rights.priority_over = not (
		kind == DropPackets.OWN_PARTY and rights.loot_mode == Parties.LOOT_CONTRIBUTION
		and int(message.get("priority_ms", 0)) > 0
	)
	rights.leader_rule = bool(message.get("leader_rule", false))
	rights.leader_ids.assign(message.get("leader_ids", []))
	if bool(message.get("has_members", false)):
		rights.set_members(
			int(message.get("list_leader_id", 0)),
			bool(message.get("leader_restricted", false)),
			message.get("member_ids", []),
		)
	return rights
