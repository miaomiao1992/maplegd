## A mob in the field. Like the v83 client it keeps two copies of its movement: [member controller] runs the
## AI ahead in chunks of about a second, recording what it did, and [member playback] (the one drawn and
## touched) plays that recording back tick by tick. A new chunk is simulated when the playback runs out and
## the server has answered the previous one. Attacks and other actions start right away: the drawn copy is
## cut short and the AI copy restarts from it, holding still for the action.
##
## A mob is a scene per template ([MobSceneBuilder]) holding the template's info, attacks and skills and, in its
## [code]AnimationPlayer[/code], its animations frame by frame; [method get_template] reads them back as the
## [MobData] the mob runs on. A map places instances of it; each placement is a spawn point (mirrored, it faces
## right). The server spawns, controls and kills mobs ([GameServer]); this client copy moves and attacks while
## the server lets this client control it, sending its moves as [Packet] messages.
class_name Mob
extends FieldObject

## The mob's death animation finished; it should leave the field.
signal died
## A hit landed: show [param value] (0 for a miss) in [param style] at [param at] (field coordinates).
signal damage_shown(value: int, style: DamageNumber.Style, at: Vector2i, critical: bool)

## Server answer states (CMob +0x130): a move was sent and is unanswered, or the server answered and allows or
## refuses an attack next.
enum MoveState {
	SENT = 2,
	ANSWERED = 3,
	ATTACK_ALLOWED = 4,
}

## A mob skill's stat reason is its id | level << 16 with ids below this (100-299 live); player skill ids are larger.
const MOB_SKILL_ID_LIMIT: int = 1000
## Cold Beam: its slow tints the mob ice-blue (#0AA8FF; buffs.md 20, how it blends is assumed).
const COLD_BEAM: int = 2201003
const ICE_TINT := Color8(10, 168, 255)
## A move asks to be allowed to attack next this often (in percent) while chasing (0x66B6FC).
const ATTACK_REQUEST_CHANCE: int = 70

## Mob action names by move action.
const ANIMATIONS: Dictionary = {
	MoveAction.WALK: &"move",
	MoveAction.STAND: &"stand",
	MoveAction.JUMP: &"jump",
	MoveAction.FLY: &"fly",
}
## Frames advance by this much every tick (CMob 0x666205).
const FRAME_STEP_MS: int = 30
## Damage numbers show this far above the mob's head, each further line of a multi-line hit higher still
## (0x6691D3).
const DAMAGE_NUMBER_RAISE: int = 15
## A regenerating mob (appear type −2, without a "regen" object) fades in linearly over this long, dealing no
## touch damage meanwhile (mobs.md 3; a live CW video measured about 750 ms).
const FADE_IN_MS: int = 800
## [method spawn]'s y when the mob stands on its foothold.
const NO_Y: int = -0x80000000
const DAMAGE_LINE_SPACING: int = 30
const ANIMATION_PLAYER_NAME: StringName = &"AnimationPlayer"
## The property the animations key each frame's properties ("lt", "rb", "head", "a0", ...) on.
const FRAME_PROPERTIES_PATH: NodePath = ^".:frame_properties"
## Enemy Info's bits (ui-windows.md 73b).
const NAME_INFO_BIT: int = 1
const HP_INFO_BIT: int = 2

## Templates read back from mob scenes, by scene file.
static var _templates: Dictionary = { }

## The mob template (its "Mob/<id>.img").
@export var template_id: int
@export_group("Template")
## The template's "info" properties (e.g. "speed", "flySpeed", "level"), keyed by WZ name.
@export var info: Dictionary = { }
## Attacks in order ("attack1", "attack2", ...), with their effect animations.
@export var attack_data: Array[MobAttackData] = []
## Skills the template can be asked to use ("info/skill").
@export var skills: Array[MobSkillEntry] = []
@export_group("Placement")
## Index of the placement within its map (the map's "life/<id>").
@export var spawn_id: int
## The placement's own height (WZ "y"), a little above the ground; the mob spawns on the ground at the node's
## position (WZ "cy").
@export var spawn_y: int
## Foothold the mob spawns on (WZ "fh").
@export var foothold_id: int
## The placement's roaming range (WZ "rx0", "rx1"; kept with the map, mobs don't use it).
@export var range_left: int
@export var range_right: int
## Respawn delay in seconds (WZ "mobTime").
@export var respawn_time: int
## Hidden spawns aren't spawned (WZ "hide").
@export var spawn_hidden: bool

## The frame keyed last when an animation of the AnimationPlayer plays (in the editor).
var frame_properties: Dictionary = { }

var data: MobData
var controller: MobMovementController
var playback: MovementController
var sprite: SpriteAnimationPlayer
var move_state: MoveState = MoveState.ANSWERED
## The mob's object id in the field (the server's).
var object_id: int = 0
## Sends a message to the server (set by the field).
var send_message: Callable
## Whether this client runs the mob's AI (the server's control level 1 or 2); otherwise it only plays the moves
## the server relays (mobs.md 6, 9, 11). Mobs outside a field run their AI.
var controlled: bool = true
## MP as the server last reported it.
var mp: int = 0
## Skill the server asked the mob to use (CMob +324), or null.
var pending_skill: MobSkillData
## Current action (CMob +0x3C0): -1 while just moving, attacks from [constant MobAttacks.ATTACK_ACTION].
var action: int = -1
var attacks := MobAttacks.new()
## Buffs and debuffs on the mob, as the server set them (the damage formulas read the indie lists).
var temporary := TemporaryStats.for_mob()
## The local character's id (Disorder by it stops this client's mobs chasing it; set by the field).
static var local_character_id: int = 0
## Each stat reason's looping skill "mob" effect, on the sprite (decomp/spec/buffs.md "Mob stat effects").
var _stat_effects: Dictionary[int, SpriteAnimationPlayer] = { }
## Mob skill once-art still playing ([method play_mob_skill_once]).
var _once_effects: Array[SpriteAnimationPlayer] = []
## Running DoTs, one per caster and skill: Vector2i(caster id, skill id) → its [Dot].
var _dots: Dictionary[Vector2i, Dot] = { }

