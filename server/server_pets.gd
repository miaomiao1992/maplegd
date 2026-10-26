## Pets on the server (decomp/spec/pets.md): a pet is a Cash-tab item whose entry carries its own record
## ([method make_pet]); one can be out at a time ([member ServerCharacter.pet_slot]). The server summons and puts it
## away, relays its movement, rolls command and food results (closeness, fullness, level), makes it hungry over
## time, validates its pickups and keeps the Item Pouch toggle. The pet's position is the owner client's.
##
## Hunger, closeness and the level table aren't in the client (pets.md "Not settled"); these are the classic v83
## server's rules (Cosmic): fullness drops by the pet's info "hungry" every [constant HUNGER_MS], and at
## [constant HUNGRY_FULLNESS] or less the pet goes home hungry with [constant HOME_FULLNESS]; a command succeeds on
## its "prob" percent and adds its "inc" closeness; food raises fullness by its "incRepleteness" and closeness by
## "incTameness" when the pet isn't full, else takes [constant FULL_FOOD_LOSS] closeness.
class_name ServerPets
extends RefCounted

## Client → server actions ([constant Packet.PET]).
enum Action {
	SUMMON = 0,
	MOVE = 1,
	COMMAND = 2,
	FEED = 3,
	PICKUP = 4,
	POUCH = 5,
	POTION = 6,
	NAME = 7,
	SKILL = 8,
	REVIVE = 9,
}

## Server → client events ([constant Packet.PET_EVENT]).
enum Event {
	SHOWN = 0,
	HIDDEN = 1,
	MOVED = 2,
	REACTION = 3,
	LEVEL_UP = 4,
	CLOSENESS = 5,
	POUCH = 6,
	NAME = 7,
	EQUIP = 8,
	NO_FOOD_PET = 9,
	SKILL_ADDED = 10,
	NO_SKILL_PET = 11,
	BAD_NAME = 12,
}

## Hidden reasons (pets.md "Summoning" 4).
enum Hidden {
	SILENT = 0,
	HUNGER = 1,
	DOLL = 2,
	MAP = 3,
	FOLLOWING = 4,
	REMOVED = 5,
}

## Reaction kinds (pets.md "Speech and actions" 3).
enum Reaction {
	COMMAND = 0,
	FOOD = 1,
}

const FIRST_PET: int = 5000000
const LAST_PET: int = 5000099
const FOOD_FIRST: int = 2120000
const FOOD_LAST: int = 2129999
## Premium Pet Food (cash; its spec: +100 fullness, +100 closeness; pets.md 2a0): the first pet, no pet list.
const PREMIUM_FOOD: int = 5249000
const MAX_NAME_LENGTH: int = 12
const MAX_LEVEL: int = 30
const MAX_CLOSENESS: int = 30000
const MAX_FULLNESS: int = 100
## The closeness each level starts at (index = level − 1; v83 / Cosmic ExpTable).
const CLOSENESS_TABLE: Array[int] = [
	0,
	1,
	3,
	6,
	14,
	31,
	60,
	108,
	181,
	287,
	434,
	632,
	891,
	1224,
	1642,
	2161,
	2793,
	3557,
	4467,
	5542,
	6801,
	8263,
	9950,
	11882,
	14084,
	16578,
	19391,
	22547,
	26074,
	30000,
]
const HUNGER_MS: int = 60000
const HUNGRY_FULLNESS: int = 5
const HOME_FULLNESS: int = 15
const FULL_FOOD_LOSS: int = 1
const DAY_MS: int = 86400000
## The pet skill flags (pets.md "The pet skill flags").
const SKILL_PICKUP_ITEM: int = 0x1
const SKILL_LONG_RANGE: int = 0x2
const SKILL_DROP_SWEEP: int = 0x4
const SKILL_CONSUME_HP: int = 0x20
const SKILL_CONSUME_MP: int = 0x40
## The loot box around the pet (pets.md "Formulas"), with some slack for the owner client's timing.
const LOOT_HALF_WIDTH: int = 125
const LONG_LOOT_HALF_WIDTH: int = 275
const LOOT_ABOVE: int = 50
const LOOT_BELOW: int = 10
const LOOT_SLACK: int = 60
## The Pet Name Tag and Water of Life (pets.md "Commands and food" 2c, "Summoning" 5).
const NAME_TAG: int = 5170000
const WATER_OF_LIFE: int = 5180000
## The pet that can't take skill items (pets.md 2b) and the auto-move item the expanded one needs first.
const NO_SKILL_PET: int = 5000011
const AUTO_MOVE_ITEM: int = 5190002
const EXPANDED_AUTO_MOVE_ITEM: int = 5190003
## A skill item's info key → the flag it adds.
const SKILL_KEYS: Dictionary[String, int] = {
	"pickupItem": SKILL_PICKUP_ITEM,
	"longRange": SKILL_LONG_RANGE,
	"dropSweep": SKILL_DROP_SWEEP,
	"consumeHP": SKILL_CONSUME_HP,
	"consumeMP": SKILL_CONSUME_MP,
}
## Field limit bit 15: no pets (field.md "Field limits").
const NO_PETS_LIMIT: int = 0x8000
## The commands need the pet to have stood this long (client side) and the server answers one at a time.
const COMMAND_GAP_MS: int = 500


