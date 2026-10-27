## Moves the local player from directional input (the client's CVecCtrlUser).
##
## Adds climbing and grabbing ladders/ropes, down-jumping and the user's move-action rules to
## [MovementController].
class_name PlayerMovementController
extends MovementController

## The character landed after more than [constant FALL_DAMAGE_UPDATES] updates falling fast
## ([param fast_falling_updates]), which hurts (CVecCtrlUser 0x140A55500).
signal landed_hard(fast_falling_updates: int)
## The movement path was just sent (every [constant MOVE_PATH_INTERVAL_MS]); a reserved portal transfer goes out
## with it.
signal move_path_sent

## Length of the alert stance after taking damage, and its countdown per update.
const ALERT_MS: int = 5000
const ALERT_STEP_MS: int = 30
## Pixels climbed per tick while holding up/down on a ladder or rope (times the shoe's walk speed in
## Classic World).
const CLIMB_STEP: float = 3.0
## How far above the feet a ladder can be grabbed by pressing up while standing.
const GRAB_REACH_UP: int = 20
## How far below the feet a ladder top can be grabbed by pressing down while standing.
const GRAB_REACH_DOWN: int = 10
## Distance above a ladder's top the player is placed when climbing off onto the foothold above.
const CLIMB_OFF_HEIGHT: int = 5
## Where a down-jump looks for a floor: up to this far below the feet first, then in a second window
## [constant DOWN_JUMP_DEPTH] deep below that (Classic World CUserLocal::TryDownJump 0x1428F1E80; v83 0x94C4F8's
## second window was 300 deep).
const DOWN_JUMP_PROBE: int = 300
const DOWN_JUMP_DEPTH: int = 600
## A floor found within this many pixels of the feet counts as the same height and allows no down-jump.
const DOWN_JUMP_SAME_HEIGHT: int = 5
## Minimum time between two upward paddles while swimming (v83).
const PADDLE_INTERVAL_MS: int = 300
## Movement-path time (the queued elements' durations) after which the movement is sent to the server, in v83
## (CMovePath 0x68A828) and Classic World alike: CMovePath::Init sets the path flag that halves 1000 ms for the
## local character's own path.
const MOVE_PATH_INTERVAL_MS: int = 500
## Falling this fast when an update is prepared counts it toward fall damage (0x140A43890), and landing after
## more updates than this deals it (0x140A55500).
const FAST_FALL_SPEED: float = 500.0
## While an admin holds the character (the dev tools' player pickup) its path goes out this often.
const HELD_MOVE_PATH_INTERVAL_MS: int = 60
## The fastest an admin's throw sends it (px/s).
const MAX_THROW_SPEED: float = 5000.0
const FALL_DAMAGE_UPDATES: int = 44

## Standing shows the alert stance for this many more milliseconds (after taking damage).
var alert_ms: int = 0
## True while dead: the input stops, the physics goes on.
var dead: bool = false
## True while controls are mirrored by a confusion effect (v83).
var reversed_controls: bool = false

## Movement-path time since the last send; the client adds each tick's length.
var move_path_elapsed_ms: int = 0
## Asked on every update: true forces the movement flush now (a reserved portal transfer that is ready, field.md
## Portals 4).
var force_flush_check: Callable
## Updates in a row that started falling at [constant FAST_FALL_SPEED] or faster (CVecCtrlUser +0x84C), the
## landing one included; landing after more than [constant FALL_DAMAGE_UPDATES] of them hurts.
var fall_updates: int = 0

var _time_ms: int = 0
## Foothold of a down-jump decided at the key press (CUserLocal 0x94C4F8); the tick after it becomes a request
## (0x94E692, run after the movement), so the jump starts on the second tick after the press.
var _armed_down_jump: Foothold
## Held by an admin's player pickup: no physics, it stays where [method hold_at] puts it.
var held: bool = false
var _last_paddle_ms: int = -PADDLE_INTERVAL_MS


## Sets the held directions (-1, 0 or 1 per axis) for the next tick.
func set_input(horizontal: int, vertical: int) -> void:
	if reversed_controls:
		horizontal = -horizontal
		vertical = -vertical
	input_x = horizontal
	input_y = vertical


## Sets only the held vertical direction (-1, 0 or 1), as the keys are now: the jump key reads Down at the key
## press, not from the last tick (movement.md "The down-jump").
func set_vertical_input(vertical: int) -> void:
	input_y = -vertical if reversed_controls else vertical


