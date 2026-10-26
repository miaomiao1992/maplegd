## The local character's own moves ([Player]): Teleport and portal teleports, Rush's dash, and entering portals.
class_name PlayerMobility
extends RefCounted

## A portal teleport lands this far above the target portal, and another can't start until this long after
## it (field.md Portals 6).
const TELEPORT_DROP: int = 10
const TELEPORT_COOLDOWN_MS: int = 120
## Teleport's search reach above / below, its foothold-end margin and nudge, and how much each walk-back step grows
## (skills.md 46).
const TELEPORT_SEARCH: int = 80
const TELEPORT_EDGE: int = 5
const TELEPORT_NUDGE: int = 10
const TELEPORT_STEP: int = 2
## The process Teleport's lockout blocks (none live; skills.md 5.4).
const TELEPORT_LOCKOUT_PROCESS: int = 8
## Rush's dash (skills.md 25): vx = range / this, px per tick; this many full-speed steps, each finding the floor
## within this band; then this many steps slowing by this factor (each band |vx|).
const RUSH_SPEED_DIVISOR: int = 6
const RUSH_FIRST_STEPS: int = 3
const RUSH_FIRST_BAND: int = 30
const RUSH_SLOW_STEPS: int = 6
const RUSH_SLOWDOWN: float = 0.8
## Effect shown on the character when a portal teleports it (Effect/BasicEff.img).
const TELEPORT_EFFECT: String = "Teleport"

## The map's obstacles, as the field last passed them ([method Player.check_obstacles]); a Rush dash stops on one.
var obstacles: Array[MapObject] = []

var _player: Player
## A Rush dash: where it lands and when (−1: none).
var _dash_steps: Array[Vector2i] = []
var _dashing: bool = false
## The touch portal the character stood in at the last update (none: null).
var _touched_portal: PortalData
## A portal teleport waiting for the next update (CUserLocal +0x2B18), where it lands, and until when another
## can't start (+0x2B2C).
var _teleport_pending: bool = false
var _teleport_target := Vector2i.ZERO
var _teleport_cooldown_until_ms: int = 0


func _init(player: Player) -> void:
	_player = player


## Whether Teleport's 120 ms lockout holds (skills.md 5.4): a teleport waits to land, or the last landed under
## [constant TELEPORT_COOLDOWN_MS] ago.
func is_teleport_locked() -> bool:
	return _player.field_time_ms - _teleport_cooldown_until_ms < 0 or _teleport_pending


## Teleport (skills.md 44-49): the arrow keys give the direction (none: it fails); the target is found by
## [method _find_teleport_target]; then the Teleport effect plays at the origin, the skill-use request goes out with
## the position before the jump, a 120 ms lockout starts, and the character moves there on the next frame. No
## exclusive-request gap and no reuse delay.
func try_teleport_skill(skill_id: int, now_ms: int) -> void:
	var skill_level: int = _player.stats.get_skill_level(skill_id)
	var skill: SkillData = Assets.skill(skill_id) if skill_level > 0 else null
	if (
		skill == null or MoveAction.get_action(_player.controller.move_action) == MoveAction.DEAD
		or _teleport_pending or _player.field_time_ms - _teleport_cooldown_until_ms < 0
		or not _player.combat.passes_field_gate(skill, now_ms)
	):
		return
	var dx: int = int(_player.input.is_held(&"move_right")) - int(_player.input.is_held(&"move_left"))
	var dy: int = int(_player.input.is_held(&"move_down")) - int(_player.input.is_held(&"move_up"))
	if _player.controller.reversed_controls:
		dx = -dx
		dy = -dy
	if dx == 0 and dy == 0:
		return
	if not _player.combat.can_pay(skill, skill_level, now_ms):
		return
	var at: Vector2i = _player.controller.get_position()
	var distance: int = skill.get_value(skill_level, "range")
	var target: Variant = null
	# With a horizontal and a vertical key held, up / down wins when it has a landing (the user's choice; CW always
	# goes horizontally, skills.md 45); a vertical move that would land in place doesn't count.
	if dx != 0 and dy != 0:
		target = _find_teleport_target(distance, 0, dy)
		if target != null and (target as Vector2i).y == at.y - 1:
			target = null
	if target == null:
		target = _find_teleport_target(distance, dx, dy)
	if target == null:
		return
	_player.combat.pay(0, skill.get_value(skill_level, "mpCon"))
	var effects: SpriteAnimationSetData = Assets.basic_effects()
	if effects != null:
		OneShotEffect.play(_player, effects.get_animation(TELEPORT_EFFECT), Vector2.ZERO)
	_player.play_skill_use_sound(skill_id, skill_level)
	_player.send_request(SkillPackets.skill_use(skill_id, skill_level, at.x, at.y))
	_teleport_cooldown_until_ms = now_ms + TELEPORT_COOLDOWN_MS
	_teleport_pending = true
	_teleport_target = target


