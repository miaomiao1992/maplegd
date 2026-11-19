## One run of the Moon Bunny's Rice Cake party quest (CW v2.0.0; field.md "Field effects and KPQ" 4, "Reactors"
## 7a-7d, mobs.md "Friendly mobs"; decomp/notes/field/moon_bunny_pq_reactors_maps.md and
## moon_bunny_pq_friendly_mob.md). The client only shows what the server sends; the script logic is the server's and
## CW's isn't known, so the flow below is assumed (M) where the notes don't settle it:
## - Tory in Henesys Park lets a party leader in with exactly 3 members there, all level 11+; they enter the run's
##   Shortcut (80003100 + index), where Tory starts the stage for the leader.
## - Primrose Hill (80003000 + index), 15 minutes: a broken nut drops its colored seed; a seed dropped on its
##   moonflower plants it; each planted flower advances the full moon one state, and at state 6 the Moon Bunny
##   appears. While it lives it makes one rice cake every "dropItemPeriod" seconds; the stage's mobs hurt it.
## - The leader hands Growlie 10 rice cakes: the stage is cleared, each member there gets Primrose Seeds and the
##   "cleared" mark of quest 500015, and the party goes on to Pig Town (80003200 + index) for 3 minutes, then to the
##   shared Shortcut (80003400), where Tory trades Primrose Seeds for rewards and sends characters back.
## - The bunny's death or the clock running out fails the run: everyone goes to Back to Town (80003300 + index).
## - Leftover seeds and rice cakes are taken on entering and on leaving.
class_name MoonBunnyPartyQuest
extends PartyQuestRun

## Where the run is.
enum Phase {
	LOBBY,
	STAGE,
	CLEARED,
	BONUS,
	FAILED,
}

## What Growlie found when asked to take the rice cakes.
enum HandInResult {
	CLEARED,
	NOT_RUNNING,
	NOT_LEADER,
	TOO_FEW,
}

const HENESYS_PARK: int = 10001050
const STAGE_MAP: int = 80003000
const LOBBY_MAP: int = 80003100
const BONUS_MAP: int = 80003200
const EXILE_MAP: int = 80003300
## The single, shared Shortcut with Tory's seed exchange (not instanced).
const EXCHANGE_MAP: int = 80003400
## The four maps with a copy per run (FieldGenerator, count 100 each).
const INSTANCED_MAPS: Array[int] = [STAGE_MAP, LOBBY_MAP, BONUS_MAP, EXILE_MAP]
const MEMBERS: int = 3
const MIN_LEVEL: int = 11
## The stage's time limit (the 900 s clock of field.md "Field effects and KPQ" 4; the real limit is the server's).
const STAGE_MS: int = 15 * 60 * 1000
## The bonus map's time limit (assumed: 3 minutes).
const BONUS_MS: int = 3 * 60 * 1000
## The colored seeds 4001017-4001022: nut "moonItem<n>" drops seed [constant FIRST_SEED] + n (M: by the reactors'
## names and count), and moonflower 1000007 + n takes it (the reactor's own event data).
const FIRST_SEED: int = 4001017
const SEED_COUNT: int = 6
const NUT_ACTION: String = "moonItem"
const MOON_ACTION: String = "moonMob0"
const FIRST_FLOWER: int = 1000007
const MOON: int = 1000000
## The full moon's last state: the Moon Bunny appears (M: one state per planted flower, six flowers).
const MOON_FULL_STATE: int = 6
const MOON_BUNNY: int = 800019
const RICE_CAKE: int = 4001023
## The rice cakes Growlie asks for (assumed: 10, the classic rule).
const CAKES_NEEDED: int = 10
const PRIMROSE_SEED: int = 4000159
## Primrose Seeds each member gets for a clear (assumed: 5).
const CLEAR_SEEDS: int = 5
## Quest 500015 "[Event] Moon Bunny's Rice Cake" (quests.md "Script-tracked event quests"): its data has no
## completion condition, so the "cleared once" mark is the server's: quest-ex record 500015, key "clear". Assumed
## (M): any clear counts, also one from before the quest was accepted. Its reward (the quest's reward summary) is
## given by the server on completion.
const QUEST: int = 500015
const CLEAR_KEY: String = "clear"
const QUEST_REWARD: int = 2020024
## Tory's exchange (CW v2.0.0 patch notes): [item, count given, Primrose Seeds taken].
const EXCHANGES: Array[Array] = [[3000053, 1, 30], [1003001, 1, 10], [2020024, 5, 1], [2020025, 3, 2], [2020026, 3, 2]]
const CLEAR_SCREEN: String = "quest/party/clear"
const WRONG_SCREEN: String = "quest/party/wrong"
const CLEAR_SOUND: String = "Party1/Clear"
const WRONG_SOUND: String = "Party1/Failed"
const SOUND_VOLUME: int = 100
## The party leaves the stage this long after the clear or the failure: the length of the screen effect
## (quest/party/clear 2400 ms, quest/party/wrong 1900 ms), so it plays out (assumed).
const CLEAR_WARP_MS: int = 2400
const FAIL_WARP_MS: int = 1900
## The notices (StringPool texts the client never uses itself; mobs.md 16j): sent as notice lines. Assumed (M) when:
## the sick one once, when the bunny first drops below half its HP; the cake one with every cake; the exile one with
## the move to Back to Town.
const SICK_NOTICE: String = "The Moon Bunny is feeling sick. Please protect it so it can make delicious rice cakes."
const CAKE_NOTICE: String = "The Moon Bunny made rice cake number %d."
const EXILE_NOTICE: String = (
	"Due to your failure to protect the Moon Bunny, you have been transported to the Exile Map."
)

