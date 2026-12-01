## The map's drops (drops.md): a drop entering where it lands (its arc starting from its dying source mob), leaving
## (flying to its picker or fading, still ticked meanwhile), and the local character's pickups with the ownership
## rules, including the party's Pick-Up Rights each drop carries (drops.md 20a-20f): a Contribution drop the
## character has no rights on yet shows dimmed until its priority ends (the server's message, a new member list, or
## the drop's own timer). [member Field.drops] stays the map's drop list; [method Field._on_tick] ticks it and
## [member leaving].
class_name FieldDrops
extends FieldClient

## The pickup box around the character's feet: x ± 25, y − 50 .. + 10 (CDropPool::TryPickUpDrop 0x1417FFA30).
const PICKUP_BOX := Rect2i(-25, -50, 50, 60)
## A drop is asked for again only this long after the last request for it, and requests are this far apart.
const PICKUP_RETRY_MS: int = 3000
const PICKUP_GAP_MS: int = 30

## When the last pickup request went out (field ms).
var _last_pickup_ms: int = -PICKUP_GAP_MS

## Drops that left the field but still play their pickup flight or fade (they free themselves when done).
var leaving: Array[DropView] = []
## When each drop may be asked for again.
var _pickup_retry_ms: Dictionary[int, int] = { }


func register(router: MessageRouter) -> void:
	router.on(Packet.DROP_ENTER_FIELD, _on_drop_entered)
	router.on(Packet.DROP_LEAVE_FIELD, _on_drop_leave_field)
	router.on(Packet.DROP_PRIORITY_OVER, _on_priority_over)
	router.on(Packet.DROP_MEMBER_LIST, _on_member_list)


## A map change: the leaving drops and the pickup retry times go with the map.
func on_map_left() -> void:
	leaving.clear()
	_pickup_retry_ms.clear()


## A drop entered the map (DROP_ENTER_FIELD): it shows in the layer and zMass of the ground it lands on, above the
## life there ([LifeDrawOrder]). A new drop's arc starts where this client shows its (dying) source mob (drops.md 5).
func _on_drop_entered(message: Dictionary) -> void:
	var source: Mob = field.field_mobs.dying.get(
		int(message["source_id"]),
		field.field_mobs.by_id.get(int(message["source_id"])),
	)
	if source != null and int(message["enter_type"]) == DropPackets.ENTER_NEW:
		message = message.duplicate()
		message["from_x"] = source.shown_position.x
		message["from_y"] = source.shown_position.y
	var drop := DropView.new()
	drop.name = &"Drop%d" % int(message["id"])
	drop.setup(message)
	var below: Array = field.space.find_foothold_below(drop.landing.x, drop.landing.y - 1)
	var container: Node2D = field.get_life_container(below[0].layer if below[0] != null else 0)
	drop.set_meta(LifeDrawOrder.Z_MASS_META, below[0].group if below[0] != null else 0)
	container.add_child(drop)
	LifeDrawOrder.sort(container)
	field.drops[drop.id] = drop
	drop.priority_ended.connect(_show_rights.bind(drop))
	_show_rights(drop)


## A Contribution drop's pick-up priority ended early or on time (drops.md 20c).
func _on_priority_over(message: Dictionary) -> void:
	var drop: DropView = field.drops.get(int(message["id"]))
	if is_instance_valid(drop):
		drop.end_priority()
		_show_rights(drop)


## A drop's member list was replaced (drops.md 20c).
func _on_member_list(message: Dictionary) -> void:
	var drop: DropView = field.drops.get(int(message["id"]))
	if is_instance_valid(drop):
		drop.rights.set_members(
			int(message["leader_id"]),
			bool(message["leader_restricted"]),
			message.get("member_ids", []),
		)
		_show_rights(drop)


## Dims every drop the character has no rights on yet, and restores the others (after the party changed).
func refresh_rights() -> void:
	for drop: DropView in field.drops.values():
		if is_instance_valid(drop):
			_show_rights(drop)


