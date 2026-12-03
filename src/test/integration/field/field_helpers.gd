## Shared helpers for the field tests (test/integration/field): the maps they use, connecting a
## character without entering a map, attack messages and message filters.
extends RefCounted

const Harness = preload("res://test/fixtures/server_harness.gd")

## Henesys (a town without mobs; 29 seats, the cab NPC 200).
const HENESYS: int = 10001000
## Henesys Market: the Free Market script portal "market00" (to 80002000).
const HENESYS_MARKET: int = 10001040
## Hidden Street/An Empty House: 6 spawn points of mob 9 (142 HP, 15 EXP), forced return Henesys.
const EMPTY_HOUSE: int = 10001002
## Someone Else's House: Mushmom's approach map (the Way to Mushmom), forced return Henesys.
const MUSHMOM_HOUSE: int = 10001005
## East Entrance to Mushroom Town: a town with 6 points of mob 1 (30 HP, 1 EXP, drops 4000000
## every time, no mesos) and 2 seats.
const MUSHROOM_EAST: int = 30
## Snail Hunting Ground I: 40 points of mob 2 (45 HP, 2 EXP); return map Southperry (60).
const SNAIL_GROUND: int = 40
## Line 3 Construction Site B1 <Subway Depot>: a 5940 s time limit, forced return Kerning City.
const SUBWAY_DEPOT: int = 10003102
## Kerning City (the depot's forced return).
const KERNING: int = 10003000
## Ellinia Station: a time-of-day clock.
const ELLINIA_STATION: int = 10002090
## Utah's Pig Farm: field limit 126 (no channel change).
const PIG_FARM: int = 10001082
## Truth Booth: a town whose field limit forbids potions and drops.
const TRUTH_BOOTH: int = 89000000
## The mob templates used: 1 (30 HP), 9 (142 HP, 15 EXP).
const MOB_TUTORIAL: int = 1
const MOB_EMPTY_HOUSE: int = 9
## The item mob 1 always drops.
const TUTORIAL_DROP: int = 4000000

## Ops whose contents follow the wall clock (the time-of-day clock, the daily / weekly quest
## picks), left out of snapshots.
const WALL_CLOCK_OPS: Array[int] = [Packet.CLOCK, Packet.QUEST_EX]


## A character named [param character_name] connected to [param harness]'s channel
## [param channel] (a local session, so an admin) that hasn't entered a map yet.
static func connect_to(
	harness: Harness,
	character_name: String,
	stats: CharacterStats = null,
	equipment: Array[int] = [],
	items: Dictionary[int, int] = { },
	channel: int = 0,
) -> ClientSession:
	if stats == null:
		stats = Harness.make_stats(character_name)
	var game: GameServer = harness.world.channels[channel]
	var session: ClientSession = game.connect_client(stats, equipment, items)
	session.local = true
	session.take_from_server()
	return session


## Sends [param session]'s ENTER_FIELD for [param map_id] and returns the replies of one tick.
static func enter(harness: Harness, session: ClientSession, map_id: int) -> Array[Dictionary]:
	harness.send(session, TransferPackets.enter_field(map_id, { }))
	return harness.step(session)


## Follows a SET_FIELD in [param messages] (if any): enters the map it names.
static func follow(
	harness: Harness,
	session: ClientSession,
	messages: Array[Dictionary],
) -> Array[Dictionary]:
	var moved: Dictionary = Harness.first_op(messages, Packet.SET_FIELD)
	if moved.is_empty():
		return []
	return enter(harness, session, int(moved["map_id"]))


## [param messages] without the ones that follow the wall clock.
static func without_wall_clock(messages: Array[Dictionary]) -> Array[Dictionary]:
	var kept: Array[Dictionary] = []
	for message: Dictionary in messages:
		if int(message.get("op", -1)) not in WALL_CLOCK_OPS:
			kept.append(message)
	return kept


## Stats for a character of [param level] and [param job] with [param meso] mesos.
static func make_stats(
	character_name: String,
	level: int = 1,
	job: int = 0,
	meso: int = 0,
) -> CharacterStats:
	var stats: CharacterStats = Harness.make_stats(character_name, level, job)
	stats.meso = meso
	return stats


## One attack target: mob object [param mob_id] takes [param damages] (one per line).
static func target(mob_id: int, damages: Array, critical: Array = []) -> Dictionary:
	var delays: Array = []
	for index: int in damages.size():
		delays.append(100 * index)
	return { "id": mob_id, "damage": damages, "delays": delays, "critical": critical }


## A basic melee attack on [param targets].
static func melee(targets: Array) -> Dictionary:
	return CombatPackets.attack(Packet.MELEE_ATTACK, 0, 0, targets)


## The mob of [param session]'s field with the lowest object id, or null.
static func first_mob(session: ClientSession) -> ServerMob:
	var ids: Array = session.field.mobs.keys()
	if ids.is_empty():
		return null
	ids.sort()
	return session.field.mobs[ids[0]]


## The mob ids of [param session]'s field, sorted.
static func mob_ids(session: ClientSession) -> Array:
	var ids: Array = session.field.mobs.keys()
	ids.sort()
	return ids


## Kills [param mob] with one melee line of its remaining HP and returns the replies.
static func kill(harness: Harness, session: ClientSession, mob: ServerMob) -> Array[Dictionary]:
	harness.send(session, melee([target(mob.id, [mob.hp])]))
	return harness.step(session)


## Puts [param count] of item [param item_id] in [param session]'s inventory (as a pickup would).
static func give(session: ClientSession, item_id: int, count: int = 1) -> Dictionary:
	var item: ItemData = Assets.item(item_id)
	var slot_max: int = item.get_slot_max() if item != null else ItemData.DEFAULT_SLOT_MAX
	var stats: Dictionary = { }
	if item != null and EquipSlots.get_slot(item_id) != 0:
		stats = EquipSlots.make_stats(item.info)
	return session.character.inventory.add(item_id, count, slot_max, stats)


## The slots of [param tab] in [param session]'s inventory.
static func slots(session: ClientSession, tab: int) -> Dictionary:
	return session.character.inventory.tabs[tab]


## The position of the first life entry of NPC [param npc_id] on [param map_id].
static func npc_position(map_id: int, npc_id: int) -> Vector2i:
	for life: LifeData in Assets.map(map_id).life:
		if life.type == LifeData.Type.NPC and life.template_id == npc_id:
			return Vector2i(life.x, life.cy)
	return Vector2i.ZERO


## A talk request to NPC [param npc_id] of [param map_id], standing on it.
static func talk(map_id: int, npc_id: int) -> Dictionary:
	var at: Vector2i = npc_position(map_id, npc_id)
	return NpcPackets.npc_talk(npc_id, at.x, at.y)


## A transfer through [param portal_name] of [param map_id], standing on it.
static func through_portal(map_id: int, portal_name: String) -> Dictionary:
	var portal: PortalData = Assets.map(map_id).find_portal(portal_name)
	return TransferPackets.transfer_field(portal_name, portal.x, portal.y)
