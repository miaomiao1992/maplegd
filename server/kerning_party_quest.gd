## One run of the Kerning City Party Quest "First Time Together" (field.md "Field effects and KPQ"; the rules from
## docs/roadmap/cw-systems.md 16 and meowdb's KPQ guide, the community's account of CW): a party of exactly 4
## members of level 21+ enters from Lakelis, with 30 minutes for the whole run (the bonus stage included), through
## copies of the six stage maps sharing one instance number. Any channel works: CW's limit to channels 3-12 is a
## server-load measure the clone doesn't copy (the user, 2026-10-24).
## - Stage 1: Cloto asks every member but the leader a question; collecting as many coupons as the answer earns a
##   pass; the leader hands in a pass per other member.
## - Stages 2-4: three members stand on the right three of the map's `area` spots (a random combination per run);
##   the leader asks Cloto to check.
## - Stage 5: the leader hands in the 10 passes the bosses dropped.
## - A clear plays quest/party/clear with Party1/Clear and opens the stage's gate; a wrong answer plays
##   quest/party/wrong with Party1/Failed. The next00 portal leads on once the stage is cleared.
## - The bonus stage runs on the run's clock (the user, 2026-10-24); when it's up everyone goes to the exit map, where
##   Nella sends them back to Kerning City.
## - A member who leaves the run's maps drops out: the run ends with fewer than 2, or with 2 before stage 4 is
##   cleared (puzzles need three).
class_name KerningPartyQuest
extends RefCounted

## What the leader's check on a puzzle stage found.
enum SpotResult {
	TOO_FEW,
	WRONG,
	RIGHT,
}

const STAGE_MAPS: Array[int] = [80000000, 80000100, 80000200, 80000300, 80000400, 80000500]
const BONUS_STAGE: int = 6
const EXIT_MAP: int = 80000600
const MEMBERS: int = 4
const MIN_LEVEL: int = 21
const RUN_MS: int = 30 * 60 * 1000
const COUPON: int = 4001001
const PASS: int = 4001002
const BOSS_PASSES: int = 10
const LAST_PUZZLE_STAGE: int = 4
## Stage-clear EXP per member in the stage (stand-ins: KiniroMS's 100, 200, 400, 800 and 1500).
const CLEAR_EXP: Array[int] = [100, 200, 400, 800, 1500]
const CLEAR_SCREEN: String = "quest/party/clear"
const WRONG_SCREEN: String = "quest/party/wrong"
const CLEAR_SOUND: String = "Party1/Clear"
const WRONG_SOUND: String = "Party1/Failed"
const GATE: String = "gate"
const SOUND_VOLUME: int = 100
## The Stage 1 questions (worded after KiniroMS by way of argonms party1_play.js) and their answers: CW's known
## ones (meowdb's KPQ guide: 10 for any job advancement, 15, 20, 25, 35; footage also shows 21 and 30, unknown).
const QUESTIONS: Array[String] = [
	"Collect the same number of coupons as the minimum level required to make the first job advancement as warrior.",
	"Collect the same number of coupons as the minimum level required to make the first job advancement as a magician.",
	"Collect the same number of coupons as the minimum amount of STR needed to make the first job "
	+ "advancement as a warrior.",
	"Collect the same number of coupons as the minimum amount of INT needed to make the first job "
	+ "advancement as a magician.",
	"Collect the same number of coupons as the minimum amount of DEX needed to make the first job "
	+ "advancement as a bowman.",
	"Collect the same number of coupons as the minimum amount of DEX needed to make the first job "
	+ "advancement as a thief.",
	"Collect the same number of coupons as the amount of EXP needed to advance from level 1 to level 2.",
]
const ANSWERS: Array[int] = [10, 10, 35, 20, 25, 25, 15]

var server: GameServer
var party_id: int = 0
## The instance number shared by the stage copies (map = base + index).
var index: int = 0
## The members still in the run, by character id.
var members: Array[int] = []
var cleared: Dictionary[int, bool] = { }
## Stage 1: each member's question (an index into [constant QUESTIONS]) and whether it earned its pass.
var questions: Dictionary[int, int] = { }
var passed: Dictionary[int, bool] = { }
## Stages 2-4: the right combination's spots per stage (the occupied area indices).
var answers: Dictionary[int, Array] = { }
## Who heard Cloto's introduction, per stage.
var introduced: Dictionary[String, bool] = { }
var end_ms: int = 0
var ended: bool = false


