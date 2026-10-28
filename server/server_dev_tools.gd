## The admin dev tools' server side (the F8 window, [DevToolsClient]): who is an admin, and every dev request,
## refused for anyone else. Admins: an account whose gm column is set (in the database directly, or by /setgm), and
## the in-process server's direct join (the offline debug scene; no account). The switches live on the character
## ([member ServerCharacter.dev]).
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
	return session.local and session.account_id == 0


## Tells [param session] whether it is an admin and its current switches (on field entry and after a change).
static func send_state(session: ClientSession) -> void:
	var admin: bool = is_admin(session)
	session.send_to_client(DevPackets.dev_state(admin, session.character.dev.to_dictionary() if admin else { }))


## A dev request ([constant Packet.DEV]) from [param session]; dropped unless it is an admin.
static func handle(server: GameServer, session: ClientSession, message: Dictionary) -> void:
	if not is_admin(session):
		return
	match str(message.get("action", "")):
		DevPackets.SETTINGS:
			session.character.dev.apply(message.get("settings", { }))
			session.character.stats.overrides = session.character.dev.stat_overrides
			session.character.refresh_stats()
			send_state(session)
		DevPackets.STATS:
			_set_stats(session, message.get("values", { }))
		DevPackets.LOOK:
			_set_look(session, message)
		DevPackets.BUFF:
			var skill: SkillData = Assets.skill(int(message.get("skill_id", 0)))
			var level: int = clampi(int(message.get("level", 1)), 1, skill.get_max_level() if skill != null else 1)
			if skill == null or TemporaryStats.get_skill_values(skill, level).is_empty():
				_notice(session, "That skill gives no buff.")
			else:
				ServerBuffs.set_skill_stats(server, session, skill, level)
		DevPackets.QUEST:
			_set_quest(
				session,
				int(message.get("quest_id", 0)),
				int(message.get("state", 0)),
				str(message.get("value", "")),
			)
		DevPackets.SLOTS:
			_set_slots(session, message)
		DevPackets.PET:
			_set_pet(session, message)
		DevPackets.WARP:
			var map_id: int = int(message.get("map_id", 0))
			if Assets.has_map(map_id):
				server.set_field(session, map_id)
			else:
				_notice(session, "Map %d doesn't exist." % map_id)
		DevPackets.TALK:
			var npc_id: int = int(message.get("npc_id", 0))
			if not ServerNpcs.talk_anywhere(server, session, npc_id):
				_notice(session, "NPC %d has no script, shop or storage, or a talk is already open." % npc_id)
		DevPackets.SPAWN:
			_spawn(session, int(message.get("mob_id", 0)), clampi(int(message.get("count", 1)), 1, MAX_SPAWN))
		DevPackets.ITEM:
			_make_item(
				server,
				session,
				int(message.get("item_id", 0)),
				clampi(int(message.get("count", 1)), 1, MAX_ITEMS),
				bool(message.get("best", false)),
				bool(message.get("drop", false)),
			)
		DevPackets.DRAG:
			_drag(session, message)
		DevPackets.VACUUM:
			if session.field != null:
				session.field.set_vacuum(session if bool(message.get("on", false)) else null)
		DevPackets.VACUUM_AT:
			if session.field != null and session.field.vacuum_session == session:
				session.field.vacuum_to(int(message.get("x", 0)), int(message.get("y", 0)))


## The player pickup: tells the held character's client (same map) where it is held or how it was thrown.
static func _drag(session: ClientSession, message: Dictionary) -> void:
	if session.field == null:
		return
	var target_id: int = int(message.get("character_id", 0))
	for target: ClientSession in session.field.sessions:
		if target.character != null and target.character.id == target_id:
			target.send_to_client(
				DevPackets.dev_hold(
					float(message.get("x", 0)),
					float(message.get("y", 0)),
					float(message.get("vx", 0)),
					float(message.get("vy", 0)),
					bool(message.get("held", false)),
				)
			)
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
		# Faded in like a natural respawn (the user, 2026-10-28).
		var y: int = int(below[1]) if foothold != null else character.y
		field.spawn_mob(mob_id, x, y, foothold, index % 2 == 0, -1, MobPackets.APPEAR_REGEN)


## Makes [param count] of item [param item_id] (equips with their highest stat rolls when [param best]): into the
## inventory, or dropped at the character's feet when [param drop] (or when they don't fit).
static func _make_item(
	server: GameServer,
	session: ClientSession,
	item_id: int,
	count: int,
	best: bool,
	drop: bool,
) -> void:
	var item: ItemData = Assets.item(item_id)
	if item == null:
		_notice(session, "Item %d doesn't exist." % item_id)
		return
	var character: ServerCharacter = session.character
	var equip: bool = EquipSlots.get_slot(item_id) != 0
	# Equips and pets are one per slot; the rest go in stacks.
	var pieces: int = count if equip or Pets.is_pet(item_id) else 1
	var per_piece: int = 1 if pieces > 1 else count
	for index: int in pieces:
		var stats: Dictionary = (
			EquipSlots.make_stats(item.info, server.random if not best else null, best) if equip else { }
		)
		if not drop:
			var changed: Dictionary = character.inventory.add(item_id, per_piece, item.get_slot_max(), stats)
			if not changed.is_empty():
				session.send_to_client(InventoryPackets.inventory_operation(ItemData.get_tab(item_id), changed))
				continue
		if session.field != null:
			session.field.drop_from_character(character, item_id, per_piece, 0, character.x, character.y, stats)


