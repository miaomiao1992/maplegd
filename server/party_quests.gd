## A channel's party quest runs (only KPQ in classic): starting one from Lakelis, finding the run of a map or a
## character, its clock and gate on entering a stage, and ticking each run until it ends.
class_name PartyQuests
extends RefCounted

## Why a run couldn't start.
enum StartResult { STARTED, NO_PARTY, NOT_LEADER, WRONG_CHANNEL, NOT_FOUR, LEVEL, FULL }

var _server: GameServer
var _runs: Array[KerningPartyQuest] = []


func _init(server: GameServer) -> void:
	_server = server


## Starts a run for [param session]'s party (field.md KPQ; cw-systems.md 16): the leader, on channels 3-12, with
## exactly 4 members here, all level 21+. Everyone's coupons and passes are taken and they enter Stage 1.
func start_kpq(session: ClientSession) -> StartResult:
	var parties: ServerParties = _server.world.parties if _server.world != null else null
	var party: ServerParty = parties.get_party(session.character.id) if parties != null else null
	if party == null:
		return StartResult.NO_PARTY
	if party.leader_id != session.character.id:
		return StartResult.NOT_LEADER
	if not _server.channel_id in KerningPartyQuest.CHANNELS:
		return StartResult.WRONG_CHANNEL
	var here: Array[ClientSession] = [session]
	here.append_array(parties.get_members_in_field(session))
	if party.member_ids.size() != KerningPartyQuest.MEMBERS or here.size() != KerningPartyQuest.MEMBERS:
		return StartResult.NOT_FOUR
	for member: ClientSession in here:
		if member.character.stats.level < KerningPartyQuest.MIN_LEVEL:
			return StartResult.LEVEL
	var instance: int = _find_free_instance()
	if instance < 0:
		return StartResult.FULL
	var run := KerningPartyQuest.new(_server, party, instance)
	_runs.append(run)
	for member: ClientSession in here:
		for item_id: int in [KerningPartyQuest.COUPON, KerningPartyQuest.PASS]:
			_take_all(member, item_id)
		_server.set_field(member, run.get_map(1))
	return StartResult.STARTED


## The run whose stage map is [param map_id], or null.
func get_run_of_map(map_id: int) -> KerningPartyQuest:
	for run: KerningPartyQuest in _runs:
		if run.get_stage(map_id) != 0:
			return run
	return null


func on_field_entered(session: ClientSession) -> void:
	var run: KerningPartyQuest = get_run_of_map(session.field.map_id)
	if run != null:
		run.on_field_entered(session, run.get_stage(session.field.map_id))


func tick() -> void:
	for run: KerningPartyQuest in _runs.duplicate():
		run.tick()
		if run.ended:
			_runs.erase(run)


## Takes every [param item_id] [param session]'s character holds.
func _take_all(session: ClientSession, item_id: int) -> void:
	var count: int = 0
	for entry: Array in session.character.inventory.tabs.get(ItemData.get_tab(item_id), {}).values():
		if int(entry[0]) == item_id:
			count += int(entry[1])
	if count <= 0:
		return
	var changed: Dictionary = session.character.inventory.take_item(item_id, count)
	if not changed.is_empty():
		session.send_to_client(Packet.inventory_operation(ItemData.get_tab(item_id), changed))


## The first instance number whose six stage copies nobody uses, else −1 (their fields start fresh).
func _find_free_instance() -> int:
	var generator: FieldGeneratorData = Assets.field_generator()
	var entry: Dictionary = generator.get_entry(KerningPartyQuest.STAGE_MAPS[0]) if generator != null else {}
	var taken: Dictionary[int, bool] = {}
	for session: ClientSession in _server.sessions:
		taken[session.pending_map_id] = true
		if session.field != null:
			taken[session.field.map_id] = true
	for instance: int in int(entry.get("count", 0)):
		var free: bool = not _runs.any(func(run: KerningPartyQuest) -> bool: return run.index == instance)
		for base: int in KerningPartyQuest.STAGE_MAPS:
			free = free and not taken.has(base + instance)
		if free:
			for base: int in KerningPartyQuest.STAGE_MAPS:
				_server.fields.erase(base + instance)
			return instance
	return -1
