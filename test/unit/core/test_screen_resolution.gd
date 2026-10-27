## ScreenResolution (core/screen_resolution.gd): the offered resolutions, the world view each shows
## (at most 1366x768, same shape, widths rounded up) and the UI scale per UI Size row (ui.md 14).
extends "res://test/fixtures/cw_test.gd"

var _resolution: Vector2i
var _world_size: Vector2i
var _ui_size: ScreenResolution.UiSize
var _setting: Variant


func before_each() -> void:
	_resolution = ScreenResolution.resolution
	_world_size = ScreenResolution.world_size
	_ui_size = ScreenResolution.ui_size
	_setting = ProjectSettings.get_setting(ScreenResolution.SETTING, null)
	ScreenResolution.ui_size = ScreenResolution.UiSize.DEFAULT


func after_each() -> void:
	ScreenResolution.resolution = _resolution
	ScreenResolution.world_size = _world_size
	ScreenResolution.ui_size = _ui_size
	ProjectSettings.set_setting(ScreenResolution.SETTING, _setting)


func test_offered_resolutions() -> void:
	assert_eq(ScreenResolution.RESOLUTIONS.size(), 10)
	assert_eq(ScreenResolution.RESOLUTIONS[0], Vector2i(800, 600))
	assert_eq(ScreenResolution.RESOLUTIONS[3], Vector2i(1366, 768))
	assert_eq(ScreenResolution.DEFAULT_RESOLUTION, Vector2i(1366, 768))
	assert_eq(ScreenResolution.MAX_WORLD_SIZE, Vector2i(1366, 768))


func test_world_size_default_ratio() -> void:
	assert_eq(ScreenResolution.get_world_size(Vector2i(800, 600)), Vector2i(800, 600))
	assert_eq(ScreenResolution.get_world_size(Vector2i(1366, 768)), Vector2i(1366, 768))
	assert_eq(ScreenResolution.get_world_size(Vector2i(1920, 1080)), Vector2i(1366, 768))
	# 16:10: 768 * 1.6 = 1228.8, rounded up.
	assert_eq(ScreenResolution.get_world_size(Vector2i(1920, 1200)), Vector2i(1229, 768))
	# Wider than 16:9: the width caps and the height follows the shape.
	assert_eq(ScreenResolution.get_world_size(Vector2i(2560, 1080)), Vector2i(1366, 576))


## Ideal Ratio rescales only the UI: the world view is the Default Ratio's (live, the user, 2026-10-27).
func test_world_size_ignores_ideal_ratio() -> void:
	ScreenResolution.ui_size = ScreenResolution.UiSize.IDEAL
	assert_eq(ScreenResolution.get_world_size(Vector2i(1920, 1080)), Vector2i(1366, 768))
	assert_eq(ScreenResolution.get_world_size(Vector2i(2560, 1440)), Vector2i(1366, 768))
	assert_eq(ScreenResolution.get_world_size(Vector2i(3840, 2160)), Vector2i(1366, 768))


func test_ui_scale() -> void:
	assert_eq(ScreenResolution.get_ui_scale(Vector2(1920, 1080)), 1.40625)
	assert_eq(ScreenResolution.get_ui_scale(Vector2(1366, 768)), 1.0)
	assert_eq(ScreenResolution.get_ui_scale(Vector2(800, 600)), 1.0)
	ScreenResolution.ui_size = ScreenResolution.UiSize.DEFAULT_FILTERED
	assert_eq(ScreenResolution.get_ui_scale(Vector2(3840, 2160)), 2.8125)
	ScreenResolution.ui_size = ScreenResolution.UiSize.IDEAL
	assert_eq(ScreenResolution.get_ui_scale(Vector2(2560, 1440)), 2.0)
	assert_eq(ScreenResolution.get_ui_scale(Vector2(2560, 1439)), 1.0)


func test_use_sets_resolution_and_world_size() -> void:
	ScreenResolution.use(Vector2i(1920, 1200))
	assert_eq(ScreenResolution.resolution, Vector2i(1920, 1200))
	assert_eq(ScreenResolution.world_size, Vector2i(1229, 768))


func test_next_resolution_wraps() -> void:
	assert_eq(ScreenResolution.get_next(Vector2i(800, 600)), Vector2i(1024, 768))
	assert_eq(ScreenResolution.get_next(Vector2i(3840, 2160)), Vector2i(800, 600))
	assert_eq(ScreenResolution.get_next(Vector2i(1, 1)), Vector2i(800, 600), "unknown: the first")


func test_configured_resolution_must_be_offered() -> void:
	ProjectSettings.set_setting(ScreenResolution.SETTING, "1920x1080")
	assert_eq(ScreenResolution.get_configured(), Vector2i(1920, 1080))
	ProjectSettings.set_setting(ScreenResolution.SETTING, "1000x1000")
	assert_eq(ScreenResolution.get_configured(), ScreenResolution.DEFAULT_RESOLUTION)
	ProjectSettings.set_setting(ScreenResolution.SETTING, "nonsense")
	assert_eq(ScreenResolution.get_configured(), ScreenResolution.DEFAULT_RESOLUTION)


func test_world_size_table_snapshot() -> void:
	var table: Dictionary = { }
	for ui_size: ScreenResolution.UiSize in ScreenResolution.UiSize.values():
		ScreenResolution.ui_size = ui_size
		var rows: Array = []
		for resolution: Vector2i in ScreenResolution.RESOLUTIONS:
			rows.append(
				[
					resolution,
					ScreenResolution.get_world_size(resolution),
					ScreenResolution.get_ui_scale(resolution),
				]
			)
		table[ui_size] = rows
	assert_snapshot("core/screen_resolution_table", table)
