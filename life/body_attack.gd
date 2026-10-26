## Touch damage from mobs: when the character's body touches a mob that attacks by touch, it is knocked back and
## cannot be touched again for a while.
##
## The clients test once per update with the positions drawn in the latest frame (each object's shown position
## and the one of the frame before, so a fast mover sweeps the gap): v83 CUserLocal::Update 0x94A144 and
## SetDamaged 0x9581A9, alpha CUserLocal::Update 0x53E6E0 and SetDamaged 0x5430A0. Classic World (0x142939E60)
## sweeps only the character; the mob's rect is its current frame's ([method Mob.get_touch_areas]).
class_name BodyAttack
extends RefCounted

## Invulnerability after a touch (the default of [member invulnerable_ms]): positive after damage, negative
## after a miss; it moves to zero by [constant TIMER_STEP_MS] every update, and touches are only tested at zero.
const INVULNERABLE_MS: int = 1500
const TIMER_STEP_MS: int = 30
## Knockback impulse in px/s: away horizontally, and up.
const KNOCKBACK_SPEED: float = 270.0
## Attacks with "knockback" throw sideways this fast instead (standing / in the air), away from the mob.
const STRONG_KNOCKBACK_GROUND: float = 1900.0
const STRONG_KNOCKBACK_AIR: float = 900.0
## Character body while standing and while lying prone, facing left (mirrored when facing right).
const STAND_BODY := Rect2i(-22, -65, 44, 65)
const PRONE_BODY := Rect2i(-46, -31, 46, 31)
## A mob's frame bounds are shrunk by these margins (but never past its center) before testing.
const MOB_INSET_LEFT: int = 25
const MOB_INSET_TOP: int = 30
const MOB_INSET_RIGHT: int = 25
const MOB_INSET_BOTTOM: int = 10

## While invulnerable after a hit (not a miss) the character is drawn darkened (0xFF808080) on the updates
## where its flash counter, advanced on each such update, is below FLASH_DARK_TICKS modulo FLASH_PERIOD_TICKS
## (CUser 0x930B27).
const FLASH_COLOR := Color8(0x80, 0x80, 0x80)
const FLASH_PERIOD_TICKS: int = 4
const FLASH_DARK_TICKS: int = 2

var timer_ms: int = 0
## How long a hit makes the character invulnerable. Classic World keeps it in CWvsContext +0x33B8 (1500 by
## default), where item potentials and the GM command /sethitavoidperiod change it.
var invulnerable_ms: int = INVULNERABLE_MS


## Returns true when the character is drawn dark at flash counter [param counter].
static func is_flash_dark(counter: int) -> bool:
	return counter % FLASH_PERIOD_TICKS < FLASH_DARK_TICKS


## Returns true while touches are tested.
func is_vulnerable() -> bool:
	return timer_ms == 0


## Starts the invulnerability after a touch that dealt damage ([param damaged]) or missed.
func start_invulnerability(damaged: bool) -> void:
	timer_ms = invulnerable_ms if damaged else -invulnerable_ms


## Counts the invulnerability down; call at the end of every update.
func update() -> void:
	if timer_ms > 0:
		timer_ms = maxi(timer_ms - TIMER_STEP_MS, 0)
	elif timer_ms < 0:
		timer_ms = mini(timer_ms + TIMER_STEP_MS, 0)


## Returns the character's touch area for [param move_action], swept from [param shown_previous] to
## [param shown]; a transformation's frame box ([param morph_box], unflipped) replaces the standard body.
static func get_character_area(
	move_action: int,
	shown: Vector2i,
	shown_previous: Vector2i,
	morph_box: Rect2i = Rect2i(),
) -> Rect2i:
	var body: Rect2i = PRONE_BODY if MoveAction.get_action(move_action) == MoveAction.PRONE else STAND_BODY
	if morph_box.size != Vector2i.ZERO:
		body = morph_box
	if not MoveAction.is_facing_left(move_action):
		body = _mirror(body)
	return Rect2i(body.position + shown, body.size).merge(Rect2i(body.position + shown_previous, body.size))