var _facing_left: bool = false
## Skill entry of the skill action being sent, and the field time.
var _used_skill: MobSkillEntry
var _field_time_ms: int = 0
## Effect of the current attack or skill, shown at [member _effect_due_ms] (-1 when none is waiting).
var _effect: SpriteAnimationData
var _effect_due_ms: int = -1
var _effect_mirrored: bool = false
## Sprites of the projectiles in flight.
var _bullet_views: Dictionary = { }
var _animation: SpriteAnimationData
var _frame: int = 0
var _frame_left_ms: int = 0
## Hits waiting to land, and when the mob may react to a hit again (CMob +243).
var _hits: Array[QueuedHit] = []
var _hit_until_ms: int = 0
## True once killed: only the death animation still plays.
var _dead: bool = false
## True once the server killed the mob: it dies when the hits still waiting to land have landed.
var _killed: bool = false
## True while a revived mob waits, hidden, for its parent's death to end.
var _held: bool = false
## How far a fade-in has come, in ms (negative when not fading in).
var _fade_in_ms: int = -1
## The over-head HP gauge, made when the mob spawns (placed mobs freed unspawned never make one).
var _hp_gauge: MobHpGauge
## The name tag with its level badge, built on the first HP indicator.
var _name_tag: MobNameTag
## The shown frame's "head" point relative to the mob, facing left (frames without one keep the last).
var _head := Vector2i.ZERO
var _placed_facing_right: bool = false
## Classic World: no attack or skill starts before this field time (0 for no wait; CMob +3208), and when each
## attack action may start again (its cooltime; CMob +3128).
var _attack_wait_until_ms: int = 0
var _cooltimes: Dictionary = { }


## A running DoT (buffs.md 26): its next number at [member next_ms], then every [member interval_ms], for
## [member ticks_left] more numbers of [member damage].
class Dot:
	var next_ms: int = 0
	var interval_ms: int = 0
	var ticks_left: int = 0
	var damage: int = 0


## A hit from the character waiting to land at [member due_ms] (CMob damage list, 0x66B05E).
class QueuedHit:
	var due_ms: int = 0
	var damage: int = 0
	var attacker_facing_left: bool = false
	## How the hit pushes the mob ([constant MobMovementController.HIT_KNOCKBACKS]).
	var knockback_type: int = 1
	## A skill's hit animations, shown instead of [member effect] (layers played together).
	var animations: Array = []
	## Which line of the attack's damage this is: its number shows that many lines higher.
	var line: int = 0
	## Hit effect (in Character/Afterimage/hit.img) and where it struck relative to the mob's shown position.
	var effect: String = ""
	var offset := Vector2i.ZERO
	var critical: bool = false
	## The hit's sound: the skill's "Hit", else (empty) the mob's "Damage" (audio.md 14).
	var sound: String = ""
	## A marker-48 skill's hit that didn't miss shows no number (animation-and-effects.md 18a).
	var no_number: bool = false
	## A Rush push's goal x ([constant CharacterAttack.NO_PUSH_TARGET] for none).
	var push_to_x: int = CharacterAttack.NO_PUSH_TARGET
	## Another player's hit (remote-players.md 20): it shows (effect, sound, number, hit reaction) but neither
	## provokes the mob nor moves it (its controller's movement relay does).
	var remote: bool = false


## Forgets the built templates (at a field change, with the asset cache's field entries).
static func clear_templates() -> void:
	_templates.clear()


## The template this mob scene holds, with its animations read back from the AnimationPlayer (built once per
## scene file).
func get_template() -> MobData:
	if _templates.has(scene_file_path) and not scene_file_path.is_empty():
		return _templates[scene_file_path]
	var template := MobData.new()
	template.id = template_id
	template.info = info
	template.attacks = attack_data
	template.skills = skills
	var player := get_node_or_null(NodePath(ANIMATION_PLAYER_NAME)) as AnimationPlayer
	for animation_name: StringName in player.get_animation_list() if player != null else PackedStringArray():
		template.animations[animation_name] = SpriteAnimationBaker.unbake(
			player.get_animation(animation_name),
			FRAME_PROPERTIES_PATH,
		)
	if not scene_file_path.is_empty():
		_templates[scene_file_path] = template
	return template


## Whether the placement mirrors the mob (its node is mirrored until it spawns).
func is_placed_facing_right() -> bool:
	return scale.x < 0.0 or _placed_facing_right


## The placement as the map's [LifeData].
func to_life_data() -> LifeData:
	var life := LifeData.new()
	life.id = spawn_id
	life.type = LifeData.Type.MOB
	life.template_id = template_id
	life.x = roundi(position.x)
	life.y = spawn_y
	life.cy = roundi(position.y)
	life.foothold_id = foothold_id
	life.flipped = is_placed_facing_right()
	life.range_left = range_left
	life.range_right = range_right
	life.respawn_time = respawn_time
	life.hidden = spawn_hidden
	return life


## Spawns mob [param mob_data] on [param foothold] at [param x], [param y] (on the foothold when
## [constant NO_Y]) in [param space] (a scene's own template is [method get_template]). A non-boss mob gets the
## home [param home] on [param home_foothold] only when both are set (mobs.md 4).
func spawn(
	mob_data: MobData,
	space: PhysicalSpace,
	x: int,
	foothold: Foothold,
	flipped: bool,
	y: int = NO_Y,
	home := Vector2i.ZERO,
	home_foothold: Foothold = null,
) -> void:
	data = mob_data
	_placed_facing_right = is_placed_facing_right()
	scale.x = 1.0
	# The scene's preview sprite and animations step aside for the frames the mob shows itself; out of the tree and
	# unused, they're freed at once (queued, they lingered as orphans until the frame ended; P4-25).
	for child: Node in get_children():
		if child.name == StringName(SpriteAnimationBaker.SPRITE_PATH) or child.name == ANIMATION_PLAYER_NAME:
			remove_child(child)
			child.free()
	mp = int(data.get_info("maxMP", 0))
	controller = MobMovementController.new(space)
	controller.setup(
		data.get_move_ability(),
		foothold.group if foothold != null else 0,
		data.create_movement_attributes(),
	)
	if y == NO_Y:
		y = foothold.height_at(clampi(x, foothold.x1, foothold.x2)) if foothold != null and foothold.is_floor() else 0
	controller.place(x, y, 0.0, 0.0, int(not flipped), foothold)
	if home != Vector2i.ZERO and home_foothold != null and int(data.get_info("boss", 0)) == 0:
		controller.set_home(home, home_foothold)
	controller.path = MovePath.new()
	controller.path.begin(x, y, 0, 0)
	playback = MovementController.new(space)
	playback.place(x, y, 0.0, 0.0, controller.move_action, foothold)
	playback.path = MovePath.new()
	playback.path.begin(x, y, 0, 0)
	sprite = SpriteAnimationPlayer.new()
	sprite.autoplay = false
	add_child(sprite)
	_hp_gauge = MobHpGauge.new()
	add_child(_hp_gauge)
	_facing_left = MoveAction.is_facing_left(playback.move_action)
	_set_animation(_move_animation())
	_track(playback)


