## Plays sound effects ([method Assets.sound] names such as "Game/LevelUp" or "Mob/0000003/Die"; decomp/spec/audio.md):
## each on its own short-lived player under the scene tree's root, so it outlives the node that asked for it (a dying
## mob, a map change). A name with numbered children plays one of them at random. A minimum gap per name keeps
## sounds like "Game/DropItem" from piling up.
## - Categories (rule 8): "Skill…" sounds (and Weapon Attack2) are skill SE, "Mob…" mob SE, the rest general SE;
##   each plays at its category's volume.
## - Distance (rule 9): a sound with a world point plays at 100 within 250 px of the character, trunc(120 − 0.08 d)
##   up to 1000 px, else 40 (also with no character).
## - Settings (rule 16, Formulas): BGM, general / skill / mob SE each 0–19 (default 15) under a master (default 19);
##   the effective volume is 5 · (⌊v · m / 20⌋ + 1), 0 when muted.
## - Output gain (Formulas "Output gain"): a level L (0–100; 128 is full scale) becomes DirectSound's attenuation,
##   625 − ⌊1280000 / (15 L + 128)⌋ hundredths of a dB ([method get_gain_db]); far steeper than linear at the low end.
## - Buses (default_bus_layout.tres): each category plays on its own bus (BGM, General, Skill, Mob, all sent to
##   Master). The BGM bus is at the gain of the BGM's effective volume ([method apply_buses], on every options
##   change), so a change reaches the playing track. A sound effect's own player takes the gain of its whole level
##   (call × distance × category volume), so a change reaches the next sounds; its bus only mutes. Master stays at
##   0 dB.
class_name Sfx
extends RefCounted

enum Category {
	GENERAL,
	SKILL,
	MOB,
}

## Each category's bus.
const BUSES: Dictionary[Category, StringName] = {
	Category.GENERAL: &"General",
	Category.SKILL: &"Skill",
	Category.MOB: &"Mob",
}
const BGM_BUS: StringName = &"BGM"
## The quietest a bus is set (a 0 volume mutes it instead).
const MIN_LINEAR: float = 0.0001
## The output level at 0 dB (Formulas "Output gain").
const FULL_SCALE: float = 128.0

const DEFAULT_SETTING: int = 15
const DEFAULT_MASTER: int = 19
const NEAR: float = 250.0
const FAR: float = 1000.0
const FAR_VOLUME: int = 40
const MAX_VARIANTS: int = 16

## The volume settings (0–19) and mutes; set by the options when they exist.
static var master: int = DEFAULT_MASTER
static var bgm_setting: int = DEFAULT_SETTING
static var general_setting: int = DEFAULT_SETTING
static var skill_setting: int = DEFAULT_SETTING
static var mob_setting: int = DEFAULT_SETTING
static var muted: Dictionary[String, bool] = { }
## The Options window's clone-only "Mute while unfocused", and whether the game's window has the focus now.
static var mute_unfocused: bool = true
static var window_focused: bool = true
## The local character's world position, for distance volume (null without one).
static var get_listener: Callable = Callable()

## When each gated sound last played (engine ms).
static var _last_played: Dictionary[String, int] = { }


## The effective volume (0–100) of a 0–19 [param setting] under the master (audio.md Formulas).
static func effective(setting: int, mute_key: String = "") -> int:
	if muted.get(mute_key, false) or muted.get("master", false) or setting * master <= 0:
		return 0
	@warning_ignore("integer_division")
	return 5 * (setting * master / 20 + 1)


## The output gain (dB) of level [param level] (0–100 the settings' scale; 128 or more is 0 dB), as Sound.dll's
## DirectSound SetVolume: 625 − ⌊1280000 / (15 L + 128)⌋ hundredths of a dB; 0 or less is silent (audio.md
## Formulas "Output gain").
static func get_gain_db(level: float) -> float:
	if level <= 0.0:
		return linear_to_db(MIN_LINEAR)
	if level >= FULL_SCALE:
		return 0.0
	return (625 - floori(1280000.0 / (15.0 * level + 128.0))) / 100.0


