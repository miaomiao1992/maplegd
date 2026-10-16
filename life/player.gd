## The locally controlled character: reads input, runs its movement every tick and draws its avatar.
class_name Player
extends FieldObject

## Avatar parts as [code][category, item id][/code] pairs, body and head first.
@export var look: Array = [["", 2000], ["", 12000], ["Face", 20000], ["Hair", 30000],
		["Coat", 1040002], ["Pants", 1060002], ["Shoes", 1072001]]

var controller: PlayerMovementController
var avatar: Avatar
var body_attack := BodyAttack.new()


## Creates the controller in [param space] and stands the character at ([param x], [param y]), dropping it
## onto the foothold below.
func spawn(space: PhysicalSpace, x: int, y: int) -> void:
	controller = PlayerMovementController.new(space)
	var below: Array = space.find_foothold_below(x, y)
	controller.place(x, below[1] if below[0] != null else y, 0.0, 0.0, 0, below[0])
	avatar = Avatar.new()
	add_child(avatar)
	var avatar_parts: Array[AvatarPartData] = []
	for entry: Array in look:
		var part: AvatarPartData = Assets.avatar_part(entry[0], entry[1])
		if part != null:
			avatar_parts.append(part)
	avatar.set_parts(avatar_parts, Assets.avatar_layers())
	avatar.show_move_action(controller.move_action)
	_track(controller)


## Runs one logic tick: samples the held directions, moves, then advances the avatar.
func tick(elapsed_ms: int) -> void:
	controller.set_input(
			int(Input.is_action_pressed(&"move_right")) - int(Input.is_action_pressed(&"move_left")),
			int(Input.is_action_pressed(&"move_down")) - int(Input.is_action_pressed(&"move_up")))
	controller.work(elapsed_ms)
	avatar.show_move_action(controller.move_action)
	avatar.advance(elapsed_ms, controller.input_y != 0)
	_sync_after_tick()


## Tests whether the character touches one of [param mobs] and gets knocked back, then counts the
## invulnerability down; call after [method tick].
func check_mob_touch(mobs: Array[Mob]) -> void:
	if body_attack.is_vulnerable() and MoveAction.get_action(controller.move_action) != MoveAction.DEAD:
		var area: Rect2i = BodyAttack.get_character_area(controller.move_action, shown_position, shown_previous)
		for mob: Mob in mobs:
			if mob.has_body_attack() and _touches_any(area, mob.get_touch_areas()):
				_on_mob_touched(mob)
				break
	body_attack.update()
	controller.count_down_alert()


func _touches_any(area: Rect2i, mob_areas: Array[Rect2i]) -> bool:
	for mob_area: Rect2i in mob_areas:
		if BodyAttack.touches(area, mob_area):
			return true
	return false


## Damage and misses (accuracy against avoidability) aren't modelled yet: every touch hits.
func _on_mob_touched(mob: Mob) -> void:
	body_attack.start_invulnerability(true)
	controller.start_alert()
	var knockback: Vector2 = BodyAttack.get_knockback(shown_position, shown_previous, mob.shown_position,
			mob.shown_previous, controller.ladder_rope != null)
	if knockback != Vector2.ZERO:
		controller.add_impact(knockback.x, knockback.y)


## Takes a mob attack that landed (CUserLocal::SetDamaged 0x9581A9 with the attack): ignored while
## invulnerable; otherwise knocked back the way the attack faces (or thrown far by "knockback" attacks) and
## invulnerable for a while. Damage isn't modelled yet: every attack hits.
func take_mob_attack(mob: Mob, hit: MobAttacks.Hit) -> void:
	if not body_attack.is_vulnerable() or MoveAction.get_action(controller.move_action) == MoveAction.DEAD:
		return
	body_attack.start_invulnerability(true)
	controller.start_alert()
	OneShotEffect.play(self, hit.attack.hit, Vector2.ZERO, hit.direction > 0)
	if hit.attack.knockback:
		var speed: float = BodyAttack.STRONG_KNOCKBACK_GROUND if controller.foothold != null 				else BodyAttack.STRONG_KNOCKBACK_AIR
		controller.add_impact(-speed if mob.shown_position.x > shown_position.x else speed, 0.0)
	else:
		controller.add_impact(BodyAttack.KNOCKBACK_SPEED * hit.direction, -BodyAttack.KNOCKBACK_SPEED)


func _unhandled_input(event: InputEvent) -> void:
	if controller != null and event.is_action_pressed(&"jump", true):
		controller.press_jump()
		get_viewport().set_input_as_handled()