## Handles the jump key: a down-jump when holding down on a foothold, otherwise a jump (or a paddle while
## swimming). Maps with [constant MapInfoData.FieldLimit.LIMIT_FALL_DOWN] forbid the down-jump and maps with
## [constant MapInfoData.FieldLimit.LIMIT_JUMP] the rest (Classic World 0x141891C60 / 0x141891A60; v83 checks
## both too). Classic World never falls through to a jump with down held, even off a foothold (on a ladder), and
## refuses the down-jump while [param action_playing] (an attack or skill animation; movement.md "The down-jump" 7).
func press_jump(action_playing: bool = false) -> void:
	if dead:
		return
	if ClientRules.classic_world and input_y > 0:
		if (
			foothold != null and not action_playing
			and not space.field_limit & MapInfoData.FieldLimit.LIMIT_FALL_DOWN and _can_down_jump()
		):
			_armed_down_jump = foothold
		return
	if foothold != null and input_y > 0:
		if not space.field_limit & MapInfoData.FieldLimit.LIMIT_FALL_DOWN and _can_down_jump():
			_armed_down_jump = foothold
		return
	if space.field_limit & MapInfoData.FieldLimit.LIMIT_JUMP:
		return
	if _is_in_water() or _is_flying():
		if _time_ms - _last_paddle_ms < PADDLE_INTERVAL_MS:
			return
		_last_paddle_ms = _time_ms
	request_jump()


func update(elapsed_ms: int) -> void:
	_time_ms += elapsed_ms
	if held:
		previous_x = x
		previous_y = y
		return
	if dead:
		# Only the input stops: the body keeps falling and sliding to its foothold (field.md Death and revive 1).
		input_x = 0
		input_y = 0
		move_action = _resolve_move_action(0, 0, move_action)
		if ladder_rope == null:
			super.update(elapsed_ms)
		return
	move_action = _resolve_move_action(input_x, input_y, move_action)
	if ladder_rope != null:
		_climb()
		return
	super.update(elapsed_ms)
	# Below the map's bottom edge the character is put back at its top, at the same x, to fall back in (the user,
	# live 2026-10-27; the exact spot is assumed).
	if foothold == null and ladder_rope == null and y > bottom:
		place(round_half_up(x), top, 0.0, 0.0, move_action)
		return
	if foothold == null:
		if vy > 0.0 and ladder_rope == null and input_y < 0:
			var ladder: LadderRopeData = space.find_ladder_rope(
				round_half_up(previous_x),
				round_half_up(previous_y),
				round_half_up(x),
				round_half_up(y),
			)
			if ladder != null:
				_grab(ladder, y)
		return
	if ladder_rope != null:
		return
	if input_y < 0:
		var standing_x: int = round_half_up(x)
		var standing_y: int = round_half_up(y)
		var ladder: LadderRopeData = space.find_ladder_rope(
			standing_x,
			standing_y - GRAB_REACH_UP,
			standing_x,
			standing_y,
		)
		if ladder != null:
			_grab(ladder, mini(ladder.y2, int(y)))
	elif input_y > 0:
		var standing_x: int = round_half_up(x)
		var standing_y: int = round_half_up(y)
		var ladder: LadderRopeData = space.find_ladder_rope(
			standing_x,
			standing_y,
			standing_x,
			standing_y + GRAB_REACH_DOWN,
		)
		if ladder != null and standing_y <= ladder.y1 and ladder.y1 <= standing_y + GRAB_REACH_DOWN:
			_grab(ladder, ladder.y1)


func _set_foothold(new_foothold: Foothold, new_ladder: LadderRopeData, elapsed_ms: int) -> void:
	super._set_foothold(new_foothold, new_ladder, elapsed_ms)
	if new_foothold != null and fall_updates > FALL_DAMAGE_UPDATES:
		landed_hard.emit(fall_updates)


## Counts the fast-falling updates before the update runs, so the landing update counts too (CVecCtrlUser
## PrepareUpdate, slot 13 0x140A43890).
func prepare_update(elapsed_ms: int) -> int:
	fall_updates = fall_updates + 1 if vy >= FAST_FALL_SPEED else 0
	return super.prepare_update(elapsed_ms)


func work(elapsed_ms: int) -> void:
	super.work(elapsed_ms)
	if _armed_down_jump != null:
		request_down_jump(_armed_down_jump)
		_armed_down_jump = null
	move_path_elapsed_ms += elapsed_ms
	var forced: bool = force_flush_check.is_valid() and bool(force_flush_check.call())
	if forced or move_path_elapsed_ms >= (HELD_MOVE_PATH_INTERVAL_MS if held else MOVE_PATH_INTERVAL_MS):
		move_path_elapsed_ms = 0
		_send_move_path()
		move_path_sent.emit()


## The admin's player pickup: held at ([param at_x], [param at_y]) (kept within the map's bounds), in the air.
func hold_at(at_x: float, at_y: float) -> void:
	held = true
	place(roundi(at_x), roundi(at_y), 0.0, 0.0, move_action)


