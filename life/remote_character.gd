## Another player's character in the map (Phase 5 step 6; field.md "Other players entering and leaving",
## movement.md "Client and server"): its avatar in its look, its name tag, and a playback copy that replays the
## movement path the server relays, 30 ms per tick with the Hermite blend (as mobs and NPCs play theirs). It draws
## behind NPCs and the local character on the same foothold group (map-rendering.md 13a).
class_name RemoteCharacter
extends CharacterView

## A damage number to show over the character (another player hurt): as [signal Player.damage_shown].
signal damage_shown(value: int, style: DamageNumber.Style, at: Vector2i, critical: bool, guard: bool, delay_ms: int)

## Dark Sight draws another player at alpha 128 (never hidden; remote-players.md 16).
const DARK_SIGHT_ALPHA: float = 128.0 / 255.0
## The speed a remote character walks at without Speed (assumed).
const BASE_SPEED: int = 100

var character_id: int = 0
var character_name: String = ""
var level: int = 0
var job: int = 0
var look: Array = []
## The projectiles of its attacks in flight: [start x, y, end x, y, leaves at ms, flight ms, animation, view].
var _shots: Array[Array] = []
## The character's own clock (ms), for its projectiles.
var _now_ms: int = 0
## The worn weapon's afterimage and the swing sound still to play with its trail.
var _afterimage: AfterimageData
var _swing_sfx: String = ""
## The HP bar shown while it is in the local character's party, or null.
var party_bar: PartyHpBar
## The tombstone under the character while it is dead, or null.
var tombstone: Node2D
## Whether the character has ticked yet (a character entering dead gets a landed, silent tombstone).
var _ticked: bool = false
## The temporary stats others see (stat → [n, reason]; remote-players.md 16).
var temporary: Dictionary = { }
## The map seat it sits on (−1 for none; a chair is [member CharacterView.chair_id]).
var seat_id: int = -1
var playback: MovementController
var name_tag: NameTag
## The worn Chat / Label Rings' styles ({"chatBalloon", "nameTag"}).
var rings: Dictionary = { }


## A character from an enter message's block ([method Packet.user_enter]) in [param space].
static func create(info: Dictionary, space: PhysicalSpace) -> RemoteCharacter:
	var character := RemoteCharacter.new()
	character.setup(info, space)
	return character


## Sets up a new character from an enter message's block (see [method create]).
func setup(info: Dictionary, space: PhysicalSpace) -> void:
	character_id = int(info.get("character_id", 0))
	character_name = str(info.get("name", ""))
	level = int(info.get("level", 0))
	job = int(info.get("job", 0))
	name = "User%d" % character_id
	var x: int = int(info.get("x", 0))
	var y: int = int(info.get("y", 0))
	var action: int = int(info.get("action", 0))
	var foothold_id: int = int(info.get("foothold", 0))
	var foothold: Foothold = space.get_foothold(foothold_id) if foothold_id > 0 else null
	playback = MovementController.new(space)
	playback.place(x, y, 0.0, 0.0, action, foothold)
	if foothold_id < 0:
		playback.ladder_rope = space.get_ladder_rope(-foothold_id)
	playback.path = MovePath.new()
	playback.path.begin(x, y, 0, 0)
	_add_avatar(Avatar.new())
	set_look(info.get("look", []))
	set_seat(int(info.get("seat", -1)), int(info.get("chair", 0)))
	set_effect_item(int(info.get("effect_item", 0)))
	# Already set on entry: no transformation puff, no Final Attack effect.
	set_temporary_stats(info.get("temporary", { }), true)
	name_tag = NameTag.for_character(character_name)
	add_child(name_tag)
	set_rings(info.get("rings", { }))
	_track(playback)
	avatar.once_frame_reached.connect(_on_attack_frame)
	# The tombstone lives beside the character: it leaves with it.
	tree_exiting.connect(
		func() -> void:
			if is_instance_valid(tombstone):
				tombstone.queue_free(),
	)


## Whether the character faces left.
func is_facing_left() -> bool:
	return MoveAction.is_facing_left(playback.move_action)


## The layer the character is in (its foothold's, or its ladder's).
func get_layer() -> int:
	return playback.layer


## Takes the worn rings' styles [param new_rings]: the name tag's at once, the balloon's on the next line.
func set_rings(new_rings: Dictionary) -> void:
	rings = new_rings
	if name_tag != null:
		name_tag.style = int(rings.get("nameTag", 0))


## Whether the character lies dead (the dead balloon).
func is_dead() -> bool:
	return MoveAction.get_action(playback.move_action) == MoveAction.DEAD