## Dims [param drop] while it is a party's Contribution drop the character can't loot yet (drops.md 20f).
func _show_rights(drop: DropView) -> void:
	drop.dimmed = drop.rights.is_dimmed(
		drop.own_type % 3,
		drop.source_id,
		drop.owner_id,
		field.get_own_character_id(),
		int(_get_party().get("party_id", 0)),
	)


## The character's party data, empty without one.
func _get_party() -> Dictionary:
	return field.party_client.party if field.party_client != null else { }


func _on_drop_leave_field(message: Dictionary) -> void:
	var drop: DropView = field.drops.get(int(message["id"]))
	field.drops.erase(int(message["id"]))
	_pickup_retry_ms.erase(int(message["id"]))
	if is_instance_valid(drop):
		# A picked-up drop flies to its picker; only the local character's pickup makes the sound (drops.md 8).
		var picker_id: int = int(message.get("character_id", 0))
		var own: bool = field.connection == null or picker_id == field.connection.character_id
		var picker: Node2D = field.player if field.connection == null else field.get_character(picker_id)
		var leave_type: int = int(message["type"])
		# A pet's pickup flies to the pet (drops.md 5).
		if leave_type == DropPackets.LEAVE_PET:
			picker = field.pet_client.get_view(picker_id) if field.pet_client != null else null
			leave_type = DropPackets.LEAVE_PICKED_UP
		drop.leave(leave_type, picker)
		# Still ticked while it flies to its picker or fades.
		if drop.state == DropView.State.LEAVING:
			leaving.append(drop)
		if leave_type == DropPackets.LEAVE_PICKED_UP and own:
			Sfx.play(field, "Game/PickUpItem")


## Asks the server for the first drop in the pickup box around the character's feet, at most every
## [constant PICKUP_GAP_MS] and each drop every [constant PICKUP_RETRY_MS] (0x1417FFA30). A drop the character
## has no rights on isn't asked for ([method may_pick_up]); the server checks every request anyway.
func try_pick_up() -> void:
	# Pickups share the client's exclusive gate (drops.md 10): none while a request is pending, and 30 ms since the
	# last request (not since its answer, which the shared gate times from: that would lose every other key repeat).
	if not hud.exclusive_gate.can_send(field.player.stats.hp > 0, 0):
		return
	if field.time_ms - _last_pickup_ms < PICKUP_GAP_MS:
		return
	if MoveAction.get_action(field.player.controller.move_action) == MoveAction.DEAD:
		return
	var feet := Vector2i(int(field.player.controller.x), int(field.player.controller.y))
	var box := Rect2i(feet + PICKUP_BOX.position, PICKUP_BOX.size)
	for drop: DropView in field.drops.values():
		if not is_instance_valid(drop) or not drop.is_pickable() or not box.has_point(drop.get_pick_point()):
			continue
		if field.time_ms - int(_pickup_retry_ms.get(drop.id, field.time_ms)) < 0 or not may_pick_up(drop):
			continue
		_pickup_retry_ms[drop.id] = field.time_ms + PICKUP_RETRY_MS
		_last_pickup_ms = field.time_ms
		hud.exclusive_gate.begin(field.player.stats.hp > 0, 0)
		field.connection.send(DropPackets.drop_pickup(drop.id, feet.x, feet.y))
		return


## Whether the local character (or its pet) may try for [param drop] (drops.md 14, 20c-20e): no pickUpBlock item,
## and an owned drop only when it has no source or the character owns it, a party drop by the party under the loot
## mode the drop fell with ([method DropRights.may_loot]); free drops always pass. Owner types 3-5 are 0-2 for
## explosive drops.
func may_pick_up(drop: DropView) -> bool:
	if drop.meso == 0:
		var item: ItemData = Assets.item(drop.item_id)
		if item != null and int(item.info.get("pickUpBlock", 0)) != 0:
			return false
	var party: Dictionary = _get_party()
	var leader_id: int = int(party.get("leader_id", 0))
	return drop.rights.may_loot(
		drop.own_type % 3,
		drop.source_id,
		drop.owner_id,
		field.get_own_character_id(),
		int(party.get("party_id", 0)),
		leader_id,
		field.remote_characters.has(leader_id),
	)
