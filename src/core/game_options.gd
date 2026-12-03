## The client's options (decomp/spec/ui-windows.md 72-73a; the Options window edits them): kept in the clone's own
## ConfigFile ([constant CONFIG_PATH]) like the client's local settings. The social toggles are per character (their
## own section). Values are the client's raw ones (a volume 0-19, a skill opacity 0-80 / 0-100, the HP / MP warning
## 0-19, …). [method apply] pushes the ones other systems read (the volumes into [Sfx], the resolution into the
## screen scaler). The graphic quality and memory options aren't kept (by choice).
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

# The option keys (the names in the config file), for get_value / set_value / is_on.
# Graphic.
const RESOLUTION: StringName = &"resolution"
const FULLSCREEN: StringName = &"fullscreen"
const WINDOWED_HOTKEY: StringName = &"windowed_hotkey"
const VSYNC: StringName = &"vsync"
const UI_SIZE: StringName = &"ui_size"
const UI_ALPHA: StringName = &"ui_alpha"
const SKILL_ALPHA_MINE: StringName = &"skill_alpha_mine"
const SKILL_ALPHA_OTHER: StringName = &"skill_alpha_other"
const DAMAGE_EFFECT: StringName = &"damage_effect"
const DAMAGE_SKIN: StringName = &"damage_skin"
const PET_BACK: StringName = &"pet_back"
# Sound.
const VOLUME_MASTER: StringName = &"volume_master"
const VOLUME_BGM: StringName = &"volume_bgm"
const VOLUME_SE: StringName = &"volume_se"
const VOLUME_MOB: StringName = &"volume_mob"
const VOLUME_SKILL: StringName = &"volume_skill"
const MUTE_MASTER: StringName = &"mute_master"
const MUTE_BGM: StringName = &"mute_bgm"
const MUTE_SE: StringName = &"mute_se"
const MUTE_MOB: StringName = &"mute_mob"
const MUTE_SKILL: StringName = &"mute_skill"
## Clone-only: the game is silent while its window isn't focused (Options' Sound tab).
const MUTE_UNFOCUSED: StringName = &"mute_unfocused"
# Game.
const MOB_INFO: StringName = &"mob_info"
const SHOT_FORMAT: StringName = &"shot_format"
const SHOT_LOCATION: StringName = &"shot_location"
const SHOT_BURST: StringName = &"shot_burst"
const SHOT_COUNT: StringName = &"shot_count"
const SHOT_AUTO: StringName = &"shot_auto"
const LANGUAGE: StringName = &"language"
## The selected chat tab's index (CW's goChatTab; ui-drawing.md "Chat log resize", the saved keys).
const CHAT_TAB: StringName = &"chat_tab"
# Clone-only.
const DISCORD_PRESENCE: StringName = &"discord_presence"
# Controller.
const CONTROLLER: StringName = &"controller"
const STICK_SENSITIVITY: StringName = &"stick_sensitivity"
const DPAD_SLOTS: StringName = &"dpad_slots"
const TRIGGER_MODE: StringName = &"trigger_mode"
# Social, per character ([constant SOCIAL_DEFAULTS]).
const QUICK_SLOT_3_ROWS: StringName = &"quick_slot_3_rows"
const QUICK_SLOT_HIDDEN: StringName = &"quick_slot_hidden"
const WHISPER: StringName = &"whisper"
const CHAT_INVITE: StringName = &"chat_invite"
const FRIEND_CHAT: StringName = &"friend_chat"
const PARTY_INVITE: StringName = &"party_invite"
const TRADE: StringName = &"trade"
const FRIEND_REQUEST: StringName = &"friend_request"
const FRIEND_LOGIN: StringName = &"friend_login"
const CHAT_TIMESTAMP: StringName = &"chat_timestamp"
const CHAT_FONT: StringName = &"chat_font"
const HP_WARNING: StringName = &"hp_warning"
const MP_WARNING: StringName = &"mp_warning"