## Makes the mob chase [param player] (the server lets it attack once the player attacked it, or when it attacks
## on sight).
func provoke(player: Player) -> void:
	if not _drops_chase(player):
		controller.set_target(player.controller)


## Whether this client controls the mob and the local character put Disorder on it (not a boss): the mob doesn't
## chase it, so it wanders and picks no attacks; touch damage still applies (buffs.md 24).
func is_disordered() -> bool:
	return (
		controlled and int(data.get_info("boss", 0)) == 0 and temporary.get_reason(TemporaryStats.MOB_DISORDER) != 0
		and int(temporary.extras.get(TemporaryStats.MOB_DISORDER, 0)) == local_character_id
	)


## Whether the mob won't chase [param player]: Disorder from the local character, or (controlled here) the player in
## Dark Sight (combat.md 30: a locally controlled mob drops a player in Dark Sight as its chase target, so it picks
## no attacks either).
func _drops_chase(player: Player) -> bool:
	return is_disordered() or (controlled and player != null and player.is_in_dark_sight())


## Whether a Stun or Freeze holds the mob (buffs.md 21).
## Whether it was killed (playing its death or gone).
func is_dead() -> bool:
	return _dead


func is_stunned() -> bool:
	return temporary.has_stat(TemporaryStats.MOB_STUN) or temporary.has_stat(TemporaryStats.MOB_FREEZE)


## The mob's speed change from its slows (buffs.md 17, 22): Speed 18's n, or −max(IndieSlow) when that is stronger.
func get_speed_change() -> int:
	var change: int = temporary.get_n(TemporaryStats.MOB_SPEED) if temporary.has_stat(TemporaryStats.MOB_SPEED) else 0
	var slow: int = 0
	for entry: Variant in (temporary.indie.get(TemporaryStats.MOB_INDIE_SLOW, { }) as Dictionary).values():
		slow = maxi(slow, int((entry as Array)[0]))
	return mini(change, -slow)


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
	refresh_stat_effects()


## Drops the DoTs the server ended early ([param pairs]: [caster id, skill id] each).
func remove_dots(pairs: Array) -> void:
	for pair: Array in pairs:
		_dots.erase(Vector2i(int(pair[0]), int(pair[1])))


## Shows each due DoT tick's damage as a number, counting its ticks down; at 0 the entry and its art go.
func _tick_dots(now_ms: int) -> void:
	if _dots.is_empty():
		return
	var ended: bool = false
	for key: Vector2i in _dots.keys():
		var dot: Dot = _dots[key]
		if now_ms < dot.next_ms:
			continue
		damage_shown.emit(dot.damage, DamageNumber.Style.DEALT, get_damage_number_point(0), false)
		dot.next_ms += dot.interval_ms
		dot.ticks_left -= 1
		if dot.ticks_left <= 0:
			_dots.erase(key)
			ended = true
	if ended:
		refresh_stat_effects()


## Shows a looping effect for each stat reason (and running DoT) whose skill has "mob" art and drops the ones that
## ended. Several overlap without offsets; each follows the mob's frame by its "pos" (1 position, 2 head, 3 body
## center). The slows set the walk speed, and Cold Beam's slow tints the mob ice-blue (buffs.md 20).
func refresh_stat_effects() -> void:
	# The once-art playing (the heal's sparkle) ends at the next stat set or reset (buffs.md "Mob stat effects").
	for once: SpriteAnimationPlayer in _once_effects:
		once.queue_free()
	_once_effects.clear()
	var reasons: Dictionary[int, int] = _get_art_reasons()
	for key: Vector2i in _dots:
		reasons[key.y] = 0
	if controller != null:
		var attributes: MovementAttributes = data.create_movement_attributes(get_speed_change())
		controller.attributes.walk_speed = attributes.walk_speed
		controller.attributes.fly_speed = attributes.fly_speed
	# Cold Beam's IndieSlow entry tints the mob only with a value above 0 (buffs.md 20).
	var slows: Dictionary = temporary.indie.get(TemporaryStats.MOB_INDIE_SLOW, { })
	var iced: bool = slows.has(COLD_BEAM) and int((slows[COLD_BEAM] as Array)[0]) > 0
	if sprite != null:
		# Only the mob's own frame takes the tint, not the stat art drawn as its children (P4-09).
		sprite.self_modulate = ICE_TINT if iced else Color.WHITE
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
				sprite.add_child(looped)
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
		sprite.add_child(effect)
		_stat_effects[reason] = effect
	_place_stat_effects()


## The reasons whose art the mob shows: its regular stats' and IndieSlow's (the other indie lists draw none;
## buffs.md 19).
func _get_art_reasons() -> Dictionary[int, int]:
	var reasons: Dictionary[int, int] = { }
	for stat: int in temporary.regular:
		reasons[int(temporary.regular[stat][1])] = 0
	for reason: int in (temporary.indie.get(TemporaryStats.MOB_INDIE_SLOW, { }) as Dictionary):
		reasons[reason] = 0
	return reasons


## Whether stat reason [param reason] is a mob skill's (id | level << 16) rather than a player skill's id.
static func is_mob_skill_reason(reason: int) -> bool:
	return reason >> 16 > 0 and reason & 0xFFFF < MOB_SKILL_ID_LIMIT


## Plays mob skill [param reason]'s once-art ("mob0", "mob1" …; reason id | level << 16) on the mob, each at its
## pos (the heal's sparkles, the area buffs' burst; mobs.md 12).
func play_mob_skill_once(reason: int) -> void:
	var mob_skill: MobSkillData = Assets.mob_skill(reason & 0xFFFF, reason >> 16)
	if mob_skill == null or sprite == null:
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
		sprite.add_child(once)
		_once_effects.append(once)