## Wears [param new_look] ([category, item id] pairs).
func set_look(new_look: Array) -> void:
	look = new_look
	avatar.wear(look)
	var weapon: AvatarPartData = _get_weapon()
	_afterimage = Assets.afterimage(str(weapon.info.get("afterImage", ""))) if weapon != null else null
	avatar.show_move_action(playback.move_action)


## Sits the character on map seat [param new_seat] or chair [param new_chair] (−1 and 0 stand it up).
func set_seat(new_seat: int, new_chair: int) -> void:
	seat_id = new_seat
	if new_chair != chair_id:
		chair_id = new_chair
		_show_chair()


## Another player's level up (remote-players.md 4): BasicEff's LevelUp in [param free_layer] (z 398500),
## following the character, and the LevelUp sound at full volume (not by distance).
func play_level_up(free_layer: Node2D) -> void:
	var effects: SpriteAnimationSetData = Assets.basic_effects()
	if effects != null and free_layer != null:
		var shown: OneShotEffect = OneShotEffect.play(free_layer, effects.get_animation(LEVEL_UP_EFFECT), position)
		if shown != null:
			var follow := RemoteTransform2D.new()
			follow.update_rotation = false
			follow.update_scale = false
			add_child(follow)
			follow.remote_path = follow.get_path_to(shown)
			shown.tree_exiting.connect(follow.queue_free)
			tree_exiting.connect(shown.queue_free)
	Sfx.play(self, "Game/LevelUp")


## Another player's job change (remote-players.md 5): JobChanged just behind it and its sound at full volume.
func play_job_changed(new_job: int) -> void:
	job = new_job
	_play_job_changed()


## Sets the relayed [param stats] (stat → [n, reason]; remote-players.md 16): Dark Sight draws the character at half
## alpha; a transformation changes the avatar (with the puff unless [param entering]); Speed re-times the walk; a
## Final Attack set plays its effect1; a disease from a mob skill shows its art. Soul Arrow draws nothing.
func set_temporary_stats(stats: Dictionary, entering: bool = false) -> void:
	for stat: int in stats:
		var entry: Array = stats[stat]
		temporary[stat] = [int(entry[0]), int(entry[1])]
		if stat == TemporaryStats.FINAL_ATTACK and not entering:
			play_final_attack_ready(int(entry[1]), false)
		elif TemporaryStats.DISEASES.values().has(stat) and int(entry[1]) >> 16 != 0:
			set_disease_art(int(entry[1]), true)
	_refresh_temporary(entering)


## The relayed [param stats] ended.
func reset_temporary_stats(stats: Array) -> void:
	for stat: int in stats:
		var entry: Array = temporary.get(stat, [])
		if not entry.is_empty() and TemporaryStats.DISEASES.values().has(stat):
			set_disease_art(int(entry[1]), false)
		temporary.erase(stat)
	_refresh_temporary(false)


func _refresh_temporary(entering: bool) -> void:
	_avatar_group.self_modulate.a = DARK_SIGHT_ALPHA if temporary.has(TemporaryStats.DARK_SIGHT) else 1.0
	var morph_id: int = int(temporary[TemporaryStats.MORPH][0]) if temporary.has(TemporaryStats.MORPH) else 0
	var shown: MorphData = Assets.morph(morph_id) if morph_id != 0 else null
	if shown != avatar.morph:
		avatar.set_morph(shown, not entering)
		var effects: SpriteAnimationSetData = Assets.basic_effects()
		if not entering and effects != null:
			var effect: String = (
				Player.TRANSFORM_ON_LADDER_EFFECT if playback.ladder_rope != null else Player.TRANSFORM_EFFECT
			)
			OneShotEffect.play(self, effects.get_animation(effect), Vector2.ZERO, not is_facing_left())
	# The walk pace from the relayed Speed over a base of 100 (assumed: the client's remote speed base is [S]).
	var speed: int = BASE_SPEED + (
		int(temporary[TemporaryStats.SPEED][0]) if temporary.has(TemporaryStats.SPEED) else 0
	)
	avatar.walk_delay_speed = maxi(speed + MovementAttributes.SPEED_BONUS, Player.WALK_DELAY_MIN_SPEED)