static func is_pet(item_id: int) -> bool:
	return item_id >= FIRST_PET and item_id <= LAST_PET


static func is_food(item_id: int) -> bool:
	return (item_id >= FOOD_FIRST and item_id <= FOOD_LAST) or item_id == PREMIUM_FOOD


## A new pet's record for pet item [param item_id] (pets.md "The pet item"): the kind's name, level 1, closeness 0,
## full, alive for its info "life" days from [param now_unix_ms] (0: forever), its own skill flags (info
## "pickupItem" → 0x1, "sweepForDrop" → 0x4), a random serial and not yet summoned.
static func make_pet(item_id: int, now_unix_ms: int = -1) -> Dictionary:
	var data: PetData = Assets.pet(item_id)
	var info: Dictionary = data.info if data != null else { }
	if now_unix_ms < 0:
		now_unix_ms = int(Time.get_unix_time_from_system() * 1000.0)
	var days: int = int(info.get("life", 0))
	var skill: int = (SKILL_PICKUP_ITEM if int(info.get("pickupItem", 0)) != 0 else 0) | (
		SKILL_DROP_SWEEP if int(info.get("sweepForDrop", 0)) != 0 else 0
	)
	return {
		"name": data.pet_name if data != null else "",
		"level": 1,
		"closeness": 0,
		"fullness": MAX_FULLNESS,
		"expire": now_unix_ms + days * DAY_MS if days > 0 else 0,
		"skill": skill,
		"serial": randi() << 31 | randi(),
		"summoned": false,
	}


## Whether the pet record [param pet] is a doll (its life ran out) at [param now_unix_ms].
static func is_dead(pet: Dictionary, now_unix_ms: int = -1) -> bool:
	if now_unix_ms < 0:
		now_unix_ms = int(Time.get_unix_time_from_system() * 1000.0)
	var expire: int = int(pet.get("expire", 0))
	return expire > 0 and now_unix_ms >= expire


## The level of a pet with [param closeness].
static func get_level(closeness: int) -> int:
	var level: int = 1
	while level < MAX_LEVEL and closeness >= CLOSENESS_TABLE[level]:
		level += 1
	return level


## The summoned pet's record of [param character] (empty when none is out).
static func get_pet(character: ServerCharacter) -> Dictionary:
	if character.pet_slot == 0:
		return { }
	var entry: Array = character.inventory.tabs[ItemData.Tab.CASH].get(character.pet_slot, [])
	return entry[2] if entry.size() > 2 and is_pet(int(entry[0])) else { }


## The summoned pet's item id (0 for none).
static func get_pet_id(character: ServerCharacter) -> int:
	if character.pet_slot == 0:
		return 0
	var entry: Array = character.inventory.tabs[ItemData.Tab.CASH].get(character.pet_slot, [])
	return int(entry[0]) if not entry.is_empty() else 0