## Key → [default, min, max] (bools as 0 / 1).
const DEFAULTS: Dictionary[String, Array] = {
	# Graphic.
	RESOLUTION: [3, 0, 9],
	FULLSCREEN: [0, 0, 1],
	WINDOWED_HOTKEY: [1, 0, 1],
	VSYNC: [1, 0, 1],
	UI_SIZE: [0, 0, 2],
	UI_ALPHA: [0, 0, 1],
	SKILL_ALPHA_MINE: [80, 0, 80],
	SKILL_ALPHA_OTHER: [100, 0, 100],
	DAMAGE_EFFECT: [0, 0, 5],
	DAMAGE_SKIN: [3, 0, 3],
	PET_BACK: [1, 0, 1],
	# Sound.
	VOLUME_MASTER: [19, 0, 19],
	VOLUME_BGM: [15, 0, 19],
	VOLUME_SE: [15, 0, 19],
	VOLUME_MOB: [15, 0, 19],
	VOLUME_SKILL: [15, 0, 19],
	MUTE_MASTER: [0, 0, 1],
	MUTE_BGM: [0, 0, 1],
	MUTE_SE: [0, 0, 1],
	MUTE_MOB: [0, 0, 1],
	MUTE_SKILL: [0, 0, 1],
	MUTE_UNFOCUSED: [1, 0, 1],
	# Game.
	MOB_INFO: [3, 0, 3],
	SHOT_FORMAT: [1, 1, 2],
	SHOT_LOCATION: [0, 0, 2],
	SHOT_BURST: [0, 0, 1],
	SHOT_COUNT: [5, 2, 10],
	SHOT_AUTO: [1, 0, 1],
	LANGUAGE: [0, 0, 0],
	# 0 is the All tab; the chat log falls back to it for an index past its tabs.
	CHAT_TAB: [0, 0, 6],
	# Clone-only: Discord Rich Presence, off by default (Options' Social tab).
	DISCORD_PRESENCE: [0, 0, 1],
	# Controller.
	CONTROLLER: [0, 0, 1],
	STICK_SENSITIVITY: [50, 0, 99],
	DPAD_SLOTS: [0, 0, 2],
	TRIGGER_MODE: [0, 0, 1],
}
## Per character, default on (Message Time off, the font size 0); with the quick slot's client-side settings
## (CW's coQuickslot3Rows and coQuickslotHide, default off; ui-windows.md "Binding by drag").
const SOCIAL_DEFAULTS: Dictionary[String, Array] = {
	QUICK_SLOT_3_ROWS: [0, 0, 1],
	QUICK_SLOT_HIDDEN: [0, 0, 1],
	WHISPER: [1, 0, 1],
	CHAT_INVITE: [1, 0, 1],
	FRIEND_CHAT: [1, 0, 1],
	PARTY_INVITE: [1, 0, 1],
	TRADE: [1, 0, 1],
	FRIEND_REQUEST: [1, 0, 1],
	FRIEND_LOGIN: [1, 0, 1],
	CHAT_TIMESTAMP: [0, 0, 1],
	CHAT_FONT: [0, 0, 3],
	# The HP / MP warning thresholds (soHPFlash / soMPFlash, per character; ui-windows.md 73b).
	HP_WARNING: [10, 0, 19],
	MP_WARNING: [10, 0, 19],
}

## My Skill Opacity's slider starts at this percent.
const MINE_ALPHA_BASE: int = 20

## Where changes of [member instance] are announced.
static var events := Events.new()
## The loaded options ([method get_options] loads them on first use; tests swap them).
static var instance: GameOptions:
	set(value):
		instance = value
		events.instance_set.emit(value)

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


## The options once something has loaded them, else null (without loading them, unlike [method get_options]).
static func get_loaded() -> GameOptions:
	return instance


func load_options() -> void:
	_config = ConfigFile.new()
	_config.load(config_path)
	for key: String in DEFAULTS:
		values[key] = _clamp(DEFAULTS, key, _config.get_value(SECTION, key, DEFAULTS[key][0]))
	# Never saved: the display as it started (the project settings' resolution and window mode).
	if not has_saved_display():
		values[RESOLUTION] = maxi(ScreenResolution.RESOLUTIONS.find(ScreenResolution.resolution), 0)
		values[FULLSCREEN] = int(ScreenResolution.is_fullscreen_configured())
	apply()


## Whether the resolution was ever saved from the Options window (it then wins over the project settings).
func has_saved_display() -> bool:
	return _config.has_section_key(SECTION, RESOLUTION)


## Puts the resolution, the window mode and V-Sync into effect (the Options window's OK; a saved display at start).
func apply_display() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or DisplayServer.get_name() == "headless":
		return
	var resolution: Vector2i = ScreenResolution.RESOLUTIONS[get_value(RESOLUTION)]
	var ui_size := get_value(UI_SIZE) as ScreenResolution.UiSize
	var ui_size_changed: bool = ui_size != ScreenResolution.ui_size
	ScreenResolution.ui_size = ui_size
	# The window mode first: the scaler fits the window (or the screen) to the mode it finds.
	# Exclusive: Windows' multi-window full screen can leave the taskbar over the game.
	var mode: Window.Mode = Window.MODE_EXCLUSIVE_FULLSCREEN if is_on(FULLSCREEN) else Window.MODE_WINDOWED
	var mode_changed: bool = tree.root.mode != mode
	if mode_changed:
		tree.root.mode = mode
	var scaler: ScreenScalerNode = ScreenScalerNode.of(tree.root)
	# Leaving full screen, Windows restores the old window rectangle a moment later, over the size just set: the
	# window is fitted again once that's done.
	if mode_changed and mode == Window.MODE_WINDOWED and scaler != null:
		scaler.refit_window_later()
	if (
		scaler != null
		and (
			mode_changed or ui_size_changed or resolution != ScreenResolution.resolution
			or ScreenResolution.get_logical_size(resolution) != ScreenResolution.world_size
		)
	):
		scaler.set_resolution(resolution)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if is_on(VSYNC) else DisplayServer.VSYNC_DISABLED)
	# A driver can ignore V-Sync: the monitor's refresh rate caps the frames too.
	var refresh: float = DisplayServer.screen_get_refresh_rate()
	Engine.max_fps = roundi(refresh) if is_on(VSYNC) and refresh > 0.0 else 0


