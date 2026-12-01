## GameOptions (core/game_options.gd; ui-windows.md 72-73b): defaults, clamping, per-character
## social options, the save / load round trip, the Cancel snapshot, what apply pushes into Sfx and
## the skill effect opacity. The options file is redirected to user://gut_tmp/core/.
extends "res://test/fixtures/cw_test.gd"

const TMP_DIR: String = "user://gut_tmp/core"
const TMP_PATH: String = "user://gut_tmp/core/options.cfg"

var _config_path: String
var _instance: GameOptions
var _sfx: Array


func before_each() -> void:
	_config_path = GameOptions.config_path
	_instance = GameOptions.instance
	_sfx = [
		Sfx.master,
		Sfx.bgm_setting,
		Sfx.general_setting,
		Sfx.mob_setting,
		Sfx.skill_setting,
		Sfx.muted.duplicate(),
	]
	DirAccess.make_dir_recursive_absolute(TMP_DIR)
	DirAccess.remove_absolute(TMP_PATH)
	GameOptions.config_path = TMP_PATH


func after_each() -> void:
	GameOptions.config_path = _config_path
	GameOptions.instance = _instance
	Sfx.master = _sfx[0]
	Sfx.bgm_setting = _sfx[1]
	Sfx.general_setting = _sfx[2]
	Sfx.mob_setting = _sfx[3]
	Sfx.skill_setting = _sfx[4]
	Sfx.muted = _sfx[5]
	Sfx.apply_buses()
	DirAccess.remove_absolute(TMP_PATH)


func after_all() -> void:
	DirAccess.remove_absolute(TMP_DIR)


func make_loaded() -> GameOptions:
	var options := GameOptions.new()
	options.load_options()
	return options


func test_never_saved_options_take_the_defaults() -> void:
	var options: GameOptions = make_loaded()
	assert_false(options.has_saved_display())
	for key: String in GameOptions.DEFAULTS:
		if key in ["resolution", "fullscreen"]:
			continue
		assert_eq(options.get_value(key), GameOptions.DEFAULTS[key][0], key)
	# The display comes from the running resolution and the project setting.
	var expected: int = maxi(ScreenResolution.RESOLUTIONS.find(ScreenResolution.resolution), 0)
	assert_eq(options.get_value("resolution"), expected)
	assert_eq(options.get_value("fullscreen"), int(ScreenResolution.is_fullscreen_configured()))


func test_default_tables_snapshot() -> void:
	assert_snapshot(
		"core/game_options_defaults",
		[GameOptions.DEFAULTS, GameOptions.SOCIAL_DEFAULTS],
	)
	assert_eq(GameOptions.CONFIG_PATH, "user://options.cfg")
	assert_eq(GameOptions.DEFAULTS["volume_master"], [19, 0, 19])
	assert_eq(GameOptions.DEFAULTS["resolution"], [3, 0, 9])
	assert_eq(GameOptions.SOCIAL_DEFAULTS["hp_warning"], [10, 0, 19])


func test_social_defaults_before_loading_a_character() -> void:
	var options: GameOptions = make_loaded()
	assert_eq(options.get_value("whisper"), 1)
	assert_eq(options.get_value("chat_timestamp"), 0)
	assert_eq(options.get_value("hp_warning"), 10)


## An unknown key is an error (503fab6): reading it gives 0, setting it does
## nothing and announces no change.
func test_unknown_keys_are_errors() -> void:
	var options: GameOptions = make_loaded()
	watch_signals(options)
	assert_eq(options.get_value("no_such_option"), 0)
	assert_push_error("Unknown option: no_such_option")
	options.set_value("no_such_option", 3)
	assert_push_error("Unknown option: no_such_option")
	assert_signal_not_emitted(options, "changed")
	assert_false(options.values.has("no_such_option"))
	assert_false(options.social.has("no_such_option"))


## The key constants name the config file's keys, and the defaults are keyed
## by them.
func test_key_constants_name_the_defaults() -> void:
	assert_eq(GameOptions.DAMAGE_EFFECT, &"damage_effect")
	assert_eq(GameOptions.VOLUME_BGM, &"volume_bgm")
	assert_eq(GameOptions.DISCORD_PRESENCE, &"discord_presence")
	assert_eq(GameOptions.HP_WARNING, &"hp_warning")
	assert_eq(GameOptions.DEFAULTS[GameOptions.DAMAGE_EFFECT], [0, 0, 5])
	assert_eq(GameOptions.SOCIAL_DEFAULTS[GameOptions.WHISPER], [1, 0, 1])
	var options: GameOptions = make_loaded()
	options.set_value(GameOptions.VOLUME_BGM, 7)
	assert_eq(options.get_value("volume_bgm"), 7, "a constant and its string are the same key")


## get_loaded gives the current options without loading any; setting the
## instance announces it through GameOptions.events (503fab6).
func test_instance_is_announced_and_get_loaded_does_not_load() -> void:
	GameOptions.instance = null
	assert_null(GameOptions.get_loaded())
	assert_false(FileAccess.file_exists(TMP_PATH))
	watch_signals(GameOptions.events)
	var options: GameOptions = make_loaded()
	GameOptions.instance = options
	assert_signal_emitted_with_parameters(GameOptions.events, "instance_set", [options])
	assert_same(GameOptions.get_loaded(), options)
	assert_same(GameOptions.get_options(), options, "an instance is kept, not reloaded")