## What the others see of [param character]'s pet (pets.md "The summoned pet"): empty without one.
static func get_remote_info(character: ServerCharacter) -> Dictionary:
	var pet: Dictionary = get_pet(character)
	if pet.is_empty():
		return { }
	var worn: Array = character.inventory.tabs[ItemData.Tab.DECO].get(-get_equip_position(), [])
	return {
		"item_id": get_pet_id(character),
		"name": str(pet.get("name", "")),
		"serial": int(pet.get("serial", 0)),
		"x": character.pet_x,
		"y": character.pet_y,
		"action": character.pet_action,
		"foothold": character.pet_foothold,
		"equip": int(worn[0]) if not worn.is_empty() else 0,
	}


## The summoned pet for the Character Info window's pet panel: kind, name, level, closeness, fullness and equip
## (empty without one).
static func get_info(character: ServerCharacter) -> Dictionary:
	var pet: Dictionary = get_pet(character)
	if pet.is_empty():
		return { }
	var worn: Array = character.inventory.tabs[ItemData.Tab.DECO].get(-get_equip_position(), [])
	return {
		"item_id": get_pet_id(character),
		"name": str(pet.get("name", "")),
		"level": int(pet.get("level", 1)),
		"closeness": int(pet.get("closeness", 0)),
		"fullness": int(pet.get("fullness", 0)),
		"equip": int(worn[0]) if not worn.is_empty() else 0,
	}


## The pet-wear slot's position in the Deco tab (pets.md 2a; items.md: cash slot 14).
static func get_equip_position() -> int:
	return EquipSlots.CASH_OFFSET + EquipSlots.PET_EQUIP


static func handle(server: GameServer, session: ClientSession, message: Dictionary) -> void:
	match int(message.get("action", -1)):
		Action.SUMMON:
			_toggle(server, session, int(message.get("slot", 0)))
		Action.MOVE:
			_move(session, message)
		Action.COMMAND:
			_command(server, session, message)
		Action.FEED:
			_feed(server, session, int(message.get("slot", 0)), int(message.get("item_id", 0)))
		Action.PICKUP:
			if session.field != null:
				_pickup(server, session, message)
		Action.POUCH:
			session.character.item_pouch = bool(message.get("on", true))
			session.send_to_client(
				Packet.pet_event(
					Event.POUCH,
					{ "on": session.character.item_pouch, "sync": bool(message.get("sync", false)) },
				)
			)
		Action.NAME:
			_rename(server, session, int(message.get("slot", 0)), str(message.get("name", "")))
		Action.SKILL:
			_add_skill(server, session, int(message.get("slot", 0)))
		Action.REVIVE:
			var entry: Array = session.character.inventory.tabs[ItemData.Tab.CASH].get(int(message.get("slot", 0)), [])
			if not entry.is_empty() and int(entry[0]) == WATER_OF_LIFE:
				var script := WaterOfLifeScript.new()
				script.slot = int(message["slot"])
				ServerNpcs.run_script(server, session, script, WaterOfLifeScript.NPC)
			else:
				session.send_to_client(Packet.stat_changed({ }, true))