## The base stats that may be set, with their limits.
const STAT_LIMITS: Dictionary = {
	"job": [0, 999],
	"strength": [0, 32767],
	"dexterity": [0, 32767],
	"intelligence": [0, 32767],
	"luck": [0, 32767],
	"ap": [0, 32767],
	"sp": [0, 32767],
	"level": [1, 200],
	"hp": [0, 500000],
	"mp": [0, 500000],
	"max_hp": [1, 500000],
	"max_mp": [0, 500000],
	"fame": [-30000, 30000],
}


## Sets the base stats in [param values] (within [constant STAT_LIMITS]; "sp" is the current job's book) and sends
## them. The job comes first, so "sp" goes to the new job's book.
static func _set_stats(session: ClientSession, values: Dictionary) -> void:
	var stats: CharacterStats = session.character.stats
	var changed: Array[String] = []
	for key: String in STAT_LIMITS:
		if not values.has(key):
			continue
		var value: int = clampi(int(values[key]), int(STAT_LIMITS[key][0]), int(STAT_LIMITS[key][1]))
		if key == "sp":
			stats.sp[stats.job] = value
		elif key == "job":
			if not CharacterStats.JOB_NAMES.has(value):
				continue
			stats.job = value
		else:
			stats.set(key, value)
		changed.append(key)
	session.character.refresh_stats()
	for key: String in ["hp", "mp"]:
		if key not in changed:
			changed.append(key)
	session.send_to_client(CharacterPackets.stat_changed(session.character.get_stat_values(changed)))


## Sets the skin, face and hair (only the ones given and converted).
static func _set_look(session: ClientSession, message: Dictionary) -> void:
	var look: Dictionary = session.character.appearance.duplicate()
	for key: String in ["skin", "face", "hair"]:
		if message.has(key) and int(message[key]) >= 0:
			look[key] = int(message[key])
	ServerBeauty.set_appearance(session, look)


## Puts quest [param quest_id] in [param state] (QuestRecords.State) with progress [param value] and sends it.
static func _set_quest(session: ClientSession, quest_id: int, state: int, value: String) -> void:
	if Assets.quest(quest_id) == null:
		_notice(session, "Quest %d doesn't exist." % quest_id)
		return
	state = clampi(state, QuestRecords.State.NOT_STARTED, QuestRecords.State.COMPLETED)
	# Not started takes a set value to drop a completion too; completed keeps when (Unix seconds).
	var record: Variant = 1
	if state == QuestRecords.State.STARTED:
		record = value
	elif state == QuestRecords.State.COMPLETED:
		record = int(Time.get_unix_time_from_system())
	session.character.quests.apply(quest_id, state as QuestRecords.State, record)
	session.send_to_client(QuestPackets.quest_record(quest_id, state, record))


## Sets the inventory tabs' slot counts ("slots": tab → count) and the storage's ("storage").
static func _set_slots(session: ClientSession, message: Dictionary) -> void:
	var inventory: Inventory = session.character.inventory
	var slots: Dictionary = message.get("slots", { })
	for tab: Variant in slots:
		if int(tab) in ItemData.Tab.values():
			inventory.slot_counts[int(tab)] = clampi(int(slots[tab]), 1, Inventory.MAX_SLOTS)
	session.send_to_client(InventoryPackets.inventory_slots(inventory.slot_counts))
	if message.has("storage"):
		session.character.storage["slots"] = clampi(int(message["storage"]), 1, Inventory.MAX_SLOTS)


## Sets the summoned pet's name, level, closeness and fullness.
static func _set_pet(session: ClientSession, message: Dictionary) -> void:
	var pet: Dictionary = ServerPets.get_pet(session.character)
	if pet.is_empty():
		_notice(session, "No pet is out.")
		return
	if message.has("name") and not str(message["name"]).strip_edges().is_empty():
		pet["name"] = str(message["name"]).strip_edges().left(12)
	for key: String in ["level", "closeness", "fullness"]:
		if message.has(key):
			pet[key] = maxi(int(message[key]), 0 if key != "level" else 1)
	pet["fullness"] = mini(int(pet.get("fullness", 0)), ServerPets.MAX_FULLNESS)
	ServerPets.send_pet_item(session)


static func _notice(session: ClientSession, text: String) -> void:
	session.send_to_client(CharacterPackets.notice(text))