## Another player's attack (remote-players.md 20; [param message] is the attacker's own, relayed): the action at
## its speed, the weapon's trail with the swing sound, the skill's use effect and sound by distance, the projectiles,
## and each target's lines queued on the mob from [param now_ms] (field time), with their numbers.
func play_attack(message: Dictionary, mobs_by_id: Dictionary, now_ms: int) -> void:
	var left: bool = bool(message.get("left", false))
	var action_name := StringName(str(message.get("action", "")))
	if action_name != &"":
		avatar.play_once(action_name, left, float(message.get("speed", 1.0)))
	var weapon: AvatarPartData = _get_weapon()
	var sfx: String = str(weapon.info.get("sfx", "")) if weapon != null else "barehands"
	_swing_sfx = "Weapon/%s/Attack" % sfx if not sfx.is_empty() else ""
	if _afterimage == null and not _swing_sfx.is_empty():
		Sfx.play(self, _swing_sfx, 0, position)
		_swing_sfx = ""
	var skill_id: int = int(message.get("skill_id", 0))
	var skill_level: int = int(message.get("skill_level", 0))
	var skill: SkillData = Assets.skill(skill_id) if skill_id > 0 else null
	var hit_sound: String = ""
	if skill != null:
		_play_skill_use(skill_id, skill_level, position)
		_play_skill_effect(skill.effect, not left)
		var skill_hit: String = "Skill/%07d/Hit" % skill_id
		if Assets.sound(skill_hit) != null or Assets.sound(skill_hit + "/0") != null:
			hit_sound = skill_hit
	var ball: SpriteAnimationData = _get_ball(message, skill, skill_level)
	for shot: Array in message.get("shots", []):
		_shots.append(
			[int(shot[1]), int(shot[2]), int(shot[3]), int(shot[4]), _now_ms + int(shot[0]), int(shot[5]), ball, null]
		)
	var hits: Array = skill.get_hits(skill_level) if skill != null else []
	for target: Dictionary in message.get("targets", []):
		var mob: Mob = mobs_by_id.get(int(target["id"]))
		if mob == null:
			continue
		var hit_index: int = int(target.get("hit", -1))
		var animations: Array = [hits[hit_index]] if hit_index >= 0 and hit_index < hits.size() else []
		var offset: Array = target.get("offset", [0, 0])
		var damages: Array = target.get("damage", [])
		for index: int in damages.size():
			mob.queue_remote_hit(
				now_ms + int(target["delays"][index]),
				int(damages[index]),
				left,
				str(target.get("effect", "")),
				Vector2i(int(offset[0]), int(offset[1])),
				bool(target["critical"][index]),
				animations,
				index,
				hit_sound,
			)


## Another player's skill use (user effect 1, remote-players.md 19): the skill's pose (its first action), its use
## effect and its Use sound by distance.
func play_skill_use(skill_id: int, skill_level: int) -> void:
	var skill: SkillData = Assets.skill(skill_id)
	if skill == null:
		return
	if not skill.actions.is_empty():
		avatar.play_once(StringName(skill.actions[0]), is_facing_left())
	_play_skill_effect(skill.effect, not is_facing_left())
	_play_skill_use(skill_id, skill_level, position)


## Another player hurt (remote-players.md 21): a mob attack's hit art on it and the sound by distance; damage shows
## the hit face, and a violet number; nothing shows "Miss", or the guard art and sound for a block. No knockback.
func show_hurt(message: Dictionary, mob: Mob) -> void:
	var attack_index: int = int(message.get("attack", -1))
	var attack: MobAttackData = (
		mob.data.attacks[attack_index]
		if (mob != null and attack_index >= 0 and attack_index < mob.data.attacks.size())
		else null
	)
	if attack != null:
		if attack.hit == null:
			Sfx.play(self, "Mob/%07d/CharDam%d" % [mob.data.id, attack_index + 1], 0, position)
		OneShotEffect.play(self, attack.hit, Vector2.ZERO, mob.position.x < position.x)
	var damage: int = int(message.get("damage", 0))
	var guard: bool = int(message.get("result", 0)) == Packet.HIT_RESULT_GUARD
	if damage > 0:
		avatar.set_expression(FaceExpression.HIT, Player.HIT_EXPRESSION_MS)
	elif guard:
		Sfx.play(self, "Game/Guard", 0, position)
	damage_shown.emit(
		damage,
		DamageNumber.Style.TAKEN,
		shown_position - Vector2i(0, avatar.get_height()),
		false,
		guard,
		0,
	)


## The worn weapon, or null.
func _get_weapon() -> AvatarPartData:
	for entry: Array in look:
		if entry[0] == "Weapon":
			return Assets.avatar_part("Weapon", int(entry[1]))
	return null