## Summons the pet in Cash slot [param slot], or puts it away when it's the one out (pets.md "Summoning" 3-4).
## Refused: a dead pet (a doll), on maps that forbid pets; another pet out goes away first.
static func _toggle(server: GameServer, session: ClientSession, slot: int) -> void:
	var character: ServerCharacter = session.character
	var entry: Array = character.inventory.tabs[ItemData.Tab.CASH].get(slot, [])
	if entry.is_empty() or not is_pet(int(entry[0])):
		session.send_to_client(Packet.stat_changed({ }, true))
		return
	if slot == character.pet_slot:
		put_away(session, Hidden.SILENT)
		session.send_to_client(Packet.stat_changed({ }, true))
		return
	if entry.size() < 3:
		entry.append(make_pet(int(entry[0])))
	var pet: Dictionary = entry[2]
	var info: MapInfoData = session.field.data.info if session.field != null else null
	var reason: int = -1
	if is_dead(pet):
		reason = Hidden.DOLL
	elif info != null and info.field_limit & NO_PETS_LIMIT:
		reason = Hidden.MAP
	if reason >= 0:
		session.send_to_client(
			Packet.pet_event(Event.HIDDEN, { "character_id": character.id, "reason": reason, "slot": slot })
		)
		session.send_to_client(Packet.stat_changed({ }, true))
		return
	if character.pet_slot != 0:
		put_away(session, Hidden.SILENT)
	character.pet_slot = slot
	character.pet_x = character.x
	character.pet_y = character.y
	character.pet_foothold = character.foothold
	character.pet_action = 0
	character.next_hunger_ms = server.now_ms + HUNGER_MS
	var first: bool = not bool(pet.get("summoned", false))
	pet["summoned"] = true
	var shown: Dictionary = get_remote_info(character)
	shown.merge({ "character_id": character.id, "slot": slot, "first": first, "pet": pet.duplicate() })
	session.send_to_client(Packet.pet_event(Event.SHOWN, shown))
	if session.field != null:
		var others: Dictionary = get_remote_info(character)
		others["character_id"] = character.id
		session.field.broadcast_others(session, Packet.pet_event(Event.SHOWN, others))
	session.send_to_client(Packet.stat_changed({ }, true))
	# The first summon of a new pet (closeness 0, a pet that can be revived) gets Cloy's intro.
	var data: PetData = Assets.pet(int(entry[0]))
	if (
		first and int(pet.get("closeness", 0)) == 0
		and (data == null or int(data.info.get("noRevive", 0)) == 0) and character.conversation == null
	):
		ServerNpcs.run_script(server, session, PetAdoptionScript.new(), PetAdoptionScript.NPC)


## Puts [param session]'s pet away (everyone sees it go) with [param reason]; [param expired]: its life ran out while it
## was out (the owner sees SP 432).
static func put_away(session: ClientSession, reason: int, expired: bool = false) -> void:
	var character: ServerCharacter = session.character
	if character.pet_slot == 0:
		return
	var hidden: Dictionary = {
		"character_id": character.id,
		"reason": reason,
		"slot": character.pet_slot,
		"expired": expired,
	}
	character.pet_slot = 0
	session.send_to_client(Packet.pet_event(Event.HIDDEN, hidden))
	if session.field != null:
		session.field.broadcast_others(session, Packet.pet_event(Event.HIDDEN, hidden))


## The pet's movement path (its last element is where it is now), relayed to the others in the map.
static func _move(session: ClientSession, message: Dictionary) -> void:
	var character: ServerCharacter = session.character
	var path: Array = message.get("path", [])
	if character.pet_slot == 0 or path.is_empty():
		return
	var last: MovePath.Element = MovePath.Element.from_array(path[-1])
	character.pet_x = last.x
	character.pet_y = last.y
	character.pet_action = last.action
	character.pet_foothold = last.foothold
	if session.field != null:
		session.field.broadcast_others(
			session,
			Packet.pet_event(Event.MOVED, { "character_id": character.id, "path": path }),
		)


## A command (pets.md "Commands and food" 1): entry [param message]["index"] of the pet's interactions, whose level
## range must hold the pet's level; it succeeds on its "prob" percent and then adds its "inc" closeness. Everyone
## sees the reaction (the entry's success / fail action and a random line).
static func _command(server: GameServer, session: ClientSession, message: Dictionary) -> void:
	var character: ServerCharacter = session.character
	var pet: Dictionary = get_pet(character)
	var data: PetData = Assets.pet(get_pet_id(character))
	var index: int = int(message.get("index", -1))
	if (
		pet.is_empty() or data == null or index < 0 or index >= data.interactions.size()
		or server.now_ms - character.last_pet_command_ms < COMMAND_GAP_MS
	):
		return
	var entry: Dictionary = data.interactions[index]
	var level: int = int(pet.get("level", 1))
	if level < int(entry.get("l0", 0)) or level > int(entry.get("l1", 0)):
		return
	character.last_pet_command_ms = server.now_ms
	# A prob-percent roll: 0 never succeeds, 100 always.
	var success: bool = server.random.randi_range(1, 100) <= int(entry.get("prob", 0))
	_react(server, session, Reaction.COMMAND, index, success, entry, bool(message.get("named", false)))
	if success:
		add_closeness(server, session, int(entry.get("inc", 0)))