## The pickup lets go: the character flies on with ([param throw_vx], [param throw_vy]) (at most
## [constant MAX_THROW_SPEED]) and falls as usual.
func release(throw_vx: float, throw_vy: float) -> void:
	held = false
	var throw := Vector2(throw_vx, throw_vy).limit_length(MAX_THROW_SPEED)
	vx = throw.x
	vy = throw.y
	foothold = null


## Sends the movement path (v83 CVecCtrlUser 0x9CB992). The packet carries whole-number positions and
## speeds, and the client snaps its own state to them so everyone sees the same movement: x, y, vx and vy are
## rounded, and on a foothold the distance and speed along it are re-derived from them (x/y stay rounded until
## the next tick puts the object back on the foothold).
func _send_move_path() -> void:
	x = round_half_up(x)
	y = round_half_up(y)
	vx = round_half_up(vx)
	vy = round_half_up(vy)
	if foothold != null:
		foothold_distance = clampf(foothold.distance_of(x, y), 0.0, foothold.length)
		foothold_speed = foothold.project(vx, vy)


## Enters the alert stance for [param duration_ms] (attacks and hits); a longer time left is kept
## (decomp/spec/combat.md 52a).
func start_alert(duration_ms: int = ALERT_MS) -> void:
	alert_ms = maxi(alert_ms, duration_ms)


## Counts the alert stance down by one update; the client does this at the end of the update, after the touch
## tests (CUserLocal +0x56C).
func count_down_alert() -> void:
	alert_ms = maxi(alert_ms - ALERT_STEP_MS, 0)


func _resolve_move_action(horizontal: int, vertical: int, current: int) -> int:
	var facing_left: bool = MoveAction.is_facing_left(current)
	if dead:
		return MoveAction.make(MoveAction.DEAD, facing_left)
	if foothold != null:
		if horizontal != 0:
			return MoveAction.make(MoveAction.WALK, horizontal < 0)
		if vertical > 0:
			return MoveAction.make(MoveAction.PRONE, facing_left)
		# The client picks the stance from the time left after this update's countdown.
		var alert: bool = alert_ms > ALERT_STEP_MS
		return MoveAction.make(MoveAction.ALERT if alert else MoveAction.STAND, facing_left)
	if ladder_rope != null:
		return MoveAction.make(MoveAction.LADDER if ladder_rope.is_ladder else MoveAction.ROPE, facing_left)
	if horizontal != 0:
		return MoveAction.make(MoveAction.JUMP, horizontal < 0)
	return MoveAction.make(MoveAction.JUMP, facing_left)


func _grab(ladder: LadderRopeData, grab_y: float) -> void:
	vy = 0.0
	vx = 0.0
	x = ladder.x
	y = grab_y
	_set_foothold(null, ladder, 0)


## Climbs one tick, the step scaled by the shoe's walk speed (Classic World CVecCtrlUser::Climb 0x140A50AE0,
## +1368; v83 0x9CC627 climbed a flat 3 px).
func _climb() -> void:
	if jump_requested:
		_jump()
	if impact_requested:
		_apply_impact()
	if down_jump_requested:
		_down_jump()
	var ladder: LadderRopeData = ladder_rope
	if ladder == null:
		return
	var step: float = input_y * CLIMB_STEP
	step *= attributes.walk_speed
	y = step + y
	if input_y < 0 and y < ladder.y1:
		if ladder.has_upper_foothold:
			y = ladder.y1 - CLIMB_OFF_HEIGHT
			_set_foothold(null, null, 0)
		else:
			y = ladder.y1
	elif input_y > 0 and y > ladder.y2:
		y = ladder.y2 + 1
		_set_foothold(null, null, 0)


## Returns true when a down-jump is possible (Classic World CUserLocal::TryDownJump 0x1428F1E80): refused with a
## pending impact and on footholds with "forbidFallDown"; the nearest floor at or above 300 px below the feet is
## taken unless it is the current foothold or within 5 px of the feet, and otherwise the nearest floor in the
## second window down to 900 px. (v83 0x94C4F8 searched only to 600 px, refused a floor within 5 px of the feet
## and footholds with "cantThrough".)
func _can_down_jump() -> bool:
	if impact_requested or foothold.forbid_fall_down:
		return false
	var feet_x: int = round_half_up(x)
	var feet_y: int = round_half_up(y)
	var probe_y: int = feet_y + DOWN_JUMP_PROBE
	var found: Array = space.find_floor_at_or_above(feet_x, probe_y)
	var too_close: bool = found[0] != null and absi(found[1] - feet_y) < DOWN_JUMP_SAME_HEIGHT
	if found[0] == null or found[0] == foothold or too_close:
		found = space.find_foothold_below(feet_x, probe_y, probe_y + DOWN_JUMP_DEPTH)
		return found[0] != null
	return true