## The art a projectile of the attack flies (remote-players.md 20): the skill's ball, else Soul Arrow's, else the
## bullet item's.
func _get_ball(message: Dictionary, skill: SkillData, skill_level: int) -> SpriteAnimationData:
	var ball: SpriteAnimationData = skill.get_ball(skill_level) if skill != null else null
	if ball != null:
		return ball
	var soul_arrow_id: int = int(message.get("soul_arrow", 0))
	var soul_arrow: SkillData = Assets.skill(soul_arrow_id) if soul_arrow_id > 0 else null
	if soul_arrow != null and soul_arrow.ball != null:
		return soul_arrow.ball
	var used: Array = message.get("bullet", [])
	var bullet: BulletData = Assets.bullet(int(used[1])) if used.size() > 1 and int(used[1]) != 0 else null
	return bullet.animation if bullet != null else null


## Moves the projectiles in flight and removes the ones that arrived (as the local character's).
func _update_shots() -> void:
	for entry: Array in _shots.duplicate():
		var elapsed: int = _now_ms - int(entry[4])
		if elapsed < 0:
			continue
		var view: ProjectileView = entry[7]
		if elapsed >= int(entry[5]):
			if view != null:
				view.queue_free()
			_shots.erase(entry)
			continue
		var start := Vector2(int(entry[0]), int(entry[1]))
		var end := Vector2(int(entry[2]), int(entry[3]))
		if view == null and entry[6] != null and get_parent() != null:
			view = ProjectileView.new()
			view.modulate.a = GameOptions.get_skill_alpha(false)
			view.animation = entry[6]
			view.aim(end - start)
			get_parent().add_child(view)
			entry[7] = view
		if view != null:
			view.position = start.lerp(end, float(elapsed) / maxf(int(entry[5]), 1.0))


## The weapon's trail on the attack frame it belongs to, with the swing sound by distance (as [Player]).
func _on_attack_frame(once_action: StringName, index: int) -> void:
	if _afterimage == null:
		return
	var trail: SpriteAnimationData = _afterimage.get_trail(0, once_action, index)
	if trail != null:
		OneShotEffect.play(self, trail, Vector2.ZERO, avatar.scale.x < 0.0)
		if not _swing_sfx.is_empty():
			Sfx.play(self, _swing_sfx, 0, position)
			_swing_sfx = ""


## Shows the party HP bar ([param member] true) or removes it.
func set_party_member(member: bool) -> void:
	if member and party_bar == null:
		party_bar = PartyHpBar.new()
		add_child(party_bar)
	elif not member and party_bar != null:
		party_bar.queue_free()
		party_bar = null


## Another player's emote (remote-players.md 15): the face loops [param expression] for [param duration_ms] (−1:
## one pass). Ignored while transformed and above the last expression slot; the avatar refuses vomit while prone.
func show_emotion(expression: int, duration_ms: int) -> void:
	if avatar.morph != null or expression < 0 or expression > Packet.MAX_EXPRESSION:
		return
	avatar.set_expression(expression, duration_ms)


## Queues a relayed movement path for playback.
func receive_move(path: Array) -> void:
	playback.path.queue(path)


## One logic tick: the path plays on, and the avatar shows the stance it moves in.
func tick(elapsed_ms: int) -> void:
	var played: bool = playback.play_path()
	if seat_id >= 0 or chair_id != 0:
		avatar.show_action(&"sit", is_facing_left())
	else:
		avatar.show_move_action(playback.move_action)
	avatar.advance(elapsed_ms, played)
	_now_ms += elapsed_ms
	_update_shots()
	_place_disease_art()
	_sync_after_tick()
	_follow_death()
	_ticked = true


## A dead stance in the relayed path (18 / 19) drops the tombstone: it falls with the Tombstone sound at distance
## volume, or lies there already (silent) for a character that entered dead (remote-players.md 17). It goes when
## the stance does.
func _follow_death() -> void:
	var dead: bool = MoveAction.get_action(playback.move_action) == MoveAction.DEAD
	if dead and not is_instance_valid(tombstone) and get_parent() != null:
		tombstone = Tombstone.drop(playback.space, int(playback.x), int(playback.y), not _ticked)
		if _ticked:
			Sfx.play(self, "Game/Tombstone", 0, position)
		tombstone.set_meta(LifeDrawOrder.OWNER_META, self)
		tombstone.set_meta(LifeDrawOrder.SIDE_META, -1)
		get_parent().add_child(tombstone)
		LifeDrawOrder.sort(get_parent())
	elif not dead and is_instance_valid(tombstone):
		tombstone.queue_free()
		tombstone = null