## Returns a mob's touch area from its frame [param bounds] (WZ "lt"/"rb", drawn facing left), swept from
## [param shown_previous] to [param shown] and shrunk toward its center (0x664559 and 0x678C77).
static func get_mob_area(bounds: Rect2i, facing_left: bool, shown: Vector2i, shown_previous: Vector2i) -> Rect2i:
	var swept: Rect2i = get_mob_part_area(bounds, facing_left, shown, shown_previous)
	var left: int = swept.position.x
	var top: int = swept.position.y
	var right: int = swept.end.x
	var bottom: int = swept.end.y
	# Integer halves truncate toward zero, like the client.
	@warning_ignore("integer_division")
	var center_x: int = (left + right) / 2
	@warning_ignore("integer_division")
	var center_y: int = (top + bottom) / 2
	var inner_left: int = mini(left + MOB_INSET_LEFT, center_x - 1)
	var inner_top: int = mini(top + MOB_INSET_TOP, center_y - 1)
	var inner_right: int = maxi(right - MOB_INSET_RIGHT, center_x + 1)
	var inner_bottom: int = maxi(bottom - MOB_INSET_BOTTOM, center_y + 1)
	return Rect2i(inner_left, inner_top, inner_right - inner_left, inner_bottom - inner_top)


## Returns the touch area of one of a mob's extra frame rects (WZ "rect/<n>", drawn facing left): swept like the
## body but not shrunk (0x664699).
static func get_mob_part_area(part: Rect2i, facing_left: bool, shown: Vector2i, shown_previous: Vector2i) -> Rect2i:
	if not facing_left:
		part = _mirror(part)
	return Rect2i(part.position + shown, part.size).merge(Rect2i(part.position + shown_previous, part.size))


## Whether [param frame] has bounds (its "lt" and "rb").
static func has_frame_bounds(frame: SpriteData) -> bool:
	return frame.properties.has("lt") and frame.properties.has("rb")


## The bounds of [param frame] (its "lt" to "rb", facing left), or an empty rect at the origin without them.
static func get_frame_bounds(frame: SpriteData) -> Rect2i:
	if not has_frame_bounds(frame):
		return Rect2i()
	var top_left: Vector2i = frame.get_property("lt")
	return Rect2i(top_left, (frame.get_property("rb") as Vector2i) - top_left)


## Returns the extra body rects of [param frame] (WZ "rect/0", "rect/1"... up to the first gap, facing left); a
## part without bounds is an empty rect (0x40C831).
static func get_frame_parts(frame: SpriteData) -> Array[Rect2i]:
	var parts: Array[Rect2i] = []
	var listed: Dictionary = frame.get_property("rect", { })
	while listed.has(str(parts.size())):
		var part: Dictionary = listed[str(parts.size())]
		var top_left: Vector2i = part.get("lt", Vector2i.ZERO)
		var bottom_right: Vector2i = part.get("rb", Vector2i.ZERO)
		parts.append(Rect2i(top_left, bottom_right - top_left))
	return parts


## Returns true when two touch areas overlap (touching edges don't count).
static func touches(character_area: Rect2i, mob_area: Rect2i) -> bool:
	return character_area.intersects(mob_area)


## Returns the knockback impulse for a touch: away from the mob's motion relative to the character since the
## frame before (to the right when neither moved). v83 gives none while climbing upwards; Classic World's touch
## has no such case (0x142939E60).
static func get_knockback(
	character_shown: Vector2i,
	character_previous: Vector2i,
	mob_shown: Vector2i,
	mob_previous: Vector2i,
	climbing: bool,
) -> Vector2:
	if climbing and not ClientRules.classic_world and character_shown.y - character_previous.y < 0:
		return Vector2.ZERO
	var relative: int = (mob_shown.x - mob_previous.x) - (character_shown.x - character_previous.x)
	return Vector2(KNOCKBACK_SPEED if relative >= 0 else -KNOCKBACK_SPEED, -KNOCKBACK_SPEED)


static func _mirror(rect: Rect2i) -> Rect2i:
	return Rect2i(-rect.end.x, rect.position.y, rect.size.x, rect.size.y)