var phase: Phase = Phase.LOBBY
## When the stage's or the bonus map's clock runs out.
var end_ms: int = 0
## The Moon Bunny's object id in the stage map (0 before it appears and after it dies).
var bunny_id: int = 0
var cakes_made: int = 0
var _next_cake_ms: int = 0
var _sick_sent: bool = false
## When the party leaves the stage after a clear or a failure.
var _warp_ms: int = 0


func get_instance_bases() -> Array[int]:
	return INSTANCED_MAPS


func get_lobby_map() -> int:
	return LOBBY_MAP + index


func get_stage_map() -> int:
	return STAGE_MAP + index


func get_bonus_map() -> int:
	return BONUS_MAP + index


func get_exile_map() -> int:
	return EXILE_MAP + index


## The seeds and rice cakes of the quest (its "pquest" items).
static func get_quest_items() -> Array[int]:
	var items: Array[int] = [RICE_CAKE]
	for seed_index: int in SEED_COUNT:
		items.append(FIRST_SEED + seed_index)
	return items


## Takes [param session]'s leftover seeds and rice cakes (on entering and on leaving the quest).
static func take_quest_items(session: ClientSession) -> void:
	for item_id: int in get_quest_items():
		PartyQuests.take_all(session, item_id)


## Whether [param records] carry quest 500015's "cleared once" mark.
static func has_cleared(records: QuestRecords) -> bool:
	return QuestRecords.parse_ex(records.ex.get(QUEST, "")).has(CLEAR_KEY)


## Sets [param session]'s "cleared once" mark and tells its client.
static func mark_cleared(session: ClientSession) -> void:
	var records: QuestRecords = session.character.quests
	var values: Dictionary = QuestRecords.parse_ex(records.ex.get(QUEST, ""))
	values[CLEAR_KEY] = "1"
	records.ex[QUEST] = QuestRecords.format_ex(values)
	session.send_to_client(QuestPackets.quest_ex(QUEST, records.ex[QUEST]))


## The members' sessions in map [param map_id].
func get_members_in(map_id: int) -> Array[ClientSession]:
	var found: Array[ClientSession] = []
	for character_id: int in members:
		var session: ClientSession = find_session(character_id)
		if session != null and session.field != null and session.field.map_id == map_id:
			found.append(session)
	return found


## [param session] entered one of the run's maps: the stage's or the bonus map's clock.
func on_field_entered(session: ClientSession) -> void:
	var map_id: int = session.field.map_id
	var timed: bool = (
		(phase == Phase.STAGE and map_id == get_stage_map()) or (phase == Phase.BONUS and map_id == get_bonus_map())
	)
	if timed:
		@warning_ignore("integer_division")
		session.send_to_client(ClockPackets.clock_timer(maxi((end_ms - server.now_ms) / 1000, 0)))


## Tory in the run's Shortcut starts the stage for the leader: the clock starts and the members there enter
## Primrose Hill. False when [param session] isn't the leader or the stage already started.
func start_stage(session: ClientSession) -> bool:
	if phase != Phase.LOBBY or session.character.id != get_leader_id():
		return false
	phase = Phase.STAGE
	end_ms = server.now_ms + STAGE_MS
	for member: ClientSession in get_members_in(get_lobby_map()):
		server.set_field(member, get_stage_map())
	return true