## The server's damage on the mob (MOB_DAMAGED): a negative one is a heal, its amount in blue; 0 shows "Miss".
func show_server_damage(damage: int) -> void:
	if damage < 0:
		damage_shown.emit(-damage, DamageNumber.Style.HEALED, get_damage_number_point(0), false)
	else:
		damage_shown.emit(damage, DamageNumber.Style.DEALT, get_damage_number_point(0), false)


## Puts each stat effect on the current frame (in the sprite's space, so it flips with the mob).
func _place_stat_effects() -> void:
	for effect: SpriteAnimationPlayer in _stat_effects.values():
		effect.position = Vector2(_get_pos_point(int(effect.get_meta(&"pos", 0))))


## Where art of [param pos] sits on the current frame: 0 / 1 the mob's position, 2 its head, 3 its body center.
func _get_pos_point(pos: int) -> Vector2i:
	var frame: SpriteData = sprite.get_current_frame() if sprite != null else null
	match pos:
		2:
			return _head
		3:
			if frame != null and frame.properties.has("lt") and frame.properties.has("rb"):
				@warning_ignore("integer_division")
				return ((frame.get_property("lt") as Vector2i) + (frame.get_property("rb") as Vector2i)) / 2
	return Vector2i.ZERO


## The server killed the mob (MOB_LEAVE_FIELD, dead type 1): it dies once the hits still waiting to land have
## landed, right away when none are.
func kill() -> void:
	_killed = true
	if _hits.is_empty() and not _dead:
		_die()


## The server's answer to the last move (MOB_CTRL_ACK, 0x66C23B): whether the mob may attack next, its MP, and
## a skill to use ([param skill_id] 0 keeps the pending one).
func receive_answer(attack_allowed: bool, new_mp: int, skill_id: int, skill_level: int) -> void:
	move_state = MoveState.ATTACK_ALLOWED if attack_allowed else MoveState.ANSWERED
	mp = new_mp
	if skill_id > 0:
		var skill: MobSkillData = Assets.mob_skill(skill_id, skill_level)
		if skill != null:
			pending_skill = skill


## Takes or gives up control of the mob (MOB_CHANGE_CONTROLLER). Taking it over, the AI copy starts from where
## the drawn copy is.
func set_controlled(value: bool) -> void:
	if value and not controlled:
		controller.place(roundi(playback.x), roundi(playback.y), 0.0, 0.0, playback.move_action, playback.foothold)
		controller.path = MovePath.new()
		controller.path.begin(roundi(playback.x), roundi(playback.y), 0, 0)
		move_state = MoveState.ANSWERED
	controlled = value


## Plays a move the server relayed from the mob's controller: its path, and the action it carries.
func receive_move(sent_action: int, path: Array) -> void:
	playback.path.queue(path)
	# A stunned or frozen mob's attack and skill actions are dropped (buffs.md 21).
	if is_stunned() and sent_action >= MobAttacks.ATTACK_ACTION:
		return
	if sent_action >= 0 and not _dead:
		_start_action(sent_action, is_facing_left())


## Shows an HP indicator of [param percent] (MOB_HP_INDICATOR), queued behind the others; bosses ignore it
## (mobs.md 13). The first one builds the name tag (ui-drawing.md "Mobs"), unless the mob is hideName.
func show_hp_indicator(percent: int) -> void:
	if _hp_gauge == null or data == null or int(data.get_info("boss", 0)) != 0:
		return
	_hp_gauge.add_indicator(percent, _field_time_ms)
	if _name_tag == null and int(data.get_info("hideName", 0)) == 0:
		# The scene's template doesn't keep the name; the mob's data does.
		var named: MobData = Assets.mob(template_id)
		_name_tag = MobNameTag.create(
			named.mob_name if named != null else data.mob_name,
			MobNameTag.get_badge_level(data, template_id),
		)
		_name_tag.visible = false
		add_child(_name_tag)


## The gauge over the body (its top center − (26, 30)) and the tag under the feet, while the indicators keep them
## alive, each only while Enemy Info has its bit (ui-windows.md 73b: 1 Name, 2 HP, 3 both; read every frame).
func _show_mob_info() -> void:
	var alive: bool = _hp_gauge.is_alive()
	var mob_info: int = GameOptions.get_options().get_value("mob_info")
	_hp_gauge.visible = alive and mob_info & HP_INFO_BIT != 0 and int(data.get_info("hideHP", 0)) == 0
	if _hp_gauge.visible:
		var body: Rect2i = get_body_area()
		var top_center := Vector2(body.get_center().x, body.position.y) if body.has_area() else Vector2(shown_position)
		_hp_gauge.position = (top_center + MobHpGauge.OFFSET - position).floor()
	if _name_tag != null:
		_name_tag.visible = alive and mob_info & NAME_INFO_BIT != 0


## Runs one logic tick at field time [param now_ms] (CMob::Update 0x6675A8) against [param player].
func tick(elapsed_ms: int, now_ms: int = 0, player: Player = null) -> void:
	_field_time_ms = now_ms
	if _fade_in_ms >= 0:
		_fade_in_ms += elapsed_ms
		modulate.a = minf(float(_fade_in_ms) / FADE_IN_MS, 1.0)
		if _fade_in_ms >= FADE_IN_MS:
			_fade_in_ms = -1
	if _held:
		return
	if _hp_gauge != null:
		_hp_gauge.update(now_ms)
		_show_mob_info()
	if _dead:
		_step_frame()
		_sync_after_tick()
		return
	# Disorder and Dark Sight drop the chase every update.
	if _drops_chase(player):
		controller.set_target(null)
	# Stun and Freeze lock every action: no attack or skill choice, no walking (it still falls; buffs.md 21).
	controller.stunned = is_stunned()
	if player != null and controlled and not controller.stunned:
		_try_action(now_ms, player)
	_tick_dots(now_ms)
	var played: bool = playback.play_path()
	if action < 0:
		_follow_movement()
	if controlled and not played and action < 0 and move_state != MoveState.SENT:
		_send_move()
	_step_frame()
	if player != null:
		_land_attacks(now_ms, player)
		_take_hits(now_ms, player)
		if _dead:
			_sync_after_tick()
			return
	if _effect_due_ms >= 0 and now_ms - _effect_due_ms >= 0:
		OneShotEffect.play(self, _effect, Vector2.ZERO, _effect_mirrored)
		_effect_due_ms = -1
	_update_bullet_views()
	_sync_after_tick()


