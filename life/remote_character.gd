## Another player's character in the map (Phase 5 step 6; field.md "Other players entering and leaving",
## movement.md "Client and server"): its avatar in its look, its name tag, and a playback copy that replays the
## movement path the server relays, 30 ms per tick with the Hermite blend (as mobs and NPCs play theirs). It draws
## behind NPCs and the local character on the same foothold group (map-rendering.md 13a).
class_name RemoteCharacter
extends CharacterView

## Dark Sight draws another player at alpha 128 (never hidden; remote-players.md 16).
const DARK_SIGHT_ALPHA: float = 128.0 / 255.0
## The speed a remote character walks at without Speed (assumed).
const BASE_SPEED: int = 100

var character_id: int = 0
var character_name: String = ""
var level: int = 0
var job: int = 0
var look: Array = []
## The tombstone under the character while it is dead, or null.
var tombstone: Node2D
## Whether the character has ticked yet (a character entering dead gets a landed, silent tombstone).
var _ticked: bool = false
## The temporary stats others see (stat → [n, reason]; remote-players.md 16).
var temporary: Dictionary = {}
## The map seat it sits on (−1 for none; a chair is [member CharacterView.chair_id]).
var seat_id: int = -1
var playback: MovementController
var name_tag: NameTag


## A character from an enter message's block ([method Packet.user_enter]) in [param space].
static func create(info: Dictionary, space: PhysicalSpace) -> RemoteCharacter:
	var character := RemoteCharacter.new()
	character.character_id = int(info.get("character_id", 0))
	character.character_name = str(info.get("name", ""))
	character.level = int(info.get("level", 0))
	character.job = int(info.get("job", 0))
	character.name = "User%d" % character.character_id
	character._spawn(info, space)
	return character


func _spawn(info: Dictionary, space: PhysicalSpace) -> void:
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
	# Already set on entry: no transformation puff, no Final Attack effect.
	set_temporary_stats(info.get("temporary", {}), true)
	name_tag = NameTag.for_character(character_name)
	add_child(name_tag)
	_track(playback)
	# The tombstone lives beside the character: it leaves with it.
	tree_exiting.connect(func() -> void:
		if is_instance_valid(tombstone):
			tombstone.queue_free())


## Whether the character faces left.
func is_facing_left() -> bool:
	return MoveAction.is_facing_left(playback.move_action)


## The layer the character is in (its foothold's, or its ladder's).
func get_layer() -> int:
	return playback.layer


## Wears [param new_look] ([category, item id] pairs).
func set_look(new_look: Array) -> void:
	look = new_look
	avatar.wear(look)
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
			var effect: String = Player.TRANSFORM_ON_LADDER_EFFECT if playback.ladder_rope != null 					else Player.TRANSFORM_EFFECT
			OneShotEffect.play(self, effects.get_animation(effect), Vector2.ZERO, not is_facing_left())
	# The walk pace from the relayed Speed over a base of 100 (assumed: the client's remote speed base is [S]).
	var speed: int = BASE_SPEED + (int(temporary[TemporaryStats.SPEED][0]) if temporary.has(TemporaryStats.SPEED) else 0)
	avatar.walk_delay_speed = maxi(speed + MovementAttributes.SPEED_BONUS, Player.WALK_DELAY_MIN_SPEED)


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