## Growlie takes [constant CAKES_NEEDED] rice cakes from the leader and the stage is cleared ([method clear]).
func hand_in_cakes(session: ClientSession) -> HandInResult:
	if phase != Phase.STAGE:
		return HandInResult.NOT_RUNNING
	if session.character.id != get_leader_id():
		return HandInResult.NOT_LEADER
	if Inventory.count_in(session.character.inventory.tabs, RICE_CAKE, false) < CAKES_NEEDED:
		return HandInResult.TOO_FEW
	var changed: Dictionary = session.character.inventory.take_item(RICE_CAKE, CAKES_NEEDED)
	session.send_to_client(InventoryPackets.inventory_operation(ItemData.get_tab(RICE_CAKE), changed))
	session.send_to_client(UserEffectPackets.quest_items_effect([[RICE_CAKE, -CAKES_NEEDED]]))
	clear()
	return HandInResult.CLEARED


## The stage is cleared: the clear screen and sound, the clock goes, each member there gets
## [constant CLEAR_SEEDS] Primrose Seeds (none when they don't fit) and the "cleared once" mark; the party moves on
## [constant CLEAR_WARP_MS] later.
func clear() -> void:
	phase = Phase.CLEARED
	_warp_ms = server.now_ms + CLEAR_WARP_MS
	var field: ServerField = server.get_field(get_stage_map())
	field.field_effect(FieldEffectPackets.SCREEN, { "path": CLEAR_SCREEN })
	field.field_effect(FieldEffectPackets.SOUND, { "name": CLEAR_SOUND, "volume": SOUND_VOLUME, "delay": 0 })
	field.broadcast(ClockPackets.clock_destroy())
	for session: ClientSession in get_members_in(get_stage_map()):
		if not GameServer.give_item(session, PRIMROSE_SEED, CLEAR_SEEDS).is_empty():
			session.send_to_client(UserEffectPackets.quest_items_effect([[PRIMROSE_SEED, CLEAR_SEEDS]]))
		mark_cleared(session)


## The run failed (the Moon Bunny died, or the stage's time ran out): the wrong screen and the Failed sound; everyone
## goes to Back to Town [constant FAIL_WARP_MS] later.
func fail() -> void:
	if phase != Phase.STAGE:
		return
	phase = Phase.FAILED
	_warp_ms = server.now_ms + FAIL_WARP_MS
	var field: ServerField = server.get_field(get_stage_map())
	field.field_effect(FieldEffectPackets.SCREEN, { "path": WRONG_SCREEN })
	field.field_effect(FieldEffectPackets.SOUND, { "name": WRONG_SOUND, "volume": SOUND_VOLUME, "delay": 0 })


## The run's timers: members who left its maps drop out; on the stage the mobs come back after their "mobTime", the
## bunny makes its cakes and the clock can fail the run; the moves after a clear, a failure and the bonus map's time.
func tick() -> void:
	if ended:
		return
	for character_id: int in members.duplicate():
		var session: ClientSession = find_session(character_id)
		var map_id: int = get_session_map(session) if session != null else 0
		if session == null or (map_id != 0 and not _is_play_map(map_id)):
			members.erase(character_id)
	if members.is_empty():
		ended = true
		return
	var now: int = server.now_ms
	match phase:
		Phase.STAGE:
			_tick_stage(now)
		Phase.CLEARED:
			if now >= _warp_ms:
				phase = Phase.BONUS
				end_ms = now + BONUS_MS
				for session: ClientSession in get_members_in(get_stage_map()):
					server.set_field(session, get_bonus_map())
		Phase.FAILED:
			if now >= _warp_ms:
				_send_out(get_exile_map(), EXILE_NOTICE)
		Phase.BONUS:
			if now >= end_ms:
				_send_out(EXCHANGE_MAP, "")


## A nut was broken (reactor "action" moonItem<n>; field.md "Reactors" 7d): its seed falls from it for the one who
## broke it, as its break animation ends.
func on_reactor_broken(field: ServerField, reactor: Dictionary, session: ClientSession, delay_ms: int) -> void:
	var action: String = (reactor["template"] as ReactorTemplate).action
	if field.map_id != get_stage_map() or not action.begins_with(NUT_ACTION):
		return
	var seed_index: int = action.trim_prefix(NUT_ACTION).to_int()
	if seed_index < 0 or seed_index >= SEED_COUNT:
		return
	field.drop_item(
		FIRST_SEED + seed_index,
		1,
		int(reactor["x"]),
		int(reactor["y"]),
		int(reactor["object_id"]),
		session.character,
		delay_ms,
	)