## A pet food in Use slot [param slot] (pets.md "Commands and food" 2): the food must list the pet (its spec's
## numbered pet ids) and is used up. A hungry pet eats (fullness + "incRepleteness", closeness + "incTameness"); a
## full one refuses and loses closeness. Everyone sees the reaction.
static func _feed(server: GameServer, session: ClientSession, slot: int, item_id: int) -> void:
	var character: ServerCharacter = session.character
	var pet: Dictionary = get_pet(character)
	var pet_id: int = get_pet_id(character)
	var food: ItemData = Assets.item(item_id)
	# Premium Pet Food is a Cash item; the others are Use items.
	var food_tab: int = ItemData.get_tab(item_id)
	var slots: Dictionary = character.inventory.tabs[food_tab]
	if pet.is_empty() or food == null or not is_food(item_id) or int(slots.get(slot, [0])[0]) != item_id:
		session.send_to_client(Packet.stat_changed({ }, true))
		return
	if not food_fits(food, pet_id):
		session.send_to_client(Packet.pet_event(Event.NO_FOOD_PET, { }))
		session.send_to_client(Packet.stat_changed({ }, true))
		return
	character.inventory.take(food_tab, slot, 1)
	session.send_to_client(Packet.inventory_operation(food_tab, { slot: slots.get(slot, [item_id, 0]) }))
	session.send_to_client(Packet.stat_changed({ }, true))
	var data: PetData = Assets.pet(pet_id)
	# Premium Pet Food feeds a pet at up to full (pets.md 2a0); the others need it below full.
	var success: bool = int(pet.get("fullness", 0)) < MAX_FULLNESS or item_id == PREMIUM_FOOD
	if success:
		pet["fullness"] = mini(int(pet["fullness"]) + int(food.spec.get("incRepleteness", 0)), MAX_FULLNESS)
	var entry: Dictionary = PetData.get_for_level(data.foods, int(pet.get("level", 1))) if data != null else { }
	_react(server, session, Reaction.FOOD, item_id, success, entry, false)
	add_closeness(server, session, int(food.spec.get("incTameness", 0)) if success else -FULL_FOOD_LOSS)
	_send_pet_item(session)


## Whether pet food [param food] lists pet [param pet_id] (its spec's "0", "1", … ids; a food listing none feeds any).
static func food_fits(food: ItemData, pet_id: int) -> bool:
	var listed: bool = false
	for key: Variant in food.spec:
		if str(key).is_valid_int():
			listed = true
			if int(food.spec[key]) == pet_id:
				return true
	return not listed


## Sends the reaction to everyone in the map: a random reaction of the entry's success / fail list and a random
## line of it, by index, so every client shows the same.
static func _react(
	server: GameServer,
	session: ClientSession,
	kind: int,
	index: int,
	success: bool,
	entry: Dictionary,
	named: bool,
) -> void:
	var reactions: Array = entry.get("success" if success else "fail", [])
	var reaction: int = server.random.randi_range(0, reactions.size() - 1) if not reactions.is_empty() else -1
	var lines: PackedStringArray = (
		(reactions[reaction] as Dictionary).get("lines", PackedStringArray()) if reaction >= 0 else PackedStringArray()
	)
	var line: int = server.random.randi_range(0, lines.size() - 1) if not lines.is_empty() else -1
	var event: Dictionary = {
		"character_id": session.character.id,
		"kind": kind,
		"index": index,
		"success": success,
		"reaction": reaction,
		"line": line,
		"named": named,
		"level": int(get_pet(session.character).get("level", 1)),
	}
	if session.field != null:
		session.field.broadcast(Packet.pet_event(Event.REACTION, event))
	else:
		session.send_to_client(Packet.pet_event(Event.REACTION, event))


