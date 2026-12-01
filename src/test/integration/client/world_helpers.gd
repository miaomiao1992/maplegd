## Helpers for the client world tests (mobs, drops, reactors, maps, field effects): the maps
## they use, the client's own server session, and waits for frame-driven map changes.
extends RefCounted

const ClientFixture := preload("res://test/integration/client/client_helpers.gd")

## Henesys (a town without mobs).
const HENESYS: int = 10001000
## Hidden Street/An Empty House: spawn points of mob 9 (142 HP), forced return Henesys.
const EMPTY_HOUSE: int = 10001002
## Rainbow Street's field west of Amherst: 5 reactors.
const REACTOR_MAP: int = 1000
## Line 3 Construction Site B1 <Subway Depot>: a 5940 s time limit.
const SUBWAY_DEPOT: int = 10003102
## Kerning City.
const KERNING: int = 10003000
## The Empty House's mob (142 HP).
const MOB_EMPTY_HOUSE: int = 9


## The client's own session on the server.
static func own_session(client: ClientFixture) -> ClientSession:
	for session: ClientSession in client.harness.server.sessions:
		if session.character.id == client.connection.character_id:
			return session
	return null


## The server field the client stands in.
static func server_field(client: ClientFixture) -> ServerField:
	return own_session(client).field


## Steps and waits for frames until the client's map is [param map_id] and it has entered
## it on the server; returns whether it did within [param max_rounds].
static func wait_for_map(client: ClientFixture, map_id: int, max_rounds: int = 200) -> bool:
	for round_index: int in max_rounds:
		if client.field.map_id == map_id and client.field.player != null:
			var session: ClientSession = own_session(client)
			if session.field != null and session.field.map_id == map_id:
				return true
		client.step()
		await client.test.wait_process_frames(1)
	return false


## Sends the client's transfer request through [param portal_name] of its map (standing on
## it) and waits until it has entered the target map; returns whether it did.
static func use_portal(client: ClientFixture, portal_name: String) -> bool:
	var portal: PortalData = client.field.data.find_portal(portal_name)
	client.connection.send(TransferPackets.transfer_field(portal_name, portal.x, portal.y))
	return await wait_for_map(client, portal.target_map)


## Kills [param mob] from [param session] (one melee line of its remaining HP).
static func kill(client: ClientFixture, session: ClientSession, mob: ServerMob) -> void:
	client.harness.send(session, melee(mob.id, mob.hp))


## A basic melee attack on mob [param mob_id] with one line of [param damage].
static func melee(mob_id: int, damage: int) -> Dictionary:
	var target: Dictionary = {
		"id": mob_id,
		"damage": [damage],
		"delays": [0],
		"critical": [false],
	}
	return CombatPackets.attack(Packet.MELEE_ATTACK, 0, 0, [target])


## The client's mobs as [object id, template] pairs, sorted by id.
static func mob_pairs(field: Field) -> Array:
	var pairs: Array = []
	for mob: Mob in field.mobs:
		pairs.append([mob.object_id, mob.template_id])
	pairs.sort()
	return pairs


## The server field's mobs as [object id, template] pairs, sorted by id.
static func server_mob_pairs(field: ServerField) -> Array:
	var pairs: Array = []
	for mob: ServerMob in field.mobs.values():
		pairs.append([mob.id, mob.data.id])
	pairs.sort()
	return pairs


## The client's mob with object id [param object_id], or null.
static func find_mob(field: Field, object_id: int) -> Mob:
	for mob: Mob in field.mobs:
		if is_instance_valid(mob) and mob.object_id == object_id:
			return mob
	return null


## The HP gauge over [param mob], or null before it has one.
static func hp_gauge(mob: Mob) -> MobHpGauge:
	var gauges: Array[Node] = mob.find_children("*", "MobHpGauge", true, false)
	return gauges[0] as MobHpGauge if not gauges.is_empty() else null