func _process(delta: float) -> void:
	super._process(delta)
	# Projectiles are drawn at the frame's time, which trails the last tick like the rest of the field.
	var frame_ms: int = _field_time_ms - roundi(_clock.get_render_blend() * GameClockNode.TICK_MS)
	for bullet: MobAttacks.Bullet in _bullet_views:
		var at: Array[float] = bullet.position_at(frame_ms)
		(_bullet_views[bullet] as Node2D).position = Vector2(at[0], at[1])


func _exit_tree() -> void:
	for view: Node in _bullet_views.values():
		view.queue_free()
	_bullet_views.clear()


## Returns true when touching this mob hurts: WZ info "bodyAttack", unless it has "notAttack" (Classic World's
## touch search 0x141D85960 skips those, template +128).
func has_body_attack() -> bool:
	return (
		not _dead and not _held and _fade_in_ms < 0 and int(data.get_info("bodyAttack", 0)) != 0
		and int(data.get_info("notAttack", 0)) == 0
	)


## Returns true while the character's attacks can hit this mob.
func can_be_hit() -> bool:
	return not (_dead or _held)


## Fades the mob in from transparent over [constant FADE_IN_MS] (appear type −2).
func fade_in() -> void:
	_fade_in_ms = 0
	modulate.a = 0.0


## Hides a revived mob until its parent's death ends ([method reveal]).
func hold() -> void:
	_held = true
	visible = false


## Shows a held summoned mob at full opacity at once (mobs.md 3, appear type ≥ 0, once its summon effect's delay is
## over; no fade).
func appear() -> void:
	_held = false
	visible = true


## Shows a held revived mob, playing its "revive" action (mobs.md 3, appear type −3).
func reveal() -> void:
	_held = false
	visible = true
	_start_action(MobData.REVIVE_ACTION, is_facing_left())


## Queues a hit of [param damage] from the character, landing at [param due_ms] (0x66B05E);
## [param attacker_facing_left] is the way the character faced, [param effect] the hit effect to show and
## [param offset] where it struck relative to the mob's shown position; [param knockback_type] says how it
## pushes the mob. A skill's hit [param animations] replace the effect, and [param line] is the hit's line of
## damage.
func queue_hit(
	due_ms: int,
	damage: int,
	attacker_facing_left: bool,
	effect: String = "",
	offset := Vector2i.ZERO,
	critical: bool = false,
	knockback_type: int = 1,
	animations: Array = [],
	line: int = 0,
	sound: String = "",
	no_number: bool = false,
	push_to_x: int = CharacterAttack.NO_PUSH_TARGET,
) -> void:
	var hit := QueuedHit.new()
	hit.sound = sound
	hit.no_number = no_number
	hit.push_to_x = push_to_x
	hit.knockback_type = knockback_type
	hit.animations = animations
	hit.line = line
	hit.due_ms = due_ms
	hit.damage = damage
	hit.critical = critical
	hit.attacker_facing_left = attacker_facing_left
	hit.effect = effect
	hit.offset = offset
	_hits.append(hit)


## Returns the current frame's bounds at the shown position (mirrored to the facing; not swept), or an empty
## rect (0x664559 without sweep).
func get_body_area() -> Rect2i:
	var frame: SpriteData = sprite.get_current_frame()
	if frame == null or not frame.properties.has("lt") or not frame.properties.has("rb"):
		return Rect2i()
	var top_left: Vector2i = frame.get_property("lt")
	var bounds := Rect2i(top_left, (frame.get_property("rb") as Vector2i) - top_left)
	return BodyAttack.get_mob_part_area(bounds, is_facing_left(), shown_position, shown_position)


## Where a mob action's sound plays (audio.md 15): a random point in the current body area, the mob's position
## when the frame has none.
func _get_sound_point() -> Vector2:
	var area: Rect2i = get_body_area()
	if area.size.x <= 0 or area.size.y <= 0:
		return position
	return Vector2(area.position.x + randi() % area.size.x, area.position.y + randi() % area.size.y)


## Returns the frame bounds swept from the previous shown position to the current one, not shrunk (v83's
## attack test, 0x678476 → 0x664559, and where hit effects are kept). Empty when the frame has none.
func get_hit_area() -> Rect2i:
	var frame: SpriteData = sprite.get_current_frame()
	if frame == null or not frame.properties.has("lt") or not frame.properties.has("rb"):
		return Rect2i()
	var top_left: Vector2i = frame.get_property("lt")
	var bounds := Rect2i(top_left, (frame.get_property("rb") as Vector2i) - top_left)
	if not bounds.has_area():
		return Rect2i()
	return BodyAttack.get_mob_part_area(bounds, is_facing_left(), shown_position, shown_previous)


## Returns the areas the character's attacks test (CMobPool::FindHitMobInRect 0x141D8C050): the current frame's
## bounds at the shown position (not swept) and its extra rects ("rect/<n>"). Empty rects are skipped.
func get_hit_areas() -> Array[Rect2i]:
	var areas: Array[Rect2i] = []
	var body: Rect2i = get_body_area()
	if body.has_area():
		areas.append(body)
	var frame: SpriteData = sprite.get_current_frame()
	if frame != null:
		for part: Rect2i in BodyAttack.get_frame_parts(frame):
			if part.has_area():
				areas.append(BodyAttack.get_mob_part_area(part, is_facing_left(), shown_position, shown_position))
	return areas


## True when an attack testing [param area] hits the mob: it overlaps one of [method get_hit_areas] (touching
## edges don't count).
func is_hit_by(area: Rect2i) -> bool:
	for mob_area: Rect2i in get_hit_areas():
		if area.intersects(mob_area):
			return true
	return false


## Returns the areas that hurt on touch, in the order the client tests them (0x678C77): the frame's extra
## rects ("rect/<n>", for mobs with more than one body part), then its shrunk bounds. Empty rects are skipped.
## They are the current frame's at the shown position, not swept (mob vt+16 0x142037690).
func get_touch_areas() -> Array[Rect2i]:
	var areas: Array[Rect2i] = []
	var frame: SpriteData = sprite.get_current_frame()
	if frame == null:
		return areas
	for part: Rect2i in BodyAttack.get_frame_parts(frame):
		if part.has_area():
			areas.append(BodyAttack.get_mob_part_area(part, is_facing_left(), shown_position, shown_position))
	var bounds := Rect2i()
	if frame.properties.has("lt") and frame.properties.has("rb"):
		var top_left: Vector2i = frame.get_property("lt")
		bounds = Rect2i(top_left, (frame.get_property("rb") as Vector2i) - top_left)
	if bounds.has_area():
		areas.append(BodyAttack.get_mob_area(bounds, is_facing_left(), shown_position, shown_position))
	return areas