## Where Teleport lands (skills.md 46-48), or null: horizontally range px along [param dx] on the nearer foothold
## within 80 px below or above (ties below); when neither is there it walks back toward the character in growing
## steps (2, 4, 6 … px) for one below (failing past the character), nudged 10 px in when within 5 px of that
## foothold's far end (Phase 4 audit P4-11); up, the foothold below (x, y − range), different from the current one
## and above it; down, the floor at or above (x, y + range), different and not above it. The landing is the
## foothold's height − 1.
func _find_teleport_target(distance: int, dx: int, dy: int) -> Variant:
	var space: PhysicalSpace = _player.controller.space
	var x: int = int(_player.controller.x)
	var y: int = int(_player.controller.y)
	var current: Foothold = _player.controller.foothold
	if dx != 0:
		var tx: int = x + distance * dx
		var below: Array = space.find_foothold_below(tx, y, y + TELEPORT_SEARCH)
		var above: Array = space.find_floor_at_or_above(tx, y, y - TELEPORT_SEARCH)
		if below[0] != null and (above[0] == null or int(below[1]) - y <= y - int(above[1])):
			return Vector2i(tx, int(below[1]) - 1)
		if above[0] != null:
			return Vector2i(tx, int(above[1]) - 1)
		var step: int = TELEPORT_STEP
		while true:
			tx -= step * dx
			step += TELEPORT_STEP
			if (tx - x) * dx < 0:
				return null
			below = space.find_foothold_below(tx, y, y + TELEPORT_SEARCH)
			if below[0] == null:
				continue
			var foothold: Foothold = below[0]
			if dx > 0 and foothold.x2 - tx <= TELEPORT_EDGE:
				tx -= TELEPORT_NUDGE
			elif dx < 0 and tx - foothold.x1 <= TELEPORT_EDGE:
				tx += TELEPORT_NUDGE
			else:
				return Vector2i(tx, int(below[1]) - 1)
			# The nudged x searches again for the foothold below it (P4-14).
			below = space.find_foothold_below(tx, y, y + TELEPORT_SEARCH)
			if below[0] == null:
				return null
			return Vector2i(tx, int(below[1]) - 1)
	if dy < 0:
		var up: Array = space.find_foothold_below(x, y - distance)
		if up[0] != null and up[0] != current and int(up[1]) < y:
			# CW cancels the vertical move when nothing blocks the line from the landing down to the character
			# (IsLineClear; skills.md 47): it lands where it stands.
			if space.find_line_block(x, int(up[1]) - 1, x, y - 1, _player.controller.group).is_empty():
				return Vector2i(x, y - 1)
			return Vector2i(x, int(up[1]) - 1)
		return null
	var down: Array = space.find_floor_at_or_above(x, y + distance)
	if down[0] != null and down[0] != current and int(down[1]) >= y:
		return Vector2i(x, int(down[1]) - 1)
	return null


## Starts a teleport to [param target] (a portal of this map), landing on the next update unless one is
## already waiting or the last ended under [constant TELEPORT_COOLDOWN_MS] ago, or nothing lies below it
## (CUserLocal 0x957B74). Returns true when it started.
func teleport_to(target: PortalData) -> bool:
	if target == null or _teleport_pending or _player.field_time_ms - _teleport_cooldown_until_ms < 0:
		return false
	var landing := Vector2i(target.x, target.y - TELEPORT_DROP)
	if _player.controller.space.find_foothold_below(landing.x, landing.y)[0] == null:
		return false
	_teleport_pending = true
	_teleport_target = landing
	var effects: SpriteAnimationSetData = Assets.basic_effects()
	if effects != null:
		OneShotEffect.play(_player, effects.get_animation(TELEPORT_EFFECT), Vector2.ZERO)
	return true


## Rush's dash (skills.md 25): a dash queue played one step per 30 ms tick. vx = ±trunc(range / 6) px per tick:
## three steps of vx (a floor band of 30 px), then six of vx = trunc(vx × 0.8) (a band of |vx|): ±116 px at range 130,
## ±144 at 150. Every hit is ignored while it runs ([method is_dashing]).
func start_rush_dash(distance: int, facing_left: bool) -> void:
	@warning_ignore("integer_division")
	var vx: int = (-1 if facing_left else 1) * (distance / RUSH_SPEED_DIVISOR)
	_dash_steps.clear()
	for index: int in RUSH_FIRST_STEPS:
		_dash_steps.append(Vector2i(vx, RUSH_FIRST_BAND))
	for index: int in RUSH_SLOW_STEPS:
		vx = int(vx * RUSH_SLOWDOWN)
		_dash_steps.append(Vector2i(vx, absi(vx)))
	_dashing = true


