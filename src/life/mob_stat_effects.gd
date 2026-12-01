## A mob's stat art ([Mob]; decomp/spec/buffs.md "Mob stat effects"): each stat reason's looping skill art on the
## sprite, the mob skills' once-art, the slows' walk speed and Cold Beam's tint, and the running DoTs with their
## numbers.
class_name MobStatEffects
extends RefCounted

## A mob skill's stat reason is its id | level << 16 with ids below this (100-299 live); player skill ids are larger.
const MOB_SKILL_ID_LIMIT: int = 1000
## Cold Beam: its slow tints the mob ice-blue (#0AA8FF; buffs.md 20, how it blends is assumed).
const COLD_BEAM: int = 2201003
const ICE_TINT := Color8(10, 168, 255)


## A running DoT (buffs.md 26): its next number at [member next_ms], then every [member interval_ms], for
## [member ticks_left] more numbers of [member damage].
class Dot:
	var next_ms: int = 0
	var interval_ms: int = 0
	var ticks_left: int = 0
	var damage: int = 0


var _mob: Mob
## Each stat reason's looping skill "mob" effect, on the sprite (decomp/spec/buffs.md "Mob stat effects").
var _stat_effects: Dictionary[int, SpriteAnimationPlayer] = { }
## Mob skill once-art still playing ([method play_mob_skill_once]).
var _once_effects: Array[SpriteAnimationPlayer] = []
## Running DoTs, one per caster and skill: Vector2i(caster id, skill id) → its [Dot].
var _dots: Dictionary[Vector2i, Dot] = { }


func _init(mob: Mob) -> void:
	_mob = mob


## Takes the DoT entries the server set ([param entries]: {"caster_id", "skill_id", "damage", "interval_ms",
## "ticks"}; buffs.md 26): each replaces that caster's DoT of that skill, its first number one interval after
## [param now_ms].
func add_dots(entries: Array, now_ms: int) -> void:
	for entry: Dictionary in entries:
		var dot := Dot.new()
		dot.next_ms = now_ms + int(entry["interval_ms"])
		dot.interval_ms = int(entry["interval_ms"])
		dot.ticks_left = int(entry["ticks"])
		dot.damage = int(entry["damage"])
		_dots[Vector2i(int(entry.get("caster_id", 0)), int(entry["skill_id"]))] = dot
	refresh()


## Drops the DoTs the server ended early ([param pairs]: [caster id, skill id] each).
func remove_dots(pairs: Array) -> void:
	for pair: Array in pairs:
		_dots.erase(Vector2i(int(pair[0]), int(pair[1])))


## Shows each due DoT tick's damage as a number, counting its ticks down; at 0 the entry and its art go.
func tick_dots(now_ms: int) -> void:
	if _dots.is_empty():
		return
	var ended: bool = false
	for key: Vector2i in _dots.keys():
		var dot: Dot = _dots[key]
		if now_ms < dot.next_ms:
			continue
		_mob.damage_shown.emit(dot.damage, DamageNumber.Style.DEALT, _mob.get_damage_number_point(0), false)
		dot.next_ms += dot.interval_ms
		dot.ticks_left -= 1
		if dot.ticks_left <= 0:
			_dots.erase(key)
			ended = true
	if ended:
		refresh()