## Returns true while the mob faces (and is drawn facing) left (0x663FE2).
func is_facing_left() -> bool:
	return true if _cannot_turn() else _facing_left


## Uses the skill the server asked for, or starts an attack against the chase target when one reaches; both
## only while the server allows attacks (0x6675A8: 0x66E7AF, 0x66A517).
func _try_action(now_ms: int, player: Player) -> void:
	if action >= 0 or move_state != MoveState.ATTACK_ALLOWED:
		return
	if playback.foothold == null and controller.move_ability != MobMovementController.MoveAbility.FLY:
		return
	# The last attack's or skill's afterDelay is waited out first, and even a skill the server asked for is used
	# only while chasing (CMob::Update 0x141CBCC10).
	if _attack_wait_until_ms != 0 and now_ms < _attack_wait_until_ms:
		return
	if controller.target != player.controller:
		return
	if pending_skill != null and _try_skill(player):
		return
	# Mobs update after the character, which has already moved this tick.
	var target_at: Vector2i = player.controller.get_snapshot(0.0)
	var body: Rect2i = BodyAttack.get_character_area(
		player.controller.move_action,
		target_at,
		target_at,
		player.avatar.get_morph_box(),
	)
	var choice: MobAttacks.Choice = MobAttacks.pick(
		data.attacks,
		shown_position,
		is_facing_left(),
		not _cannot_turn(),
		mp,
		body,
		ClientRandom.attacks,
		now_ms,
		attacks.last_area_ms,
		playback.space,
		_cooltimes,
	)
	if choice == null:
		return
	var attack: MobAttackData = choice.attack
	# A cooltime of 0 still marks the action (as 1), which only holds for the tick it started.
	_cooltimes[MobAttacks.ATTACK_ACTION + attack.index] = maxi(now_ms + attack.cooltime, 1)
	_attack_wait_until_ms = now_ms + attack.after_delay if attack.after_delay > 0 else 0
	_start_action(MobAttacks.ATTACK_ACTION + attack.index, choice.facing_left)
	_schedule_effect(attack.effect, now_ms + attack.effect_after)
	var started: MobAttacks.Started = attacks.begin(
		attack,
		now_ms,
		shown_position,
		choice.facing_left,
		choice.option,
		playback.space,
	)
	# Area warnings show where the columns will land (in the field, not following the mob).
	for warning: Vector2i in started.warnings:
		OneShotEffect.play(get_parent(), attack.area_warning, Vector2(warning))
	_send_action(player)


## Uses [member pending_skill] if the template has it (0x66E7AF): the "skill<n>" action of its entry, facing as
## it is. Returns true when it did.
func _try_skill(player: Player) -> bool:
	var entry: MobSkillEntry = null
	for candidate: MobSkillEntry in data.skills:
		if candidate.skill_id == pending_skill.skill_id:
			entry = candidate
			break
	if entry == null:
		return false
	_schedule_effect(pending_skill.effect, _field_time_ms + entry.effect_after)
	pending_skill = null
	_attack_wait_until_ms = _field_time_ms + entry.after_delay if entry.after_delay > 0 else 0
	_start_action(MobData.SKILL_ACTION + entry.action - 1, is_facing_left())
	_used_skill = entry
	_send_action(player)
	_used_skill = null
	return true


## Shows [param shown] on the mob at [param due_ms], mirrored to the mob's facing (CMob +164..+172).
func _schedule_effect(shown: SpriteAnimationData, due_ms: int) -> void:
	if shown == null:
		return
	_effect = shown
	_effect_due_ms = due_ms
	_effect_mirrored = not is_facing_left()


## Keeps a sprite for every projectile that has appeared, pointing along its flight (sprites face left).
func _update_bullet_views() -> void:
	for bullet: MobAttacks.Bullet in _bullet_views.keys():
		if not attacks.bullets.has(bullet):
			(_bullet_views[bullet] as Node).queue_free()
			_bullet_views.erase(bullet)
	for bullet: MobAttacks.Bullet in attacks.bullets:
		if bullet.shown_ms < 0 or _bullet_views.has(bullet) or bullet.attack.ball == null:
			continue
		var view := ProjectileView.new()
		view.animation = bullet.attack.ball
		view.aim(Vector2(bullet.end - bullet.start))
		get_parent().add_child(view)
		_bullet_views[bullet] = view


## Lands the character's hits that are due (CMob::Update 0x6675A8 → 0x668B83): the damage shows, and a mob the
## server hasn't killed reacts unless it still is from the last hit (0x66B6FC with a hit action); a killed mob
## dies with its last hit.
func _take_hits(now_ms: int, player: Player) -> void:
	for hit: QueuedHit in _hits.duplicate():
		if now_ms - hit.due_ms < 0:
			continue
		_hits.erase(hit)
		if hit.remote:
			_take_remote_hit(hit, now_ms)
			continue
		if hit.damage <= 0:
			# A miss shows "Miss" and provokes the mob, but neither hurts it nor makes it react; a cleared marker-48
			# line shows nothing.
			if not hit.no_number:
				damage_shown.emit(0, DamageNumber.Style.DEALT, get_damage_number_point(hit.line), false)
			provoke(player)
			continue
		_show_hit_effect(hit)
		var killed: bool = _killed and _hits.is_empty()
		if not killed:
			var hit_action: int = _roll_hit_action() if now_ms - _hit_until_ms >= 0 else -1
			if hit_action >= 0:
				var push: float = -1.0 if hit.attacker_facing_left else 1.0
				# Type 1 is dropped for a boss (unless "pushableBoss") and for a line below the mob's "pushed"
				# (combat.md 18).
				if (
					hit.knockback_type == 1
					and (
						(int(data.get_info("boss", 0)) != 0 and int(data.get_info("pushableBoss", 0)) == 0)
						or hit.damage < int(data.get_info("pushed", 0))
					)
				):
					push = 0.0
				var hold_ms: int = _send_action(player, hit_action, push, hit.knockback_type, hit.push_to_x)
				_hit_until_ms = now_ms + maxi(hold_ms, 1)
		damage_shown.emit(hit.damage, DamageNumber.Style.DEALT, get_damage_number_point(hit.line), hit.critical)
		if killed:
			_die()
			return
		# Every hit provokes the mob after its reaction is sent (0x66B562), drawing a new chase time.
		provoke(player)
	if _killed and _hits.is_empty() and not _dead:
		_die()