## Whether a Rush dash runs (its steps, and the tick after the last): hits are ignored meanwhile (SetDamaged's
## exit; skills.md 25).
func is_dashing() -> bool:
	return _dashing


## Plays one step of a running Rush dash (skills.md 25): x moves by the step's vx and y follows the nearer floor below
## or above within the step's band (a tie goes below), 1 px over it, x exactly on a foothold chain's end nudged 1 px
## inward; without a floor there (an edge, a gap, a step higher than the band), on an obstacle's rect (the new point,
## M) or at a collision portal the dash ends without moving. Walls aren't tested. The tick after the last step ends
## it. The character is attached to the floor it found (M: CW's foothold resync after the dash isn't traced). True when
## the character moved (the caller shows it there at once).
func step_dash() -> bool:
	if not _dashing:
		return false
	if _dash_steps.is_empty():
		_dashing = false
		return false
	var step: Vector2i = _dash_steps.pop_front()
	var space: PhysicalSpace = _player.controller.space
	var x: int = int(_player.controller.x) + step.x
	var y: int = int(_player.controller.y)
	var below: Array = space.find_foothold_below(x, y, y + step.y)
	var above: Array = space.find_floor_at_or_above(x, y, y - step.y)
	var chosen: Array = []
	if below[0] != null and (above[0] == null or int(below[1]) - y <= y - int(above[1])):
		chosen = below
	elif above[0] != null:
		chosen = above
	if chosen.is_empty() or _blocks_dash(x, int(chosen[1])):
		_dash_steps.clear()
		return false
	var landing: Foothold = chosen[0]
	if landing.prev == null and x == mini(landing.x1, landing.x2):
		x += 1
	elif landing.next == null and x == maxi(landing.x1, landing.x2):
		x -= 1
	_player.controller.place(x, int(chosen[1]), 0.0, 0.0, _player.controller.move_action, landing)
	return true


## Whether a Rush dash step to ([param x], [param y]) stops: on a field obstacle's rect or a collision (touch)
## portal (skills.md 25).
func _blocks_dash(x: int, y: int) -> bool:
	if _player.portals != null and _player.portals.find_touch_portal(x, y) != null:
		return true
	for obstacle: MapObject in obstacles:
		if is_instance_valid(obstacle) and obstacle.get_obstacle_box().has_point(Vector2i(x, y - 1)):
			return true
	return false


## Whether pressing up may enter a portal: alive and no attack or skill animation playing (field.md Portals 1-2;
## the old "on a ladder or rope" check was a misnamed one-time-action check); no foothold is needed.
func can_enter_portal() -> bool:
	return not (
		_player.avatar.is_playing_once() or MoveAction.get_action(_player.controller.move_action) == MoveAction.DEAD
	)


## Uses the portal the character stands on while Up is held, checked every update: key-down events alone miss
## it, since holding left or right stops the OS from repeating Up (live CW enters a portal walked into with Up
## held).
func enter_key_portal() -> void:
	if _player.portals == null or not _player.input.is_held(&"move_up") or not can_enter_portal():
		return
	var portal: PortalData = _player.portals.find_key_portal(int(_player.controller.x), int(_player.controller.y))
	if portal != null:
		_player.portal_entered.emit(portal, false)


## Enters the touch portal the character stands in, if any (0x94DAC6, every update).
func enter_touched_portal() -> void:
	var portal: PortalData = (
		_player.portals.find_touch_portal(int(_player.controller.x), int(_player.controller.y))
		if _player.portals != null
		else null
	)
	# One request per touch: standing on it doesn't ask again (Phase 3 audit FLD-01).
	if portal != null and portal != _touched_portal:
		_player.portal_entered.emit(portal, true)
	_touched_portal = portal


## Lands a pending teleport: the character moves there, stops and falls onto the ground below, shown there
## at once (0x94E5E5; the caller shows it there when this returns true).
func land_teleport() -> bool:
	if not _teleport_pending:
		return false
	_teleport_pending = false
	_teleport_cooldown_until_ms = _player.field_time_ms + TELEPORT_COOLDOWN_MS
	_player.controller.move_to(_teleport_target.x, _teleport_target.y)
	return true