## Changes the summoned pet's closeness by [param amount] (0 to [constant MAX_CLOSENESS]): the owner sees the
## change (SP 427 / 428), and a level gained plays the level-up effect for everyone.
static func add_closeness(server: GameServer, session: ClientSession, amount: int) -> void:
	var pet: Dictionary = get_pet(session.character)
	if pet.is_empty() or amount == 0:
		return
	var before: int = int(pet.get("closeness", 0))
	var after: int = clampi(before + amount, 0, MAX_CLOSENESS)
	if after == before:
		return
	pet["closeness"] = after
	var level: int = get_level(after)
	var gained: bool = level > int(pet.get("level", 1))
	pet["level"] = level
	session.send_to_client(Packet.pet_event(Event.CLOSENESS, { "amount": after - before }))
	if gained and session.field != null:
		session.field.broadcast(Packet.pet_event(Event.LEVEL_UP, { "character_id": session.character.id }))
	_send_pet_item(session)
	server.save_character(session)


## Resends the summoned pet's Cash slot (its record changed).
static func _send_pet_item(session: ClientSession) -> void:
	var character: ServerCharacter = session.character
	if character.pet_slot == 0:
		return
	session.send_to_client(
		Packet.inventory_operation(
			ItemData.Tab.CASH,
			{ character.pet_slot: character.inventory.tabs[ItemData.Tab.CASH].get(character.pet_slot, [0, 0]) },
		)
	)


## The pet's pickup (pets.md "Pickup"): the client asks for a drop near its pet. It must be a mob's or reactor's
## drop the owner may take, within the loot box around the pet; items need the pet's item pickup flag and the Item
## Pouch on. It goes to the owner and flies to the pet.
static func _pickup(server: GameServer, session: ClientSession, message: Dictionary) -> void:
	var character: ServerCharacter = session.character
	var pet: Dictionary = get_pet(character)
	var field: ServerField = session.field
	var drop: ServerDrop = field.drops.get(int(message.get("id", 0)))
	if pet.is_empty() or drop == null or drop.source_id == 0 or not character.item_pouch:
		return
	var skill: int = int(pet.get("skill", 0))
	if drop.meso == 0 and not skill & SKILL_PICKUP_ITEM:
		return
	var half: int = (LONG_LOOT_HALF_WIDTH if skill & SKILL_LONG_RANGE else LOOT_HALF_WIDTH) + LOOT_SLACK
	var dx: int = drop.x - character.pet_x
	var dy: int = drop.y - character.pet_y
	if absi(dx) > half or dy < -LOOT_ABOVE - LOOT_SLACK or dy > LOOT_BELOW + LOOT_SLACK:
		return
	field.pick_up_for(session, drop, true)
	server.save_character(session)


## The Pet Name Tag in Cash slot [param slot] on the summoned pet (pets.md 2c): a name of 1 to
## [constant MAX_NAME_LENGTH] typable characters with at most one space; the tag is used up and everyone sees the
## new name. A bad name answers [constant Event.BAD_NAME] (SP 1118).
static func _rename(server: GameServer, session: ClientSession, slot: int, new_name: String) -> void:
	var character: ServerCharacter = session.character
	var pet: Dictionary = get_pet(character)
	var entry: Array = character.inventory.tabs[ItemData.Tab.CASH].get(slot, [])
	session.send_to_client(Packet.stat_changed({ }, true))
	if pet.is_empty() or entry.is_empty() or int(entry[0]) != NAME_TAG:
		return
	var trimmed: String = new_name.strip_edges()
	if not is_valid_name(trimmed):
		session.send_to_client(Packet.pet_event(Event.BAD_NAME, { }))
		return
	character.inventory.take(ItemData.Tab.CASH, slot, 1)
	session.send_to_client(
		Packet.inventory_operation(
			ItemData.Tab.CASH,
			{ slot: character.inventory.tabs[ItemData.Tab.CASH].get(slot, [NAME_TAG, 0]) },
		)
	)
	pet["name"] = trimmed
	_send_pet_item(session)
	var event: Dictionary = { "character_id": character.id, "name": trimmed }
	if session.field != null:
		session.field.broadcast(Packet.pet_event(Event.NAME, event))
	server.save_character(session)


