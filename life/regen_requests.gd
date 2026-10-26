## The local character's HP / MP regeneration requests (decomp/spec/characters.md "Regeneration";
## CUserLocal__TryHpRegenRequest_q and the MP request inline in CUserLocal::Update). The client only asks; the server
## decides the amounts. Each request has its own timer, checked every tick: it starts at the first tick that passes
## the request's test, any failing tick resets it, and once more than [constant INTERVAL_MS] have passed the request
## goes out and the timer restarts.
## - HP (with the action and position): alive, HP < max HP, and standing still: the integer position unchanged
##   since the last tick and the action stand (either stance) or sit. A warrior job owning Improved HP Recovery skips
##   the standing test.
## - MP (empty): alive and MP < max MP.
## A map change starts both over (the field makes a new one).
class_name RegenRequests
extends RefCounted

const INTERVAL_MS: int = 10000
## The HP request's action ids (CW's avatar action numbering) for the actions that pass the standing test; other
## actions (only sent under the warrior exception) send −1.
const ACTION_IDS: Dictionary[StringName, int] = { &"stand1": 2, &"stand2": 3, &"sit": 30 }
## The warrior exception: these jobs owning this skill at level ≥ 1.
const WARRIOR_JOBS: Array[int] = [100, 110, 111, 112, 120, 121, 122, 130, 131, 132]
const IMPROVED_HP_RECOVERY: int = 1000000
const STOPPED: int = -1

## When each timer started ([constant STOPPED] when it isn't running).
var _hp_since_ms: int = STOPPED
var _mp_since_ms: int = STOPPED
var _last_position := Vector2i(-(1 << 30), -(1 << 30))


## Runs the timers for [param player] at field time [param now_ms]; returns the requests to send
## ([method tick_with] with the player's state).
func tick(now_ms: int, player: Player) -> Array[Dictionary]:
	return tick_with(
		now_ms,
		player.stats,
		Vector2i(int(player.controller.x), int(player.controller.y)),
		player.controller.move_action,
		player.avatar.action,
		player.avatar.is_playing_once(),
	)


## Runs the timers at field time [param now_ms] for a character with [param stats] at integer [param position],
## in packed move action [param move_action], its avatar showing [param avatar_action] ([param playing_once]: a
## one-off action such as an attack plays); returns the requests to send.
func tick_with(
	now_ms: int,
	stats: CharacterStats,
	position: Vector2i,
	move_action: int,
	avatar_action: StringName,
	playing_once: bool,
) -> Array[Dictionary]:
	var requests: Array[Dictionary] = []
	var dead: bool = MoveAction.get_action(move_action) == MoveAction.DEAD
	var still: bool = position == _last_position and _is_standing(move_action, avatar_action, playing_once)
	_last_position = position
	var hp_ok: bool = not dead and stats.hp < stats.total_max_hp and (still or _has_warrior_exception(stats))
	_hp_since_ms = _advance(_hp_since_ms, hp_ok, now_ms)
	if hp_ok and now_ms - _hp_since_ms > INTERVAL_MS:
		_hp_since_ms = now_ms
		requests.append(CharacterPackets.hp_regen(ACTION_IDS.get(avatar_action, -1), position.x, position.y))
	var mp_ok: bool = not dead and stats.mp < stats.total_max_mp
	_mp_since_ms = _advance(_mp_since_ms, mp_ok, now_ms)
	if mp_ok and now_ms - _mp_since_ms > INTERVAL_MS:
		_mp_since_ms = now_ms
		requests.append(CharacterPackets.mp_regen())
	return requests


## A timer's start after a tick: stopped on a failing tick, started on the first passing one.
static func _advance(since_ms: int, ok: bool, now_ms: int) -> int:
	if not ok:
		return STOPPED
	return now_ms if since_ms == STOPPED else since_ms


## Stand (either stance) or sit, and not playing an attack or another one-off action (the alert stance and attacks
## fail the client's action test).
static func _is_standing(move_action: int, avatar_action: StringName, playing_once: bool) -> bool:
	return (
		MoveAction.get_action(move_action) == MoveAction.STAND and not playing_once and ACTION_IDS.has(avatar_action)
	)


static func _has_warrior_exception(stats: CharacterStats) -> bool:
	return WARRIOR_JOBS.has(stats.job) and int(stats.skills.get(IMPROVED_HP_RECOVERY, 0)) >= 1
