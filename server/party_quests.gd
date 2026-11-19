## A channel's party quest runs ([KerningPartyQuest] from Lakelis, [MoonBunnyPartyQuest] from Tory): starting one,
## finding the run of a map, passing a field's events to it, and ticking each run until it ends. Any number of runs
## go on at once, one per free instance number: CW's limits on concurrent runs are server-load measures the clone
## doesn't copy.
class_name PartyQuests
extends RefCounted

## Why a run couldn't start.
enum StartResult {
	STARTED,
	NO_PARTY,
	NOT_LEADER,
	MEMBER_COUNT,
	LEVEL,
	FULL,
}

var _server: GameServer
var _runs: Array[PartyQuestRun] = []


func _init(server: GameServer) -> void:
	_server = server


## Starts a run for [param session]'s party (field.md KPQ; cw-systems.md 16): the leader, with exactly 4 members
## here, all level 21+ (on any channel). Everyone's coupons and passes are taken and they enter Stage 1.
func start_kpq(session: ClientSession) -> StartResult:
	var here: Array[ClientSession] = []
	var result: StartResult = _check_party(session, KerningPartyQuest.MEMBERS, KerningPartyQuest.MIN_LEVEL, here)
	if result != StartResult.STARTED:
		return result
	var instance: int = _find_free_instance(KerningPartyQuest.STAGE_MAPS)
	if instance < 0:
		return StartResult.FULL
	var party: ServerParty = _server.world.parties.get_party(session.character.id)
	var run := KerningPartyQuest.new(_server, party, instance)
	_runs.append(run)
	for member: ClientSession in here:
		for item_id: int in [KerningPartyQuest.COUPON, KerningPartyQuest.PASS]:
			take_all(member, item_id)
		_server.set_field(member, run.get_map(1))
	return StartResult.STARTED


## Starts a Moon Bunny's Rice Cake run for [param session]'s party ([MoonBunnyPartyQuest]): the leader, with exactly
## 3 members here, all level 11+. Everyone's leftover seeds and rice cakes are taken and they enter the run's
## Shortcut, where Tory starts the stage.
func start_moon_bunny(session: ClientSession) -> StartResult:
	var here: Array[ClientSession] = []
	var result: StartResult = _check_party(session, MoonBunnyPartyQuest.MEMBERS, MoonBunnyPartyQuest.MIN_LEVEL, here)
	if result != StartResult.STARTED:
		return result
	var instance: int = _find_free_instance(MoonBunnyPartyQuest.INSTANCED_MAPS)
	if instance < 0:
		return StartResult.FULL
	var party: ServerParty = _server.world.parties.get_party(session.character.id)
	var run := MoonBunnyPartyQuest.new(_server, party, instance)
	_runs.append(run)
	for member: ClientSession in here:
		MoonBunnyPartyQuest.take_quest_items(member)
		_server.set_field(member, run.get_lobby_map())
	return StartResult.STARTED


## The run one of whose map copies is [param map_id], or null.
func find_run(map_id: int) -> PartyQuestRun:
	for run: PartyQuestRun in _runs:
		if run.has_map(map_id):
			return run
	return null


## The Kerning run whose stage map is [param map_id], or null.
func get_run_of_map(map_id: int) -> KerningPartyQuest:
	return find_run(map_id) as KerningPartyQuest


## The Moon Bunny run one of whose maps is [param map_id], or null.
func get_moon_bunny_run(map_id: int) -> MoonBunnyPartyQuest:
	return find_run(map_id) as MoonBunnyPartyQuest


func on_field_entered(session: ClientSession) -> void:
	var run: PartyQuestRun = find_run(session.field.map_id)
	if run != null:
		run.on_field_entered(session)


## A reactor of [param field] was broken by [param session]'s character: the map's run hears of it.
func on_reactor_broken(field: ServerField, reactor: Dictionary, session: ClientSession, delay_ms: int) -> void:
	var run: PartyQuestRun = find_run(field.map_id)
	if run != null:
		run.on_reactor_broken(field, reactor, session, delay_ms)


## An item reactor of [param field] took its item: the map's run hears of it.
func on_reactor_fed(field: ServerField, reactor: Dictionary) -> void:
	var run: PartyQuestRun = find_run(field.map_id)
	if run != null:
		run.on_reactor_fed(field, reactor)


## A friendly mob of [param field] took a mob's hit: the map's run hears of it.
func on_friendly_mob_damaged(field: ServerField, mob: ServerMob) -> void:
	var run: PartyQuestRun = find_run(field.map_id)
	if run != null:
		run.on_friendly_mob_damaged(field, mob)


## A friendly mob of [param field] died: the map's run hears of it.
func on_friendly_mob_killed(field: ServerField, mob: ServerMob) -> void:
	var run: PartyQuestRun = find_run(field.map_id)
	if run != null:
		run.on_friendly_mob_killed(field, mob)


func tick() -> void:
	for run: PartyQuestRun in _runs.duplicate():
		run.tick()
		if run.ended:
			_runs.erase(run)


## Takes every [param item_id] [param session]'s character holds.
static func take_all(session: ClientSession, item_id: int) -> void:
	var count: int = 0
	for entry: Array in session.character.inventory.tabs.get(ItemData.get_tab(item_id), { }).values():
		if int(entry[0]) == item_id:
			count += int(entry[1])
	if count <= 0:
		return
	var changed: Dictionary = session.character.inventory.take_item(item_id, count)
	if not changed.is_empty():
		session.send_to_client(InventoryPackets.inventory_operation(ItemData.get_tab(item_id), changed))


## Whether [param session]'s party may start a run: it is the party's leader, the party has exactly [param size]
## members, all of them on this map, all of level [param min_level] or higher. [param here] gets the members' sessions.
func _check_party(session: ClientSession, size: int, min_level: int, here: Array[ClientSession]) -> StartResult:
	var parties: ServerParties = _server.world.parties if _server.world != null else null
	var party: ServerParty = parties.get_party(session.character.id) if parties != null else null
	if party == null:
		return StartResult.NO_PARTY
	if party.leader_id != session.character.id:
		return StartResult.NOT_LEADER
	here.append(session)
	here.append_array(parties.get_members_in_field(session))
	if party.member_ids.size() != size or here.size() != size:
		return StartResult.MEMBER_COUNT
	for member: ClientSession in here:
		if member.character.stats.level < min_level:
			return StartResult.LEVEL
	return StartResult.STARTED


## The first instance number whose copies of [param bases] nobody uses, else −1 (their fields start fresh).
func _find_free_instance(bases: Array[int]) -> int:
	var generator: FieldGeneratorData = Assets.field_generator()
	var entry: Dictionary = generator.get_entry(bases[0]) if generator != null else { }
	var taken: Dictionary[int, bool] = { }
	for session: ClientSession in _server.sessions:
		taken[session.pending_map_id] = true
		if session.field != null:
			taken[session.field.map_id] = true
	for instance: int in int(entry.get("count", 0)):
		var free: bool = true
		for base: int in bases:
			free = free and not taken.has(base + instance) and find_run(base + instance) == null
		if free:
			for base: int in bases:
				_server.fields.erase(base + instance)
				_server.spawn_timers.erase(base + instance)
			return instance
	return -1
