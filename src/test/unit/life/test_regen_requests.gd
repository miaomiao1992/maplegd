## RegenRequests (life/regen_requests.gd; characters.md "Regeneration"),
## driven through tick_with's plain values (62f6be3): each request's timer
## starts on the first passing tick, resets on a failing one, and sends once
## more than 10 s have passed. HP needs the character standing still (stand or
## sit, same integer position, no one-off action) unless a warrior owns
## Improved HP Recovery; MP only needs MP below the maximum.
extends "res://test/fixtures/cw_test.gd"

const TICK_MS: int = 30
const AT := Vector2i(100, 200)

var stand: int = MoveAction.make(MoveAction.STAND, false)
var walk: int = MoveAction.make(MoveAction.WALK, false)
var dead: int = MoveAction.make(MoveAction.DEAD, false)


func make_stats(hp: int = 10, mp: int = 1) -> CharacterStats:
	var stats := CharacterStats.new()
	stats.total_max_hp = 100
	stats.total_max_mp = 10
	stats.hp = hp
	stats.mp = mp
	return stats


## Ticks [param regen] [param ticks] times from 0 ms; returns [ms, request] for
## each request. [param step] gives each tick's [position, move action, avatar
## action, playing once].
func run(regen: RegenRequests, stats: CharacterStats, ticks: int, step: Callable) -> Array:
	var sent: Array = []
	for tick: int in ticks:
		var now_ms: int = tick * TICK_MS
		var state: Array = step.call(tick)
		for request: Dictionary in regen.tick_with(
			now_ms,
			stats,
			state[0],
			state[1],
			state[2],
			state[3],
		):
			sent.append([now_ms, request])
	return sent


func standing(_tick: int) -> Array:
	return [AT, stand, &"stand1", false]


func test_standing_sends_mp_then_hp_every_ten_seconds() -> void:
	var sent: Array = run(RegenRequests.new(), make_stats(), 700, standing)
	# MP starts on the first tick; HP one tick later (the first tick's position
	# counts as a move).
	assert_eq(
		sent,
		[
			[10020, CharacterPackets.mp_regen()],
			[10050, CharacterPackets.hp_regen(2, AT.x, AT.y)],
			[20040, CharacterPackets.mp_regen()],
			[20070, CharacterPackets.hp_regen(2, AT.x, AT.y)],
		],
	)


func test_sitting_sends_its_action_id() -> void:
	var sitting: Callable = func(_tick: int) -> Array:
		return [AT, stand, &"sit", false]
	var sent: Array = run(RegenRequests.new(), make_stats(10, 10), 400, sitting)
	assert_eq(sent, [[10050, CharacterPackets.hp_regen(30, AT.x, AT.y)]])


func test_moving_or_attacking_resets_the_hp_timer() -> void:
	# Steps one pixel at tick 200, attacks at tick 300: HP restarts each time.
	var interrupted: Callable = func(tick: int) -> Array:
		var position: Vector2i = AT + Vector2i(1, 0) if tick >= 200 else AT
		return [position, stand, &"stand1", tick == 300]
	var sent: Array = run(RegenRequests.new(), make_stats(10, 10), 700, interrupted)
	assert_eq(sent, [[(301 * TICK_MS) + 10020, CharacterPackets.hp_regen(2, AT.x + 1, AT.y)]])


func test_walking_sends_only_mp() -> void:
	var walking: Callable = func(tick: int) -> Array:
		return [AT + Vector2i(tick, 0), walk, &"walk1", false]
	var sent: Array = run(RegenRequests.new(), make_stats(), 400, walking)
	assert_eq(sent, [[10020, CharacterPackets.mp_regen()]])


## A warrior with Improved HP Recovery skips the standing test; the action id
## is −1 for an action outside stand / sit.
func test_warrior_exception_regenerates_while_walking() -> void:
	var stats: CharacterStats = make_stats(10, 10)
	stats.job = 110
	stats.skills[RegenRequests.IMPROVED_HP_RECOVERY] = 1
	var walking: Callable = func(tick: int) -> Array:
		return [AT + Vector2i(tick, 0), walk, &"walk1", false]
	var sent: Array = run(RegenRequests.new(), stats, 400, walking)
	assert_eq(sent.size(), 1)
	assert_eq(sent[0][0], 10020)
	assert_eq(sent[0][1], CharacterPackets.hp_regen(-1, AT.x + 334, AT.y))
	stats.job = 200
	assert_eq(run(RegenRequests.new(), stats, 400, walking), [], "only warrior jobs")


func test_full_or_dead_sends_nothing() -> void:
	assert_eq(run(RegenRequests.new(), make_stats(100, 10), 700, standing), [])
	var lying: Callable = func(_tick: int) -> Array:
		return [AT, dead, &"dead", false]
	assert_eq(run(RegenRequests.new(), make_stats(), 700, lying), [])
