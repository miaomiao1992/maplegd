## The admin dev tools' server side (the F8 window, [DevToolsClient]): who is an admin, and every dev request,
## refused for anyone else. Admins: an account with the GM flag (account data "gm", set by /setgm), an account named
## in server_rules.cfg ([member ServerRules.admin_accounts]), and the in-process server's direct join (the offline
## debug scene; no account). The switches live on the character ([member ServerCharacter.dev]).
class_name ServerDevTools
extends RefCounted

const MAX_SPAWN: int = 100
const MAX_ITEMS: int = 9999
## Spawned mobs spread this far apart around the character.
const SPAWN_SPREAD: int = 8


## Whether [param session] may use the dev tools.
static func is_admin(session: ClientSession) -> bool:
	if session == null or session.character == null:
		return false
	if bool(session.account_data.get("gm", false)):
		return true
	if not session.account_name.is_empty() and session.account_name.to_lower() in ServerRules.admin_accounts:
		return true
	return session.local and session.account_id == 0


## Tells [param session] whether it is an admin and its current switches (on field entry and after a change).
static func send_state(session: ClientSession) -> void:
	var admin: bool = is_admin(session)
	session.send_to_client(Packet.dev_state(admin, session.character.dev.to_dictionary() if admin else {}))


## A dev request ([constant Packet.DEV]) from [param session]; dropped unless it is an admin.
static func handle(server: GameServer, session: ClientSession, message: Dictionary) -> void:
	if not is_admin(session):
		return
	match str(message.get("action", "")):
		Packet.DEV_SETTINGS:
			session.character.dev.apply(message.get("settings", {}))
			send_state(session)
		Packet.DEV_WARP:
			var map_id: int = int(message.get("map_id", 0))
			if Assets.has_map(map_id):
				server.set_field(session, map_id)
			else:
				_notice(session, "Map %d doesn't exist." % map_id)
		Packet.DEV_TALK:
			var npc_id: int = int(message.get("npc_id", 0))
			if not ServerNpcs.talk_anywhere(server, session, npc_id):
				_notice(session, "NPC %d has no script, shop or storage, or a talk is already open." % npc_id)
		Packet.DEV_SPAWN:
			_spawn(session, int(message.get("mob_id", 0)), clampi(int(message.get("count", 1)), 1, MAX_SPAWN))
		Packet.DEV_ITEM:
			_make_item(server, session, int(message.get("item_id", 0)),
					clampi(int(message.get("count", 1)), 1, MAX_ITEMS), bool(message.get("best", false)),
					bool(message.get("drop", false)))
		Packet.DEV_DRAG:
			_drag(session, message)
		Packet.DEV_VACUUM:
			if session.field != null:
				session.field.set_vacuum(session if bool(message.get("on", false)) else null)
		Packet.DEV_VACUUM_AT:
			if session.field != null and session.field.vacuum_session == session:
				session.field.vacuum_to(int(message.get("x", 0)), int(message.get("y", 0)))


## The player pickup: tells the held character's client (same map) where it is held or how it was thrown.
static func _drag(session: ClientSession, message: Dictionary) -> void:
	if session.field == null:
		return
	var target_id: int = int(message.get("character_id", 0))
	for target: ClientSession in session.field.sessions:
		if target.character != null and target.character.id == target_id:
			target.send_to_client(Packet.dev_hold(float(message.get("x", 0)), float(message.get("y", 0)),
					float(message.get("vx", 0)), float(message.get("vy", 0)), bool(message.get("held", false))))
			return


## Spawns [param count] of mob [param mob_id] around the character, on the foothold below it.
static func _spawn(session: ClientSession, mob_id: int, count: int) -> void:
	var field: ServerField = session.field
	if field == null or Assets.mob(mob_id) == null:
		_notice(session, "Mob %d doesn't exist." % mob_id)
		return
	var character: ServerCharacter = session.character
	for index: int in count:
		@warning_ignore("integer_division")
		var x: int = character.x + SPAWN_SPREAD * ((index + 1) / 2) * (1 if index % 2 == 1 else -1)
		var below: Array = field.space.find_foothold_below(x, character.y - 10)
		var foothold: Foothold = below[0]
		field.spawn_mob(mob_id, x, int(below[1]) if foothold != null else character.y, foothold, index % 2 == 0, -1)


## Makes [param count] of item [param item_id] (equips with their highest stat rolls when [param best]): into the
## inventory, or dropped at the character's feet when [param drop] (or when they don't fit).
static func _make_item(server: GameServer, session: ClientSession, item_id: int, count: int, best: bool,
		drop: bool) -> void:
	var item: ItemData = Assets.item(item_id)
	if item == null:
		_notice(session, "Item %d doesn't exist." % item_id)
		return
	var character: ServerCharacter = session.character
	var equip: bool = EquipSlots.get_slot(item_id) != 0
	# Equips and pets are one per slot; the rest go in stacks.
	var pieces: int = count if equip or ServerPets.is_pet(item_id) else 1
	var per_piece: int = 1 if pieces > 1 else count
	for index: int in pieces:
		var stats: Dictionary = EquipSlots.make_stats(item.info, server.random if not best else null, best) \
				if equip else {}
		if not drop:
			var changed: Dictionary = character.inventory.add(item_id, per_piece, item.get_slot_max(), stats)
			if not changed.is_empty():
				session.send_to_client(Packet.inventory_operation(ItemData.get_tab(item_id), changed))
				continue
		if session.field != null:
			session.field._drop_from_character(character, item_id, per_piece, 0, character.x, character.y, stats)


static func _notice(session: ClientSession, text: String) -> void:
	session.send_to_client(Packet.notice(text))