## Another player's due hit: a miss shows "Miss"; a hit its effect and sound, the mob's hit reaction (when it isn't
## attacking or still reacting) and its number.
func _take_remote_hit(hit: QueuedHit, now_ms: int) -> void:
	if hit.damage <= 0:
		damage_shown.emit(0, DamageNumber.Style.DEALT, get_damage_number_point(hit.line), false)
		return
	_show_hit_effect(hit)
	if not _killed and now_ms - _hit_until_ms >= 0 and action < MobAttacks.ATTACK_ACTION:
		var hit_action: int = _roll_hit_action()
		if hit_action >= 0:
			_start_action(hit_action, is_facing_left())
			_hit_until_ms = now_ms + maxi(data.get_action_duration(MobData.get_action_name(hit_action)), 1)
	damage_shown.emit(hit.damage, DamageNumber.Style.DEALT, get_damage_number_point(hit.line), hit.critical)


## Queues another player's hit line ([param line]) of [param damage], landing at [param due_ms].
func queue_remote_hit(
	due_ms: int,
	damage: int,
	attacker_facing_left: bool,
	effect: String,
	offset: Vector2i,
	critical: bool,
	animations: Array,
	line: int,
	sound: String,
) -> void:
	var hit := QueuedHit.new()
	hit.remote = true
	hit.due_ms = due_ms
	hit.damage = damage
	hit.attacker_facing_left = attacker_facing_left
	hit.effect = effect
	hit.offset = offset
	hit.critical = critical
	hit.animations = animations
	hit.line = line
	hit.sound = sound
	_hits.append(hit)


## Where line [param line] of a hit's damage numbers shows: above the shown frame's head (0x6691D3).
func get_damage_number_point(line: int) -> Vector2i:
	var head: Vector2i = _head if is_facing_left() else Vector2i(-_head.x, _head.y)
	# Blade draws every line at one spot (animation-and-effects.md 18).
	var step: int = 0 if DamageNumber.is_blade() else line * DAMAGE_LINE_SPACING
	return shown_position + head - Vector2i(0, DAMAGE_NUMBER_RAISE + step)


## Shows [param hit]'s effect where it struck, kept inside the mob's swept body, in the field rather than on
## the mob, mirrored when the attacker faced right (0x66936E with no "pos").
func _show_hit_effect(hit: QueuedHit) -> void:
	# The skill's Hit sound, else the mob's "Damage" (mobs.md 29; audio.md 14), at the distance volume.
	Sfx.play(self, hit.sound if not hit.sound.is_empty() else "Mob/%07d/Damage" % data.id, 0, position)
	var shown: Array = hit.animations
	if shown.is_empty():
		var effects: SpriteAnimationSetData = Assets.hit_effects()
		if hit.effect.is_empty() or effects == null:
			return
		shown = [effects.get_animation(hit.effect)]
	var body: Rect2i = get_hit_area()
	var at: Vector2i = shown_position + hit.offset
	if body.has_area():
		at = Vector2i(clampi(at.x, body.position.x, body.end.x), clampi(at.y, body.position.y, body.end.y))
	for animation: SpriteAnimationData in shown:
		var effect: OneShotEffect = OneShotEffect.play(
			get_parent(),
			animation,
			Vector2(at),
			not hit.attacker_facing_left,
		)
		# A hit effect is drawn just in front of its mob, at the attacker's skill opacity (ui-windows.md 73b).
		if effect != null:
			effect.modulate.a = GameOptions.get_skill_alpha(not hit.remote)
			effect.set_meta(LifeDrawOrder.OWNER_META, self)
			effect.set_meta(LifeDrawOrder.SIDE_META, 1)
			LifeDrawOrder.sort(get_parent())


## A random hit reaction of the template ("hit1".."hit3"; 0x668AAD, the C runtime's rand()), or -1 when it
## has none.
func _roll_hit_action() -> int:
	var count: int = 0
	while (
		count < MobData.MAX_HIT_ACTIONS
		and data.get_animation(MobData.get_action_name(MobData.HIT_ACTION + count)) != null
	):
		count += 1
	return randi() % count + MobData.HIT_ACTION if count > 0 else -1


## Starts dying: the AI stops and the death animation plays, after which [signal died] fires. The drawn copy
## stops where it is (no longer blending from where it was the tick before).
func _die() -> void:
	Sfx.play(self, "Mob/%07d/Die" % data.id, 0, _get_sound_point())
	_dead = true
	_hits.clear()
	action = -1
	playback.previous_x = playback.x
	playback.previous_y = playback.y
	var dying: SpriteAnimationData = data.get_animation(&"die1")
	if dying == null or dying.frames.is_empty():
		died.emit()
		return
	_set_animation(dying)


## Lands queued attacks on [param player] (0x666362).
func _land_attacks(now_ms: int, player: Player) -> void:
	var body: Rect2i = BodyAttack.get_character_area(
		player.controller.move_action,
		player.controller.get_snapshot(0.0),
		player.shown_position,
		player.avatar.get_morph_box(),
	)
	for hit: MobAttacks.Hit in attacks.process(now_ms, body, player.controller.foothold != null):
		player.take_mob_attack(self, hit)


## Switches to [param new_action] facing [param facing_left] and restarts its animation.
func _start_action(new_action: int, facing_left: bool) -> void:
	action = new_action
	_facing_left = facing_left
	_set_animation(_action_animation(new_action))
	# An attack or skill action plays Attack<n> / Skill<n> as it starts (audio.md 15).
	var action_name: String = MobData.get_action_name(new_action)
	if action_name.begins_with("attack") or action_name.begins_with("skill"):
		Sfx.play(self, "Mob/%07d/%s" % [data.id, action_name.capitalize().replace(" ", "")], 0, _get_sound_point())


