## The client's options (decomp/spec/ui-windows.md 72-73a; the Options window edits them): kept in the clone's own
## ConfigFile ([constant CONFIG_PATH]) like the client's local settings. The social toggles are per character (their
## own section). Values are the client's raw ones (a volume 0-19, a skill opacity 0-80 / 0-100, the HP / MP warning
## 0-19, …). [method apply] pushes the ones other systems read (the volumes into [Sfx], the resolution into the
## screen scaler). The graphic quality and memory options aren't kept (the user's call).
class_name GameOptions
extends RefCounted

## An option changed (after [method set_value] or a load), by key.
signal changed(key: String)
## [method apply] pushed the options (the field's BGM follows the volume).
signal applied

const CONFIG_PATH: String = "user://options.cfg"
## Where the options are kept (tests point it elsewhere).
static var config_path: String = CONFIG_PATH
const SECTION: String = "options"
const SOCIAL_SECTION: String = "social/%s"

## Key → [default, min, max] (bools as 0 / 1).
const DEFAULTS: Dictionary[String, Array] = {
	# Graphic.
	"resolution": [3, 0, 9],
	"fullscreen": [0, 0, 1],
	"windowed_hotkey": [1, 0, 1],
	"vsync": [1, 0, 1],
	"ui_size": [0, 0, 2],
	"ui_alpha": [0, 0, 1],
	"skill_alpha_mine": [80, 0, 80],
	"skill_alpha_other": [100, 0, 100],
	"damage_effect": [0, 0, 5],
	"damage_skin": [3, 0, 3],
	"pet_back": [1, 0, 1],
	# Sound.
	"volume_master": [19, 0, 19],
	"volume_bgm": [15, 0, 19],
	"volume_se": [15, 0, 19],
	"volume_mob": [15, 0, 19],
	"volume_skill": [15, 0, 19],
	"mute_master": [0, 0, 1],
	"mute_bgm": [0, 0, 1],
	"mute_se": [0, 0, 1],
	"mute_mob": [0, 0, 1],
	"mute_skill": [0, 0, 1],
	# Game.
	"mob_info": [3, 0, 3],
	"shot_format": [1, 1, 2],
	"shot_location": [0, 0, 2],
	"shot_burst": [0, 0, 1],
	"shot_count": [5, 2, 10],
	"shot_auto": [1, 0, 1],
	"language": [0, 0, 0],
	# Clone-only: Discord Rich Presence, off by default (the user, 2026-10-25; Options' Social tab).
	"discord_presence": [0, 0, 1],
	# Controller.
	"controller": [0, 0, 1],
	"stick_sensitivity": [50, 0, 99],
	"dpad_slots": [0, 0, 2],
	"trigger_mode": [0, 0, 1],
}
## Per character, default on (Message Time off, the font size 0); with the quick slot's client-side settings
## (CW's coQuickslot3Rows and coQuickslotHide, default off; ui-windows.md "Binding by drag").
const SOCIAL_DEFAULTS: Dictionary[String, Array] = {
	"quick_slot_3_rows": [0, 0, 1],
	"quick_slot_hidden": [0, 0, 1],
	"whisper": [1, 0, 1],
	"chat_invite": [1, 0, 1],
	"friend_chat": [1, 0, 1],
	"party_invite": [1, 0, 1],
	"trade": [1, 0, 1],
	"friend_request": [1, 0, 1],
	"friend_login": [1, 0, 1],
	"chat_timestamp": [0, 0, 1],
	"chat_font": [0, 0, 3],
	# The HP / MP warning thresholds (soHPFlash / soMPFlash, per character; ui-windows.md 73b).
	"hp_warning": [10, 0, 19],
	"mp_warning": [10, 0, 19],
}

## My Skill Opacity's slider starts at this percent.
const MINE_ALPHA_BASE: int = 20

static var instance: GameOptions

var values: Dictionary = { }
var social: Dictionary = { }
## Whose social options are loaded ("" for none).
var character_name: String = ""
var _config := ConfigFile.new()


## The options (loaded on first use).
static func get_options() -> GameOptions:
	if instance == null:
		instance = GameOptions.new()
		instance.load_options()
	return instance


func load_options() -> void:
	_config = ConfigFile.new()
	_config.load(config_path)
	for key: String in DEFAULTS:
		values[key] = _clamp(DEFAULTS, key, _config.get_value(SECTION, key, DEFAULTS[key][0]))
	# Never saved: the display as it started (the project settings' resolution and window mode).
	if not has_saved_display():
		values["resolution"] = maxi(ScreenResolution.RESOLUTIONS.find(ScreenResolution.resolution), 0)
		values["fullscreen"] = int(ScreenResolution.is_fullscreen_configured())
	apply()


