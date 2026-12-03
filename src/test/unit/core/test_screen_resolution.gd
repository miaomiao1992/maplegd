## ScreenResolution (core/screen_resolution.gd): the offered resolutions, the logical screen each window shows
## (at most 1366x768, the width alone narrowed, widths rounded up), where it is drawn in the window and the UI
## scale per UI Size row (ui.md 13-14).
extends "res://test/fixtures/cw_test.gd"

## The offered resolutions and the window shapes they can end up in (a wide, a tall and a 4:3 window).
const WINDOW_SIZES: Array[Vector2i] = [
	Vector2i(800, 600),
	Vector2i(1024, 768),
	Vector2i(1280, 720),
	Vector2i(1366, 768),
	Vector2i(1920, 1080),
	Vector2i(1920, 1200),
	Vector2i(2560, 1440),
	Vector2i(2560, 1600),
	Vector2i(2732, 1536),
	Vector2i(3840, 2160),
	Vector2i(2560, 768),
	Vector2i(3440, 1440),
	Vector2i(768, 1366),
	Vector2i(1200, 900),
]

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


## Only the width narrows: a window wider than the world view keeps the full 1366x768 and is pillarboxed.
func test_world_size_keeps_the_height_on_a_wide_window() -> void:
	assert_eq(ScreenResolution.get_world_size(Vector2i(2560, 768)), Vector2i(1366, 768))
	assert_eq(ScreenResolution.get_world_size(Vector2i(2560, 1080)), Vector2i(1366, 768))
	assert_eq(ScreenResolution.get_world_size(Vector2i(3440, 1440)), Vector2i(1366, 768))
	# A taller-shaped window narrows instead: 768 * 768 / 1366 = 431.7, rounded up.
	assert_eq(ScreenResolution.get_world_size(Vector2i(768, 1366)), Vector2i(432, 768))
	assert_eq(ScreenResolution.get_world_size(Vector2i(1024, 768)), Vector2i(1024, 768))


## UI Size rescales the UI and leaves the camera alone, so the world view is the same in every mode.
func test_world_size_ignores_the_ui_size() -> void:
	var sizes: Array[Vector2i] = [Vector2i(1920, 1080), Vector2i(2560, 768), Vector2i(3840, 2160)]
	var wanted: Array[Vector2i] = []
	for window: Vector2i in sizes:
		wanted.append(ScreenResolution.get_world_size(window))
	for mode: ScreenResolution.UiSize in ScreenResolution.UiSize.values():
		ScreenResolution.ui_size = mode
		for index: int in sizes.size():
			assert_eq(ScreenResolution.get_world_size(sizes[index]), wanted[index], "mode %d" % mode)


## The UI's own screen: the world view under the Default Ratios, the window over its scale under Ideal Ratio.
func test_logical_size_follows_the_ui_size() -> void:
	assert_eq(ScreenResolution.get_logical_size(Vector2i(1920, 1080)), Vector2i(1366, 768))
	ScreenResolution.ui_size = ScreenResolution.UiSize.IDEAL
	assert_eq(ScreenResolution.get_logical_size(Vector2i(1920, 1080)), Vector2i(1920, 1080))
	assert_eq(ScreenResolution.get_logical_size(Vector2i(2560, 1440)), Vector2i(1280, 720))
	assert_eq(ScreenResolution.get_logical_size(Vector2i(3840, 2160)), Vector2i(1920, 1080))


## The world view is centered and scaled on both axes by the view scale; the rest of the window is bars.
func test_view_rect_letterboxes() -> void:
	assert_eq(ScreenResolution.get_view_rect(Vector2i(1366, 768)), Rect2i(0, 0, 1366, 768))
	# 2560x768: 1366x768 at scale 1, so (2560 - 1366) / 2 = 597 px of bar left and right.
	assert_eq(ScreenResolution.get_view_rect(Vector2i(2560, 768)), Rect2i(597, 0, 1366, 768))
	# 1024x768 is 4:3: the world view is the window, with no bars at all.
	assert_eq(ScreenResolution.get_view_rect(Vector2i(1024, 768)), Rect2i(0, 0, 1024, 768))
	# A taller-shaped window narrows the world view instead of boxing it: 432x768 at 1366 / 768.
	assert_eq(ScreenResolution.get_view_rect(Vector2i(768, 1366)), Rect2i(0, 0, 768, 1366))


## The bars are the camera's, so they stay under Ideal Ratio; only the UI spreads over the whole window there.
func test_ideal_ratio_boxes_the_world_but_not_the_ui() -> void:
	ScreenResolution.ui_size = ScreenResolution.UiSize.IDEAL
	assert_eq(ScreenResolution.get_view_rect(Vector2i(2560, 768)), Rect2i(597, 0, 1366, 768))
	assert_eq(ScreenResolution.get_ui_rect(Vector2i(2560, 768)), Rect2i(0, 0, 2560, 768))
	ScreenResolution.ui_size = ScreenResolution.UiSize.DEFAULT
	assert_eq(ScreenResolution.get_ui_rect(Vector2i(2560, 768)), Rect2i(597, 0, 1366, 768))


func test_ui_scale() -> void:
	assert_eq(ScreenResolution.get_ui_scale(Vector2(1920, 1080)), 1.40625)
	assert_eq(ScreenResolution.get_ui_scale(Vector2(1366, 768)), 1.0)
	assert_eq(ScreenResolution.get_ui_scale(Vector2(800, 600)), 1.0)
	# A wider window never blows the UI up: the world view keeps its 768 px of height.
	assert_eq(ScreenResolution.get_ui_scale(Vector2(2560, 768)), 1.0)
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
		for window_size: Vector2i in WINDOW_SIZES:
			rows.append(
				[
					window_size,
					ScreenResolution.get_world_size(window_size),
					ScreenResolution.get_logical_size(window_size),
					ScreenResolution.get_ui_scale(window_size),
					ScreenResolution.get_view_rect(window_size),
					ScreenResolution.get_ui_rect(window_size),
				]
			)
		table[ui_size] = rows
	assert_snapshot("core/screen_resolution_table", table)
