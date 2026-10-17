## The locally controlled character: reads input, runs its movement every tick and draws its avatar.
class_name Player
extends FieldObject

## The character took a hit: show [param value] (0 for a miss) in [param style] at [param at] (field
## coordinates).
signal damage_shown(value: int, style: DamageNumber.Style, at: Vector2i, critical: bool)

## A hit that deals damage shows the "hit" face this long (CUserLocal::SetDamaged 0x9581A9).
const HIT_EXPRESSION_MS: int = 1500

## Avatar parts as [code][category, item id][/code] pairs, body and head first.
@export var look: Array = [["", 2000], ["", 12000], ["Face", 20000], ["Hair", 30000],
		["Coat", 1040002], ["Pants", 1060002], ["Shoes", 1072001]]
## Damage ranges hits are rolled from for now, dealt and taken (stats and damage formulas aren't modelled yet).
@export var test_damage_dealt := Vector2i(10, 60)
@export var test_damage_taken := Vector2i(1, 30)

var controller: PlayerMovementController
var avatar: Avatar
var body_attack := BodyAttack.new()
## The equipped weapon, or null.
var weapon: AvatarPartData
## Updates counted while flashing.
var _flash_ticks: int = 0
## The weapon's afterimage (trails and ranges), or null.
var _afterimage: AfterimageData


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
			if entry[0] == "Weapon":
				weapon = part
				_afterimage = Assets.afterimage(str(part.info.get("afterImage", "")))
	avatar.set_parts(avatar_parts, Assets.avatar_layers())
	avatar.show_move_action(controller.move_action)
	avatar.once_frame_reached.connect(_on_attack_frame)
	_track(controller)


## Runs one logic tick at field time [param now_ms]: attacks [param mobs] while the attack key is held,
## samples the held directions (ignored while an attack plays), moves, then advances the avatar.
func tick(elapsed_ms: int, now_ms: int = 0, mobs: Array[Mob] = []) -> void:
	if Input.is_action_pressed(&"attack"):
		try_attack(now_ms, mobs)
	if avatar.is_playing_once():
		controller.set_input(0, 0)
	else:
		controller.set_input(
				int(Input.is_action_pressed(&"move_right")) - int(Input.is_action_pressed(&"move_left")),
				int(Input.is_action_pressed(&"move_down")) - int(Input.is_action_pressed(&"move_up")))
	controller.work(elapsed_ms)
	avatar.show_move_action(controller.move_action)
	avatar.advance(elapsed_ms, controller.input_y != 0)
	_sync_after_tick()


## Starts a basic attack at [param now_ms] unless one is playing or the character is climbing or dead
## (CUserLocal 0x950921): the mob it reaches takes damage rolled from [member test_damage_dealt] when the swing lands.
func try_attack(now_ms: int, mobs: Array[Mob]) -> void:
	var stance: int = MoveAction.get_action(controller.move_action)
	if avatar.is_playing_once() or controller.ladder_rope != null or stance == MoveAction.DEAD:
		return
	var facing_left: bool = MoveAction.is_facing_left(controller.move_action)
	var swing: CharacterAttack.Swing = CharacterAttack.start(weapon, avatar, shown_position, facing_left,
			stance == MoveAction.PRONE, mobs, ClientRandom.character)
	if swing == null:
		return
	avatar.play_once(swing.action_name, facing_left, swing.delay_scale)
	if swing.target != null:
		# The weapon's knockback chance is rolled for every mob hit (none of the weapons here have one).
		ClientRandom.attacks.next()
		var damage: int = randi_range(test_damage_dealt.x, test_damage_dealt.y)
		swing.target.queue_hit(now_ms + swing.hit_ms, damage, facing_left, swing.hit_effect, swing.hit_offset)


## Where the character's damage numbers show: above the top of its current frame (0x92EC50).
func get_damage_number_point() -> Vector2i:
	return shown_position - Vector2i(0, avatar.get_height())


## Plays the weapon's trail for [param once_action] when it reaches body frame [param index], on the
## character and mirrored with it (mastery set 0 until skills exist).
func _on_attack_frame(once_action: StringName, index: int) -> void:
	if _afterimage == null:
		return
	var trail: SpriteAnimationData = _afterimage.get_trail(0, once_action, index)
	if trail != null:
		OneShotEffect.play(self, trail, Vector2.ZERO, avatar.scale.x < 0.0)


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
	_update_flash()


## Flashes the avatar while invulnerable after a hit (not after a miss, nor while dead); the counter only runs
## while flashing (CUser 0x930B27).
func _update_flash() -> void:
	var dark: bool = false
	if MoveAction.get_action(controller.move_action) != MoveAction.DEAD and body_attack.timer_ms > 0:
		_flash_ticks += 1
		dark = BodyAttack.is_flash_dark(_flash_ticks)
	avatar.modulate = BodyAttack.FLASH_COLOR if dark else Color.WHITE


func _touches_any(area: Rect2i, mob_areas: Array[Rect2i]) -> bool:
	for mob_area: Rect2i in mob_areas:
		if BodyAttack.touches(area, mob_area):
			return true
	return false


## Misses (accuracy against avoidability) aren't modelled yet: every touch hits, for a random amount.
func _on_mob_touched(mob: Mob) -> void:
	body_attack.start_invulnerability(true)
	_show_damage_taken()
	controller.start_alert()
	var knockback: Vector2 = BodyAttack.get_knockback(shown_position, shown_previous, mob.shown_position,
			mob.shown_previous, controller.ladder_rope != null)
	if knockback != Vector2.ZERO:
		controller.add_impact(knockback.x, knockback.y)


## Takes a mob attack that landed (CUserLocal::SetDamaged 0x9581A9 with the attack): ignored while
## invulnerable; otherwise knocked back the way the attack faces (or thrown far by "knockback" attacks) and
## invulnerable for a while. Misses aren't modelled yet: every attack hits, for a random amount.
func take_mob_attack(mob: Mob, hit: MobAttacks.Hit) -> void:
	if not body_attack.is_vulnerable() or MoveAction.get_action(controller.move_action) == MoveAction.DEAD:
		return
	body_attack.start_invulnerability(true)
	_show_damage_taken()
	controller.start_alert()
	OneShotEffect.play(self, hit.attack.hit, Vector2.ZERO, hit.direction > 0)
	if hit.attack.knockback:
		var speed: float = BodyAttack.STRONG_KNOCKBACK_GROUND if controller.foothold != null 				else BodyAttack.STRONG_KNOCKBACK_AIR
		controller.add_impact(-speed if mob.shown_position.x > shown_position.x else speed, 0.0)
	else:
		controller.add_impact(BodyAttack.KNOCKBACK_SPEED * hit.direction, -BodyAttack.KNOCKBACK_SPEED)


## Rolls the damage of a hit taken from [member test_damage_taken] and shows it, with the "hit" face.
func _show_damage_taken() -> void:
	avatar.set_expression(FaceExpression.HIT, HIT_EXPRESSION_MS)
	damage_shown.emit(randi_range(test_damage_taken.x, test_damage_taken.y), DamageNumber.Style.TAKEN,
			get_damage_number_point(), false)


func _unhandled_input(event: InputEvent) -> void:
	if controller != null and event.is_action_pressed(&"jump", true):
		controller.press_jump()
		get_viewport().set_input_as_handled()
