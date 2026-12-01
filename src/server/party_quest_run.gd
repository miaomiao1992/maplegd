## One run of a party quest ([PartyQuests] holds them): the party, the instance number its map copies share, the
## members still in it, and the hooks a field calls for the run of its map. [KerningPartyQuest] is the one run; the
## friendly-mob and fed-reactor hooks are for runs like CW's Moon Bunny event, which the clone leaves out.
class_name PartyQuestRun
extends RefCounted

var server: GameServer
var party_id: int = 0
## The instance number shared by the run's map copies (map = base + index).
var index: int = 0
## The members still in the run, by character id.
var members: Array[int] = []
var ended: bool = false


func _init(game_server: GameServer, party: ServerParty, instance: int) -> void:
	server = game_server
	party_id = party.id
	index = instance
	members = party.member_ids.duplicate()


## The instanced base maps the run holds a copy of; override it.
func get_instance_bases() -> Array[int]:
	return []


## Whether [param map_id] is one of this run's map copies.
func has_map(map_id: int) -> bool:
	for base: int in get_instance_bases():
		if base + index == map_id:
			return true
	return false


## The party's current leader.
func get_leader_id() -> int:
	var party: ServerParty = (
		server.world.parties.get_party(members[0])
		if (server.world != null and not members.is_empty())
		else null
	)
	return party.leader_id if party != null else 0


## The member's session in this channel, or null.
func find_session(character_id: int) -> ClientSession:
	for session: ClientSession in server.sessions:
		if session.character != null and session.character.id == character_id:
			return session
	return null


## The map [param session]'s character is in or on the way to (0 between maps without a target).
static func get_session_map(session: ClientSession) -> int:
	if session.pending_map_id > 0:
		return session.pending_map_id
	return session.field.map_id if session.field != null else 0


## [param session] entered one of the run's maps.
func on_field_entered(_session: ClientSession) -> void:
	pass


## Runs the run's timers and drop-outs; sets [member ended] when it is over.
func tick() -> void:
	pass


## [param reactor] of [param field] was broken by [param session]'s character, its break animation ending
## [param delay_ms] from now (its "action" script; field.md "Reactors" 7c).
func on_reactor_broken(_field: ServerField, _reactor: Dictionary, _session: ClientSession, _delay_ms: int) -> void:
	pass


## An item reactor of [param field] took its item and changed state (field.md "Reactors" 7a).
func on_reactor_fed(_field: ServerField, _reactor: Dictionary) -> void:
	pass


## Friendly mob [param mob] of [param field] took a mob's hit (mobs.md 16g).
func on_friendly_mob_damaged(_field: ServerField, _mob: ServerMob) -> void:
	pass


## Friendly mob [param mob] of [param field] died of a mob's hit (mobs.md 16j).
func on_friendly_mob_killed(_field: ServerField, _mob: ServerMob) -> void:
	pass