## Loads [param name]'s social options (its own section).
func load_social(name_text: String) -> void:
	character_name = name_text
	for key: String in SOCIAL_DEFAULTS:
		social[key] = _clamp(
			SOCIAL_DEFAULTS,
			key,
			_config.get_value(SOCIAL_SECTION % name_text, key, SOCIAL_DEFAULTS[key][0]),
		)


## Option [param key]'s value; an unknown key is an error (0).
func get_value(key: String) -> int:
	if SOCIAL_DEFAULTS.has(key):
		return int(social.get(key, SOCIAL_DEFAULTS[key][0]))
	if not DEFAULTS.has(key):
		push_error("Unknown option: %s" % key)
		return 0
	return int(values.get(key, DEFAULTS[key][0]))


func is_on(key: String) -> bool:
	return get_value(key) != 0


## Sets [param key] (clamped) without saving; [method save] keeps them. An unknown key is an error.
func set_value(key: String, value: int) -> void:
	if SOCIAL_DEFAULTS.has(key):
		social[key] = _clamp(SOCIAL_DEFAULTS, key, value)
	elif DEFAULTS.has(key):
		values[key] = _clamp(DEFAULTS, key, value)
	else:
		push_error("Unknown option: %s" % key)
		return
	changed.emit(key)


func save() -> void:
	for key: String in values:
		_config.set_value(SECTION, key, values[key])
	if not character_name.is_empty():
		for key: String in social:
			_config.set_value(SOCIAL_SECTION % character_name, key, social[key])
	_config.save(config_path)


## Sets [param key] and writes it alone to the file, leaving the other options as last saved (a choice made
## outside the Options window, like the chat tab, while that window may hold unsaved edits).
func save_value(key: String, value: int) -> void:
	set_value(key, value)
	if SOCIAL_DEFAULTS.has(key):
		if not character_name.is_empty():
			_config.set_value(SOCIAL_SECTION % character_name, key, social[key])
	elif DEFAULTS.has(key):
		_config.set_value(SECTION, key, values[key])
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
	Sfx.master = get_value(VOLUME_MASTER)
	Sfx.bgm_setting = get_value(VOLUME_BGM)
	Sfx.general_setting = get_value(VOLUME_SE)
	Sfx.mob_setting = get_value(VOLUME_MOB)
	Sfx.skill_setting = get_value(VOLUME_SKILL)
	Sfx.mute_unfocused = is_on(MUTE_UNFOCUSED)
	Sfx.muted = {
		"master": is_on(MUTE_MASTER),
		"bgm": is_on(MUTE_BGM),
		"general": is_on(MUTE_SE),
		"mob": is_on(MUTE_MOB),
		"skill": is_on(MUTE_SKILL),
	}
	Sfx.apply_buses()
	applied.emit()


## A skill effect's opacity (ui-windows.md 73b): mine (from my own input or packets) My Skill Opacity + 20 %, the
## others' Other Skill Opacity; ⌊255 × percent / 100⌋, at least 1, as a 0–1 alpha.
static func get_skill_alpha(mine: bool) -> float:
	var options: GameOptions = get_options()
	var percent: int = (
		options.get_value(SKILL_ALPHA_MINE) + MINE_ALPHA_BASE
		if mine
		else options.get_value(SKILL_ALPHA_OTHER)
	)
	return maxi(floori(255.0 * percent / 100.0), 1) / 255.0


static func _clamp(table: Dictionary[String, Array], key: String, value: Variant) -> int:
	var limits: Array = table[key]
	return clampi(int(value), int(limits[1]), int(limits[2]))


## The class's own signals: a script class has no static signals.
class Events:
	extends RefCounted

	## [member GameOptions.instance] was set: the options were loaded (before their values are read in, then
	## [signal GameOptions.applied] follows), or swapped for others.
	signal instance_set(options: GameOptions)