## Whether the resolution was ever saved from the Options window (it then wins over the project settings).
func has_saved_display() -> bool:
	return _config.has_section_key(SECTION, "resolution")


## Puts the resolution, the window mode and V-Sync into effect (the Options window's OK; a saved display at start).
func apply_display() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or DisplayServer.get_name() == "headless":
		return
	var resolution: Vector2i = ScreenResolution.RESOLUTIONS[get_value("resolution")]
	var ui_size := get_value("ui_size") as ScreenResolution.UiSize
	var ui_size_changed: bool = ui_size != ScreenResolution.ui_size
	ScreenResolution.ui_size = ui_size
	# The window mode first: the scaler fits the window (or the screen) to the mode it finds.
	var mode: Window.Mode = Window.MODE_FULLSCREEN if is_on("fullscreen") else Window.MODE_WINDOWED
	var mode_changed: bool = tree.root.mode != mode
	if mode_changed:
		tree.root.mode = mode
	var scaler: Node = tree.root.get_node_or_null(^"ScreenScaler")
	if (
		scaler != null
		and (
			mode_changed or ui_size_changed or resolution != ScreenResolution.resolution
			or ScreenResolution.get_world_size(resolution) != ScreenResolution.world_size
		)
	):
		scaler.call(&"set_resolution", resolution)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if is_on("vsync") else DisplayServer.VSYNC_DISABLED)


## Loads [param name]'s social options (its own section).
func load_social(name_text: String) -> void:
	character_name = name_text
	for key: String in SOCIAL_DEFAULTS:
		social[key] = _clamp(
			SOCIAL_DEFAULTS,
			key,
			_config.get_value(SOCIAL_SECTION % name_text, key, SOCIAL_DEFAULTS[key][0]),
		)


func get_value(key: String) -> int:
	if SOCIAL_DEFAULTS.has(key):
		return int(social.get(key, SOCIAL_DEFAULTS[key][0]))
	return int(values.get(key, DEFAULTS.get(key, [0])[0]))


func is_on(key: String) -> bool:
	return get_value(key) != 0


## Sets [param key] (clamped) without saving; [method save] keeps them.
func set_value(key: String, value: int) -> void:
	if SOCIAL_DEFAULTS.has(key):
		social[key] = _clamp(SOCIAL_DEFAULTS, key, value)
	else:
		values[key] = _clamp(DEFAULTS, key, value)
	changed.emit(key)


func save() -> void:
	for key: String in values:
		_config.set_value(SECTION, key, values[key])
	if not character_name.is_empty():
		for key: String in social:
			_config.set_value(SOCIAL_SECTION % character_name, key, social[key])
	_config.save(config_path)


## A copy of every value (the window's Cancel puts it back).
func snapshot() -> Dictionary:
	return { "values": values.duplicate(), "social": social.duplicate() }


func restore(saved: Dictionary) -> void:
	values = (saved.get("values", { }) as Dictionary).duplicate()
	social = (saved.get("social", { }) as Dictionary).duplicate()
	apply()


## Pushes the options other systems read: the volumes and mutes.
func apply() -> void:
	Sfx.master = get_value("volume_master")
	Sfx.bgm_setting = get_value("volume_bgm")
	Sfx.general_setting = get_value("volume_se")
	Sfx.mob_setting = get_value("volume_mob")
	Sfx.skill_setting = get_value("volume_skill")
	Sfx.muted = {
		"master": is_on("mute_master"),
		"bgm": is_on("mute_bgm"),
		"general": is_on("mute_se"),
		"mob": is_on("mute_mob"),
		"skill": is_on("mute_skill"),
	}
	Sfx.apply_buses()
	applied.emit()


## A skill effect's opacity (ui-windows.md 73b): mine (from my own input or packets) My Skill Opacity + 20 %, the
## others' Other Skill Opacity; ⌊255 × percent / 100⌋, at least 1, as a 0–1 alpha.
static func get_skill_alpha(mine: bool) -> float:
	var options: GameOptions = get_options()
	var percent: int = (
		options.get_value("skill_alpha_mine") + MINE_ALPHA_BASE
		if mine
		else options.get_value("skill_alpha_other")
	)
	return maxi(floori(255.0 * percent / 100.0), 1) / 255.0


static func _clamp(table: Dictionary[String, Array], key: String, value: Variant) -> int:
	var limits: Array = table[key]
	return clampi(int(value), int(limits[1]), int(limits[2]))