func _init(game_server: GameServer, party: ServerParty, instance: int) -> void:
	server = game_server
	party_id = party.id
	index = instance
	members = party.member_ids.duplicate()
	end_ms = server.now_ms + RUN_MS
	for stage: int in range(2, LAST_PUZZLE_STAGE + 1):
		answers[stage] = _pick_spots(stage)


## The map of stage [param stage] (1-6) in this run.
func get_map(stage: int) -> int:
	return STAGE_MAPS[stage - 1] + index


## The stage map [param map_id] is in this run, or 0.
func get_stage(map_id: int) -> int:
	for stage: int in range(1, STAGE_MAPS.size() + 1):
		if get_map(stage) == map_id:
			return stage
	return 0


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


## [param session] entered one of the run's maps: the run's clock (the bonus stage's own), and an opened gate shows
## again (the enter sync, field.md KPQ).
func on_field_entered(session: ClientSession, stage: int) -> void:
	@warning_ignore("integer_division")
	session.send_to_client(ClockPackets.clock_timer(maxi((end_ms - server.now_ms) / 1000, 0)))
	if cleared.get(stage, false):
		session.send_to_client(FieldEffectPackets.field_effect(FieldEffectPackets.OBJECT_SHOW, { "name": GATE }))


## Stage [param stage] is cleared: the clear screen and sound, the gate opens, the members there get the EXP.
func clear(stage: int) -> void:
	cleared[stage] = true
	var field: ServerField = server.get_field(get_map(stage))
	field.field_effect(FieldEffectPackets.SCREEN, { "path": CLEAR_SCREEN })
	field.field_effect(FieldEffectPackets.SOUND, { "name": CLEAR_SOUND, "volume": SOUND_VOLUME, "delay": 0 })
	field.field_effect(FieldEffectPackets.OBJECT_SHOW, { "name": GATE })
	for session: ClientSession in field.sessions:
		if session.character.id in members and session.character.stats.hp > 0:
			var changed: Array[String] = session.character.gain_exp(CLEAR_EXP[stage - 1], server.exp_table)
			session.send_to_client(MessagePackets.inc_exp(CLEAR_EXP[stage - 1], true, true))
			session.send_to_client(CharacterPackets.stat_changed(session.character.get_stat_values(changed)))


## A wrong answer on stage [param stage]: the wrong screen and the Failed sound.
func fail(stage: int) -> void:
	var field: ServerField = server.get_field(get_map(stage))
	field.field_effect(FieldEffectPackets.SCREEN, { "path": WRONG_SCREEN })
	field.field_effect(FieldEffectPackets.SOUND, { "name": WRONG_SOUND, "volume": SOUND_VOLUME, "delay": 0 })


## Whether the members standing on stage [param stage]'s spots match its answer: exactly three members, each on
## one spot, on the right spots.
func check_spots(stage: int) -> int:
	var data: MapData = server.get_field(get_map(stage)).data
	var occupied: Array[int] = []
	for session: ClientSession in server.get_field(get_map(stage)).sessions:
		if not session.character.id in members:
			continue
		var at := Vector2i(session.character.x, session.character.y)
		for spot: int in data.areas.size():
			if data.areas[spot].has_point(at):
				occupied.append(spot)
				break
	if occupied.size() != 3:
		return SpotResult.TOO_FEW
	occupied.sort()
	return SpotResult.RIGHT if occupied == answers[stage] else SpotResult.WRONG


## Runs the drop-outs; ends the run when its time is up or too few are left.
func tick() -> void:
	if ended:
		return
	for character_id: int in members.duplicate():
		var session: ClientSession = find_session(character_id)
		var map_id: int = (
			session.pending_map_id
			if session != null and session.pending_map_id > 0
			else (session.field.map_id if session != null and session.field != null else 0)
		)
		if session == null or (get_stage(map_id) == 0 and map_id != 0):
			members.erase(character_id)
	var too_few: bool = members.size() < 2 or (members.size() == 2 and not cleared.get(LAST_PUZZLE_STAGE, false))
	var out_of_time: bool = server.now_ms - end_ms >= 0
	if too_few or out_of_time:
		end()


## Sends everyone still in the run to the exit map.
func end() -> void:
	ended = true
	for character_id: int in members:
		var session: ClientSession = find_session(character_id)
		if session != null:
			server.set_field(session, EXIT_MAP)
	members.clear()


## A random combination of three of stage [param stage]'s spots, as sorted area indices.
func _pick_spots(stage: int) -> Array:
	var data: MapData = Assets.map_data(STAGE_MAPS[stage - 1])
	var spots: Array = range(data.areas.size() if data != null else 0)
	spots.shuffle()
	var picked: Array = spots.slice(0, 3)
	picked.sort()
	return picked
