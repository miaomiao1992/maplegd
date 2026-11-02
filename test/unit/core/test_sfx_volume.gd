## Sfx's volume rules (core/sfx.gd; audio.md rules 9, 16 and Formulas): the effective volume
## 5 * (floor(v * m / 20) + 1), mutes, and the distance volume (100 within 250 px,
## trunc(120 - 0.08 d) to 1000 px, else 40). Statics are restored after each test.
extends "res://test/fixtures/cw_test.gd"

var _master: int
var _muted: Dictionary[String, bool]
var _listener: Callable
var _listener_at: Variant = Vector2.ZERO


func before_each() -> void:
	_master = Sfx.master
	_muted = Sfx.muted.duplicate()
	_listener = Sfx.get_listener
	Sfx.master = Sfx.DEFAULT_MASTER
	Sfx.muted = { }


func after_each() -> void:
	Sfx.master = _master
	Sfx.muted = _muted
	Sfx.get_listener = _listener


func get_listener_at() -> Variant:
	return _listener_at


func test_effective_volume_formula() -> void:
	assert_eq(Sfx.effective(15), 75, "the defaults: 5 * (15 * 19 / 20 + 1)")
	assert_eq(Sfx.effective(19), 95)
	assert_eq(Sfx.effective(1), 5)
	assert_eq(Sfx.effective(0), 0)
	Sfx.master = 10
	assert_eq(Sfx.effective(15), 40)
	Sfx.master = 0
	assert_eq(Sfx.effective(15), 0)


func test_effective_volume_table_snapshot() -> void:
	var table: Array = []
	for master: int in [0, 1, 10, 19]:
		Sfx.master = master
		var row: Array[int] = []
		for setting: int in 20:
			row.append(Sfx.effective(setting))
		table.append(row)
	assert_snapshot("core/sfx_effective_volume", table)


func test_mutes() -> void:
	Sfx.muted = { "bgm": true }
	assert_eq(Sfx.effective(15, "bgm"), 0)
	assert_eq(Sfx.effective(15, "mob"), 75)
	Sfx.muted = { "master": true }
	assert_eq(Sfx.effective(15, "mob"), 0, "the master mute silences everything")


func test_distance_volume() -> void:
	Sfx.get_listener = get_listener_at
	_listener_at = Vector2(100, 0)
	assert_eq(Sfx.get_distance_volume(Vector2(100, 0)), 100)
	assert_eq(Sfx.get_distance_volume(Vector2(349, 0)), 100, "under 250 px")
	assert_eq(Sfx.get_distance_volume(Vector2(350, 0)), 100, "120 - 20")
	assert_eq(Sfx.get_distance_volume(Vector2(600, 0)), 80)
	assert_eq(Sfx.get_distance_volume(Vector2(1100, 0)), 40, "1000 px: 120 - 80")
	assert_eq(Sfx.get_distance_volume(Vector2(1101, 0)), 40, "beyond: the far volume")
	assert_eq(Sfx.get_distance_volume(Vector2(100, 413)), 86, "trunc(120 - 33.04)")


func test_distance_volume_without_a_listener() -> void:
	Sfx.get_listener = Callable()
	assert_eq(Sfx.get_distance_volume(Vector2.ZERO), Sfx.FAR_VOLUME)
	Sfx.get_listener = get_listener_at
	_listener_at = null
	assert_eq(Sfx.get_distance_volume(Vector2.ZERO), 40)


## The output gain curve (audio.md Formulas "Output gain"): far steeper than linear at the low end, so the sliders are
## heard across their range (the user, 2026-11-02: the BGM slider seemed to do nothing).
func test_output_gain_follows_sound_dll() -> void:
	var expected: Dictionary[int, float] = {
		95: -1.99,
		75: -3.96,
		50: -8.32,
		25: -19.19,
		10: -39.79,
		5: -56.80,
		1: -83.26,
	}
	for level: int in expected:
		assert_almost_eq(Sfx.get_gain_db(level), expected[level], 0.001, str(level))
	assert_eq(Sfx.get_gain_db(128), 0.0, "full scale")
	assert_lt(Sfx.get_gain_db(0), -79.0, "silent")