## A moonflower took its seed: the full moon advances one state (the flowers have no "action"; their effect on the
## moon is assumed (M)), and at its last state its "moonMob0" action brings the Moon Bunny.
func on_reactor_fed(field: ServerField, reactor: Dictionary) -> void:
	var template_id: int = (reactor["template"] as ReactorTemplate).id
	if field.map_id != get_stage_map() or template_id < FIRST_FLOWER or template_id >= FIRST_FLOWER + SEED_COUNT:
		return
	var moon: Dictionary = field.find_reactor(MOON)
	if moon.is_empty() or int(moon["state"]) >= MOON_FULL_STATE:
		return
	field.set_reactor_state(moon, int(moon["state"]) + 1)
	if int(moon["state"]) == MOON_FULL_STATE and (moon["template"] as ReactorTemplate).action == MOON_ACTION:
		_spawn_bunny(field, moon)


## The Moon Bunny took a mob's hit: the sick notice, once, when it first drops below half its HP.
func on_friendly_mob_damaged(_field: ServerField, mob: ServerMob) -> void:
	if mob.id != bunny_id or _sick_sent or mob.hp * 2 >= mob.max_hp:
		return
	_sick_sent = true
	_notify(SICK_NOTICE)


## The Moon Bunny died: the run fails.
func on_friendly_mob_killed(_field: ServerField, mob: ServerMob) -> void:
	if mob.id != bunny_id:
		return
	bunny_id = 0
	fail()


## The Moon Bunny appears on the ground below the full moon (assumed: its place isn't in the data; the moon hangs
## over the middle of the hill) and starts making rice cakes.
func _spawn_bunny(field: ServerField, moon: Dictionary) -> void:
	var below: Array = field.space.find_foothold_below(int(moon["x"]), int(moon["y"]))
	var mob: ServerMob = field.spawn_mob(
		MOON_BUNNY,
		int(moon["x"]),
		int(below[1]) if below[0] != null else int(moon["y"]),
		below[0],
		false,
		-1,
	)
	if mob == null:
		return
	bunny_id = mob.id
	_next_cake_ms = server.now_ms + _get_cake_period_ms(mob)


## How often the bunny makes a cake: its "dropItemPeriod" in seconds (assumed (M): the unit isn't in the client;
## mobs.md 16i).
func _get_cake_period_ms(mob: ServerMob) -> int:
	return maxi(int(mob.data.get_info("dropItemPeriod", 10)), 1) * 1000


func _tick_stage(now: int) -> void:
	var field: ServerField = server.get_field(get_stage_map())
	# The stage's mobs refill after their own "mobTime" (2 s), not on the map's spawn check.
	if not field.sessions.is_empty():
		field.fill_timed_points(now)
	var bunny: ServerMob = field.mobs.get(bunny_id) if bunny_id != 0 else null
	if bunny != null and now >= _next_cake_ms:
		_next_cake_ms += _get_cake_period_ms(bunny)
		cakes_made += 1
		# A normal drop with the bunny as its source, free for anyone (M), so it arcs out of the bunny (mobs.md 16i).
		field.drop_item(RICE_CAKE, 1, bunny.x, bunny.y, bunny.id)
		_notify(CAKE_NOTICE % cakes_made)
	if now >= end_ms:
		fail()


## Sends [param text] as a notice line to the members on the stage.
func _notify(text: String) -> void:
	for session: ClientSession in get_members_in(get_stage_map()):
		session.send_to_client(ChatPackets.notice_line(text))


## Ends the run: every member still in its maps loses its seeds and rice cakes and goes to [param map_id], with
## [param notice] when there is one.
func _send_out(map_id: int, notice: String) -> void:
	ended = true
	for character_id: int in members:
		var session: ClientSession = find_session(character_id)
		if session == null:
			continue
		take_quest_items(session)
		if not notice.is_empty():
			session.send_to_client(ChatPackets.notice_line(notice))
		server.set_field(session, map_id)
	members.clear()


## Whether [param map_id] is one of the run's maps a member plays in (Back to Town is the way out).
func _is_play_map(map_id: int) -> bool:
	return map_id == get_lobby_map() or map_id == get_stage_map() or map_id == get_bonus_map()