## Sends a move carrying [param sent_action] (the current action by default; 0x66B6FC): the drawn copy is cut
## short, the AI copy restarts from it, keeps its target, holds for the action and simulates the rest of the
## chunk. A hit action ([param push] the way the attacker faced, -1 or 1) starts the action unless the mob is
## attacking or using a skill, and the hold becomes a knockback of [param knockback_type]. Returns how long the
## AI copy is held, in ms.
func _send_action(
	player: Player,
	sent_action: int = -2,
	push: float = 0.0,
	knockback_type: int = 1,
	push_to_x: int = CharacterAttack.NO_PUSH_TARGET,
) -> int:
	if sent_action == -2:
		sent_action = action
	elif MobData.is_hit_action(sent_action) and action < MobAttacks.ATTACK_ACTION:
		_start_action(sent_action, is_facing_left())
	var ability: MobMovementController.MoveAbility = controller.move_ability
	var keep_airborne: bool = (
		ability == MobMovementController.MoveAbility.WALK or ability == MobMovementController.MoveAbility.JUMP
	)
	var start: MovePath.Element = playback.path.rebase(
		playback.x,
		playback.y,
		playback.vx,
		playback.vy,
		playback.move_action,
		playback.get_path_foothold(),
		keep_airborne,
	)
	var hold_ms: int = data.get_action_duration(MobData.get_action_name(sent_action)) - playback.path.get_time_left()
	if ability != MobMovementController.MoveAbility.STOP:
		var chased: MovementController = controller.target
		controller.begin_chunk(
			start.x,
			start.y,
			start.vx,
			start.vy,
			start.action,
			playback.space.get_foothold(start.foothold) if start.foothold > 0 else null,
		)
		controller.set_target(chased if chased != null or _drops_chase(player) else player.controller)
	if hold_ms >= MobMovementController.MIN_HOLD_MS:
		# A mob that can't move (moveAbility 0) is never pushed (combat.md 18).
		if push != 0.0 and ability != MobMovementController.MoveAbility.STOP:
			var knockback: Array = MobMovementController.HIT_KNOCKBACKS.get(
				knockback_type,
				MobMovementController.HIT_KNOCKBACKS[1],
			)
			var stop_x: float = NAN if push_to_x == CharacterAttack.NO_PUSH_TARGET else float(push_to_x)
			controller.knock_back(hold_ms, push * float(knockback[0]), float(knockback[1]), stop_x)
		else:
			controller.hold_still(hold_ms)
	controller.simulate_chunk()
	controller.path.send_to(playback.path, ability == MobMovementController.MoveAbility.FLY)
	_send(sent_action)
	return hold_ms


## Simulates the next chunk and hands it to the drawn copy (0x66B6FC with no action).
func _send_move() -> void:
	controller.simulate_chunk()
	var queued: int = playback.path.elements.size()
	controller.path.send_to(playback.path, controller.move_ability == MobMovementController.MoveAbility.FLY)
	var sent: Array = []
	for element: MovePath.Element in playback.path.elements.slice(queued):
		sent.append(element.to_array())
	_send(-1, sent)


## Sends the move to the server (MOB_MOVE): it carries [param sent_action], the skill used, whether the mob wants
## to attack next (while chasing, [constant ATTACK_REQUEST_CHANCE]% of the time) and where it is.
func _send(sent_action: int, path: Array = []) -> void:
	var wants_attack: bool = controller.target != null and ClientRandom.attacks.next() % 100 < ATTACK_REQUEST_CHANCE
	move_state = MoveState.SENT
	if send_message.is_valid():
		send_message.call(
			Packet.mob_move(
				object_id,
				sent_action,
				_used_skill.skill_id if _used_skill != null else 0,
				wants_attack,
				int(controller.x),
				int(controller.y),
				controller.foothold.id if controller.foothold != null else 0,
				path,
			)
		)


## Keeps the move animation and facing in step with the drawn copy while no action plays (0x6644F3).
func _follow_movement() -> void:
	_facing_left = MoveAction.is_facing_left(playback.move_action)
	var shown: SpriteAnimationData = _move_animation()
	if shown != _animation:
		_set_animation(shown)
	_show_frame()


## Advances the animation by one tick (0x666205): a frame lasts its delay rounded up to whole ticks; when an
## action's last frame ends the action is over.
func _step_frame() -> void:
	if _animation == null or _animation.frames.is_empty():
		return
	_frame_left_ms -= FRAME_STEP_MS
	if _frame_left_ms > 0:
		var delay: int = maxi(_animation.frames[_frame].delay, 1)
		sprite.set_frame_progress(1.0 - float(_frame_left_ms) / delay)
		return
	var next: int = _frame + 1
	if next >= _animation.frames.size():
		if _dead:
			died.emit()
			_animation = null
			return
		if action >= 0:
			action = -1
			_facing_left = MoveAction.is_facing_left(playback.move_action)
			_set_animation(_move_animation())
			return
		next = 0
	_frame = next
	_frame_left_ms = _animation.frames[_frame].delay
	_show_frame()


## Starts [param animation] from its first frame (0x664990 / 0x6657DE).
func _set_animation(animation: SpriteAnimationData) -> void:
	_animation = animation
	_frame = 0
	_frame_left_ms = animation.frames[0].delay if animation != null and not animation.frames.is_empty() else 0
	_show_frame()


func _show_frame() -> void:
	sprite.show_frame(_animation, _frame)
	if _animation != null and _frame < _animation.frames.size():
		var head: Variant = _animation.frames[_frame].get_property("head")
		if head is Vector2i:
			_head = head
	sprite.scale.x = 1.0 if is_facing_left() else -1.0
	_place_stat_effects()


func _move_animation() -> SpriteAnimationData:
	var animation_name: StringName = (
		&"fly"
		if controller.move_ability == MobMovementController.MoveAbility.FLY
		else ANIMATIONS.get(MoveAction.get_action(playback.move_action), &"stand")
	)
	if data.get_animation(animation_name) == null:
		animation_name = &"stand" if data.get_animation(&"stand") != null else &"move"
	return data.get_animation(animation_name)


func _action_animation(of_action: int) -> SpriteAnimationData:
	var animation: SpriteAnimationData = data.get_animation(MobData.get_action_name(of_action))
	return animation if animation != null else _move_animation()


## Templates with "noFlip" always face left.
func _cannot_turn() -> bool:
	return int(data.get_info("noFlip", 0)) != 0