## Whether [param pet_name] can name a pet (SP 1120: one space at most).
static func is_valid_name(pet_name: String) -> bool:
	return (
		not pet_name.is_empty() and pet_name.length() <= MAX_NAME_LENGTH
		and TextFilter.is_all_typable(pet_name) and pet_name.count(" ") <= 1
	)


## A pet skill item in Cash slot [param slot] on the summoned pet (pets.md 2b): it adds its info's flag (SP 2530-2534);
## refused (SP 2515) without a pet, on [constant NO_SKILL_PET], when the pet has the flag already, or for the
## expanded auto-move without the auto-move first.
static func _add_skill(server: GameServer, session: ClientSession, slot: int) -> void:
	var character: ServerCharacter = session.character
	var pet: Dictionary = get_pet(character)
	var entry: Array = character.inventory.tabs[ItemData.Tab.CASH].get(slot, [])
	session.send_to_client(Packet.stat_changed({ }, true))
	if entry.is_empty():
		return
	var item_id: int = int(entry[0])
	var flag: int = get_skill_flag(Assets.item(item_id))
	var skill: int = int(pet.get("skill", 0))
	if (
		pet.is_empty() or flag == 0 or get_pet_id(character) == NO_SKILL_PET or skill & flag
		or (item_id == EXPANDED_AUTO_MOVE_ITEM and not skill & SKILL_DROP_SWEEP)
	):
		session.send_to_client(Packet.pet_event(Event.NO_SKILL_PET, { }))
		return
	character.inventory.take(ItemData.Tab.CASH, slot, 1)
	session.send_to_client(
		Packet.inventory_operation(
			ItemData.Tab.CASH,
			{ slot: character.inventory.tabs[ItemData.Tab.CASH].get(slot, [item_id, 0]) },
		)
	)
	pet["skill"] = skill | flag
	_send_pet_item(session)
	session.send_to_client(
		Packet.pet_event(Event.SKILL_ADDED, { "item_id": item_id, "name": str(pet.get("name", "")) })
	)
	server.save_character(session)


## The pet skill flag a skill item adds (its info key, [constant SKILL_KEYS]); 0 for other items.
static func get_skill_flag(item: ItemData) -> int:
	if item == null:
		return 0
	for key: String in SKILL_KEYS:
		if int(item.info.get(key, 0)) != 0:
			return SKILL_KEYS[key]
	return 0


## Every pet's hunger (pets.md "Not settled"; see the class notes), once per server tick.
static func tick(server: GameServer, session: ClientSession) -> void:
	var character: ServerCharacter = session.character
	if character == null or character.pet_slot == 0 or server.now_ms < character.next_hunger_ms:
		return
	character.next_hunger_ms = server.now_ms + HUNGER_MS
	var pet: Dictionary = get_pet(character)
	if pet.is_empty():
		return
	# Its life ran out: it turns back into a doll.
	if is_dead(pet):
		put_away(session, Hidden.DOLL, true)
		return
	# An admin's frozen fullness: no hunger tick.
	if character.dev.freeze_pet:
		return
	var data: PetData = Assets.pet(get_pet_id(character))
	var hunger: int = maxi(int(data.info.get("hungry", 1)) if data != null else 1, 1)
	var fullness: int = int(pet.get("fullness", MAX_FULLNESS)) - hunger
	if fullness <= HUNGRY_FULLNESS:
		pet["fullness"] = HOME_FULLNESS
		_send_pet_item(session)
		put_away(session, Hidden.HUNGER)
	else:
		pet["fullness"] = fullness
		_send_pet_item(session)