## Sets the BGM bus to its effective volume's gain and each SE bus on or muted (muted at 0). Buses missing from the
## layout are skipped.
static func apply_buses() -> void:
	var volumes: Dictionary[StringName, int] = {
		BGM_BUS: effective(bgm_setting, "bgm"),
		BUSES[Category.GENERAL]: effective(general_setting, "general"),
		BUSES[Category.SKILL]: effective(skill_setting, "skill"),
		BUSES[Category.MOB]: effective(mob_setting, "mob"),
	}
	for bus: StringName in volumes:
		var index: int = AudioServer.get_bus_index(bus)
		if index < 0:
			continue
		AudioServer.set_bus_mute(index, volumes[bus] <= 0)
		AudioServer.set_bus_volume_db(index, get_gain_db(volumes[bus]) if bus == BGM_BUS else 0.0)
	# The Master bus carries everything: silent while the window is in the background, when the option asks.
	AudioServer.set_bus_mute(0, mute_unfocused and not window_focused)


## Plays [param sound_name] from [param node]'s tree, unless it played less than [param gap_ms] ago. With a world
## point [param at] it plays at the distance volume. Missing sounds are skipped quietly.
## [param scale]: a further volume factor (a field sound's own volume, audio.md 5).
static func play(node: Node, sound_name: String, gap_ms: int = 0, at: Variant = null, scale: float = 1.0) -> void:
	if node == null or not node.is_inside_tree() or DisplayServer.get_name() == "headless":
		return
	var now: int = Time.get_ticks_msec()
	if gap_ms > 0 and now - _last_played.get(sound_name, -gap_ms) < gap_ms:
		return
	var stream: AudioStream = _get_stream(sound_name)
	if stream == null:
		return
	_last_played[sound_name] = now
	# A muted category plays nothing; else the level is call × distance × category volume (0–100), through the gain
	# curve.
	var category: int = _category_volume(sound_name)
	if category <= 0:
		return
	var volume: float = scale
	if at != null:
		volume *= get_distance_volume(at) / 100.0
	if volume <= 0.0:
		return
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.bus = BUSES[_get_category(sound_name)]
	player.volume_db = get_gain_db(volume * category)
	player.finished.connect(player.queue_free)
	# Deferred, with autoplay: the root may be busy adding children (a sound asked for while a map loads).
	player.autoplay = true
	node.get_tree().root.add_child.call_deferred(player)


## The distance volume (0–100) of a sound at world point [param at] (rule 9).
static func get_distance_volume(at: Vector2) -> int:
	if not get_listener.is_valid():
		return FAR_VOLUME
	var listener: Variant = get_listener.call()
	if listener == null:
		return FAR_VOLUME
	var distance: float = (listener as Vector2).distance_to(at)
	if distance < NEAR:
		return 100
	if distance <= FAR:
		return int(120.0 - 0.08 * distance)
	return FAR_VOLUME


## The use sound of item [param item_id]: "Item/<8 digits>/Use", falling back to id / 10000 × 10000 for Use items
## without their own (items.md "Using items").
static func play_item_use(node: Node, item_id: int) -> void:
	var own: String = "Item/%08d/Use" % item_id
	@warning_ignore("integer_division")
	play(node, own if _get_stream(own) != null else "Item/%08d/Use" % (item_id / 10000 * 10000))


## The stream of [param sound_name], or a random one of its numbered children (rule 7).
static func _get_stream(sound_name: String) -> AudioStream:
	var stream: AudioStream = Assets.sound(sound_name)
	if stream != null:
		return stream
	var variants: Array[AudioStream] = []
	for index: int in MAX_VARIANTS:
		var variant: AudioStream = Assets.sound("%s/%d" % [sound_name, index])
		if variant == null:
			break
		variants.append(variant)
	return variants.pick_random() if not variants.is_empty() else null


static func _category_volume(sound_name: String) -> int:
	match _get_category(sound_name):
		Category.SKILL:
			return effective(skill_setting, "skill")
		Category.MOB:
			return effective(mob_setting, "mob")
	return effective(general_setting, "general")


static func _get_category(sound_name: String) -> Category:
	if sound_name.begins_with("Skill") or (sound_name.begins_with("Weapon") and sound_name.ends_with("/Attack2")):
		return Category.SKILL
	if sound_name.begins_with("Mob"):
		return Category.MOB
	return Category.GENERAL