## Shows a looping effect for each stat reason (and running DoT) whose skill has "mob" art and drops the ones that
## ended. Several overlap without offsets; each follows the mob's frame by its "pos" (1 position, 2 head, 3 body
## center). The slows set the walk speed, and Cold Beam's slow tints the mob ice-blue (buffs.md 20).
func refresh() -> void:
	# The once-art playing (the heal's sparkle) ends at the next stat set or reset (buffs.md "Mob stat effects").
	for once: SpriteAnimationPlayer in _once_effects:
		once.queue_free()
	_once_effects.clear()
	var reasons: Dictionary[int, int] = _get_art_reasons()
	for key: Vector2i in _dots:
		reasons[key.y] = 0
	if _mob.controller != null:
		var attributes: MovementAttributes = _mob.data.create_movement_attributes(_mob.get_speed_change())
		_mob.controller.attributes.walk_speed = attributes.walk_speed
		_mob.controller.attributes.fly_speed = attributes.fly_speed
	# Cold Beam's IndieSlow entry tints the mob only with a value above 0 (buffs.md 20).
	var slows: Dictionary = _mob.temporary.indie.get(TemporaryStats.MOB_INDIE_SLOW, { })
	var iced: bool = slows.has(COLD_BEAM) and int((slows[COLD_BEAM] as Array)[0]) > 0
	if _mob.sprite != null:
		# Only the mob's own frame takes the tint, not the stat art drawn as its children (P4-09).
		_mob.sprite.self_modulate = ICE_TINT if iced else Color.WHITE
	for reason: int in _stat_effects.keys():
		if not reasons.has(reason):
			_stat_effects[reason].queue_free()
			_stat_effects.erase(reason)
	for reason: int in reasons:
		if reason <= 0 or _stat_effects.has(reason):
			continue
		# A mob skill's stat (reason id | level << 16: the buffs 160-167, Weapon Immunity) loops its "mob" art and
		# plays its "mob0"… once (buffs.md 19).
		if is_mob_skill_reason(reason):
			var mob_skill: MobSkillData = Assets.mob_skill(reason & 0xFFFF, reason >> 16)
			if mob_skill != null and mob_skill.mob_effect != null:
				var looped := SpriteAnimationPlayer.new()
				looped.animation = mob_skill.mob_effect
				looped.set_meta(&"pos", mob_skill.mob_effect_pos)
				_mob.sprite.add_child(looped)
				_stat_effects[reason] = looped
			play_mob_skill_once(reason)
			continue
		var skill: SkillData = Assets.skill(reason)
		if skill == null or skill.mob_effect == null:
			continue
		var effect := SpriteAnimationPlayer.new()
		effect.animation = skill.mob_effect
		# A "pre" part plays once first, then the loop (P4-08).
		if skill.mob_effect_pre != null:
			effect.animation = skill.mob_effect_pre
			effect.looping = false
			effect.finished.connect(
				func() -> void:
					effect.looping = true
					effect.animation = skill.mob_effect
					effect.restart(),
				CONNECT_ONE_SHOT,
			)
		effect.set_meta(&"pos", skill.mob_effect_pos)
		_mob.sprite.add_child(effect)
		_stat_effects[reason] = effect
	place()


## The reasons whose art the mob shows: its regular stats' and IndieSlow's (the other indie lists draw none;
## buffs.md 19).
func _get_art_reasons() -> Dictionary[int, int]:
	var reasons: Dictionary[int, int] = { }
	for stat: int in _mob.temporary.regular:
		reasons[int(_mob.temporary.regular[stat][1])] = 0
	for reason: int in (_mob.temporary.indie.get(TemporaryStats.MOB_INDIE_SLOW, { }) as Dictionary):
		reasons[reason] = 0
	return reasons


## Whether stat reason [param reason] is a mob skill's (id | level << 16) rather than a player skill's id.
static func is_mob_skill_reason(reason: int) -> bool:
	return reason >> 16 > 0 and reason & 0xFFFF < MOB_SKILL_ID_LIMIT


## Plays mob skill [param reason]'s once-art ("mob0", "mob1" …; reason id | level << 16) on the mob, each at its
## pos (the heal's sparkles, the area buffs' burst; mobs.md 12).
func play_mob_skill_once(reason: int) -> void:
	var mob_skill: MobSkillData = Assets.mob_skill(reason & 0xFFFF, reason >> 16)
	if mob_skill == null or _mob.sprite == null:
		return
	for index: int in mob_skill.mob_effects_once.size():
		var once := SpriteAnimationPlayer.new()
		once.animation = mob_skill.mob_effects_once[index]
		once.looping = false
		once.finished.connect(
			func() -> void:
				_once_effects.erase(once)
				once.queue_free(),
		)
		once.position = Vector2(_get_pos_point(mob_skill.mob_effects_once_pos[index]))
		_mob.sprite.add_child(once)
		_once_effects.append(once)


## Puts each stat effect on the current frame (in the sprite's space, so it flips with the mob).
func place() -> void:
	for effect: SpriteAnimationPlayer in _stat_effects.values():
		effect.position = Vector2(_get_pos_point(int(effect.get_meta(&"pos", 0))))


## Where art of [param pos] sits on the current frame: 0 / 1 the mob's position, 2 its head, 3 its body center.
func _get_pos_point(pos: int) -> Vector2i:
	var frame: SpriteData = _mob.sprite.get_current_frame() if _mob.sprite != null else null
	match pos:
		2:
			return _mob.head_point
		3:
			if frame != null and BodyAttack.has_frame_bounds(frame):
				var bounds: Rect2i = BodyAttack.get_frame_bounds(frame)
				@warning_ignore("integer_division")
				return (bounds.position + bounds.end) / 2
	return Vector2i.ZERO
