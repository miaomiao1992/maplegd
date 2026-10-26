## The game's screen resolutions and how much of the world each shows, like Classic World: up to 1366x768 the
## world view is the resolution itself; larger resolutions show at most 1366x768 of the world, stretched
## (smoothly) to fill the window while the UI is drawn at the full resolution.
class_name ScreenResolution
extends RefCounted

## The resolutions offered, smallest first; 800x600 is the original client's only one (and v83's, which the
## v83 comparisons use: debug/sync_replay.gd, debug/render_view.gd).
const RESOLUTIONS: Array[Vector2i] = [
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
]
## The world view never grows past this.
const MAX_WORLD_SIZE := Vector2i(1366, 768)
## Project setting naming the starting resolution ("<width>x<height>").
const SETTING: String = "maplestory/display/resolution"
## Project setting: start fullscreen (borderless over the whole screen, as CW runs at the screen's resolution).
const FULLSCREEN_SETTING: String = "maplestory/display/fullscreen"
## Classic World's default: its 16:9 world view (SID_OPTIONS_RESOLUTION).
const DEFAULT_RESOLUTION := Vector2i(1366, 768)
## v83's only resolution.
const V83_RESOLUTION := Vector2i(800, 600)

## The Options window's UI Size rows (decomp/spec/ui.md 14).
enum UiSize {
	DEFAULT,
	DEFAULT_FILTERED,
	IDEAL,
}
## Ideal Ratio doubles the UI from this window height.
const IDEAL_DOUBLE_HEIGHT: int = 1440

## The resolution in use and the size of the world view it shows (what the camera centers and clamps).
static var resolution := DEFAULT_RESOLUTION
static var world_size := DEFAULT_RESOLUTION
static var ui_size: UiSize = UiSize.DEFAULT


## The UI's scale on a [param window_size] window (ui.md 14): Ideal Ratio 2 from [constant IDEAL_DOUBLE_HEIGHT] px
## tall, else 1; the Default Ratios the window's height over the logical screen's (min(window, 1366x768), narrowed
## to the window's shape), fractional (1.40625 at 1080p).
static func get_ui_scale(window_size: Vector2) -> float:
	if ui_size == UiSize.IDEAL:
		return 2.0 if window_size.y >= IDEAL_DOUBLE_HEIGHT else 1.0
	var logical: Vector2i = _fit_within(Vector2i(window_size), MAX_WORLD_SIZE)
	return window_size.y / maxf(logical.y, 1.0)


## The world view [param for_resolution] shows. Default Ratio: the resolution itself up to
## [constant MAX_WORLD_SIZE]; beyond it the largest size of the same shape within it (16:9 resolutions show
## 1366x768, 16:10 ones 1229x768). Ideal Ratio: the resolution over the UI scale (ui.md 14: a bigger window shows
## more of the world). Classic World's choice for shapes other than 16:9 isn't verified.
static func get_world_size(for_resolution: Vector2i) -> Vector2i:
	if ui_size == UiSize.IDEAL:
		@warning_ignore("integer_division")
		return for_resolution / (2 if for_resolution.y >= IDEAL_DOUBLE_HEIGHT else 1)
	return _fit_within(for_resolution, MAX_WORLD_SIZE)


## [param for_resolution] when within [param limit], else the largest size of its shape within it.
static func _fit_within(for_resolution: Vector2i, limit: Vector2i) -> Vector2i:
	if for_resolution.x <= limit.x and for_resolution.y <= limit.y:
		return for_resolution
	# Widths round up, as 1366x768 is 16:9 with its width rounded up.
	var width: int = ceili(float(limit.y) * for_resolution.x / for_resolution.y)
	if width <= limit.x:
		return Vector2i(width, limit.y)
	return Vector2i(limit.x, roundi(float(limit.x) * for_resolution.y / for_resolution.x))


## Makes [param new_resolution] current (and its world size).
static func use(new_resolution: Vector2i) -> void:
	resolution = new_resolution
	world_size = get_world_size(new_resolution)


## The resolution the project setting names, or [constant DEFAULT_RESOLUTION] when it names none of
## [constant RESOLUTIONS].
static func get_configured() -> Vector2i:
	var text: String = str(ProjectSettings.get_setting(SETTING, ""))
	var parts: PackedStringArray = text.split("x")
	if parts.size() == 2:
		var configured := Vector2i(int(parts[0]), int(parts[1]))
		if configured in RESOLUTIONS:
			return configured
	return DEFAULT_RESOLUTION


## Whether the project setting asks for fullscreen.
static func is_fullscreen_configured() -> bool:
	return bool(ProjectSettings.get_setting(FULLSCREEN_SETTING, false))


## The resolution after [param current] in [constant RESOLUTIONS], wrapping around.
static func get_next(current: Vector2i) -> Vector2i:
	var index: int = RESOLUTIONS.find(current)
	return RESOLUTIONS[(index + 1) % RESOLUTIONS.size()]