func test_set_value_clamps_to_the_range() -> void:
	var options: GameOptions = make_loaded()
	options.set_value("volume_bgm", 40)
	assert_eq(options.get_value("volume_bgm"), 19)
	options.set_value("volume_bgm", -3)
	assert_eq(options.get_value("volume_bgm"), 0)
	options.set_value("shot_format", 0)
	assert_eq(options.get_value("shot_format"), 1)
	options.set_value("shot_count", 11)
	assert_eq(options.get_value("shot_count"), 10)
	options.set_value("hp_warning", 30)
	assert_eq(options.get_value("hp_warning"), 19)
	assert_false(options.is_on("mute_master"))
	options.set_value("mute_master", 5)
	assert_true(options.is_on("mute_master"))
	assert_eq(options.get_value("mute_master"), 1)


func test_set_value_signals_the_key() -> void:
	var options: GameOptions = make_loaded()
	watch_signals(options)
	options.set_value("volume_se", 3)
	assert_signal_emitted_with_parameters(options, "changed", ["volume_se"])


func test_save_and_load_round_trip() -> void:
	var options: GameOptions = make_loaded()
	options.load_social("Tester")
	options.set_value("volume_bgm", 7)
	options.set_value("resolution", 5)
	options.set_value("damage_skin", 1)
	options.set_value("whisper", 0)
	options.set_value("hp_warning", 4)
	options.save()
	assert_true(FileAccess.file_exists(TMP_PATH))
	var loaded: GameOptions = make_loaded()
	assert_true(loaded.has_saved_display())
	assert_eq(loaded.get_value("volume_bgm"), 7)
	assert_eq(loaded.get_value("resolution"), 5, "a saved display wins over the project settings")
	assert_eq(loaded.get_value("damage_skin"), 1)
	loaded.load_social("Tester")
	assert_eq(loaded.character_name, "Tester")
	assert_eq(loaded.get_value("whisper"), 0)
	assert_eq(loaded.get_value("hp_warning"), 4)
	loaded.load_social("Someone")
	assert_eq(loaded.get_value("whisper"), 1, "social options are per character")


func test_saved_file_layout() -> void:
	var options: GameOptions = make_loaded()
	options.load_social("Tester")
	options.set_value("chat_font", 2)
	options.save()
	var file := ConfigFile.new()
	assert_eq(file.load(TMP_PATH), OK)
	assert_eq(file.get_value("options", "volume_master"), 19)
	assert_eq(file.get_value("social/Tester", "chat_font"), 2)
	assert_eq(file.get_section_keys("options").size(), GameOptions.DEFAULTS.size())


func test_load_clamps_edited_values() -> void:
	var file := ConfigFile.new()
	file.set_value("options", "volume_bgm", 99)
	file.set_value("options", "shot_count", 1)
	file.set_value("social/Tester", "chat_font", 9)
	file.save(TMP_PATH)
	var options: GameOptions = make_loaded()
	options.load_social("Tester")
	assert_eq(options.get_value("volume_bgm"), 19)
	assert_eq(options.get_value("shot_count"), 2)
	assert_eq(options.get_value("chat_font"), 3)
	assert_false(options.has_saved_display(), "only a saved resolution counts")


func test_snapshot_and_restore() -> void:
	var options: GameOptions = make_loaded()
	options.load_social("Tester")
	var saved: Dictionary = options.snapshot()
	options.set_value("volume_mob", 2)
	options.set_value("trade", 0)
	options.restore(saved)
	assert_eq(options.get_value("volume_mob"), 15)
	assert_eq(options.get_value("trade"), 1)
	saved["values"]["volume_mob"] = 1
	assert_eq(options.get_value("volume_mob"), 15, "restore copies")


func test_apply_pushes_volumes_and_mutes_into_sfx() -> void:
	var options: GameOptions = make_loaded()
	options.set_value("volume_master", 10)
	options.set_value("volume_bgm", 7)
	options.set_value("volume_se", 6)
	options.set_value("volume_mob", 5)
	options.set_value("volume_skill", 4)
	options.set_value("mute_mob", 1)
	watch_signals(options)
	options.apply()
	assert_signal_emitted(options, "applied")
	assert_eq(
		[Sfx.master, Sfx.bgm_setting, Sfx.general_setting, Sfx.mob_setting, Sfx.skill_setting],
		[10, 7, 6, 5, 4],
	)
	assert_eq(
		Sfx.muted,
		{ "master": false, "bgm": false, "general": false, "mob": true, "skill": false },
	)


## ui-windows.md 73b: mine is My Skill Opacity + 20 %, others' Other Skill Opacity;
## floor(255 * percent / 100), at least 1, over 255.
func test_skill_alpha() -> void:
	var options: GameOptions = make_loaded()
	GameOptions.instance = options
	assert_eq(GameOptions.get_skill_alpha(true), 1.0)
	assert_eq(GameOptions.get_skill_alpha(false), 1.0)
	options.set_value("skill_alpha_mine", 0)
	assert_eq(GameOptions.get_skill_alpha(true), 51.0 / 255.0)
	options.set_value("skill_alpha_other", 0)
	assert_eq(GameOptions.get_skill_alpha(false), 1.0 / 255.0)
	options.set_value("skill_alpha_other", 33)
	assert_eq(GameOptions.get_skill_alpha(false), 84.0 / 255.0)
