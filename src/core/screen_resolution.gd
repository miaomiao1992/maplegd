## The game's screen resolutions and the logical screen each window shows, like Classic World: the logical screen
## (the world view and the UI's own size) is at most 1366x768, scaled up to the window by one factor on both axes
## and letterboxed where the window's shape differs (ui.md 13-14, map-rendering.md 16).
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
## The logical screen never grows past this, except under Ideal Ratio (ui.md 14).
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
## tall, else 1; the Default Ratios the window's height over the world view's, fractional (1.40625 at 1080p).
## Both axes take it, so nothing is ever distorted.
static func get_ui_scale(window_size: Vector2) -> float:
	if ui_size == UiSize.IDEAL:
		return 2.0 if window_size.y >= IDEAL_DOUBLE_HEIGHT else 1.0
	return get_view_scale(Vector2i(window_size))


## The world a [param window_size] window shows: at most [constant MAX_WORLD_SIZE], its width alone narrowed to a
## taller-shaped window (1920x1200 shows 1229x768), so only a wider-shaped window is left with bars. UI Size
## rescales the UI alone and leaves the camera where it is, so the world view is the same whatever it is set to.
static func get_world_size(window_size: Vector2i) -> Vector2i:
	return _fit_within(window_size, MAX_WORLD_SIZE)


## How far the world view is scaled up in a [param window_size] window: the window's height over the world's, on
## both axes, so the world keeps its proportions. The Default Ratios give the UI the same factor; Ideal Ratio does
## not, which is the only thing that sets the two apart.
static func get_view_scale(window_size: Vector2i) -> float:
	return maxf(window_size.y, 1.0) / maxf(get_world_size(window_size).y, 1.0)


## The screen the UI lays itself out in on a [param window_size] window (ui.md 14): the world view under the
## Default Ratios, and the whole window over its scale under Ideal Ratio, which is how that mode fits more UI on
## a big window without moving the camera.
static func get_logical_size(window_size: Vector2i) -> Vector2i:
	if ui_size == UiSize.IDEAL:
		var scale: int = 2 if window_size.y >= IDEAL_DOUBLE_HEIGHT else 1
		@warning_ignore("integer_division")
		return Vector2i(maxi(window_size.x / scale, 1), maxi(window_size.y / scale, 1))
	return get_world_size(window_size)


## Where the world view is drawn in a [param window_size] window: centered at [method get_view_scale], with the
## rest of the window left black (ui.md 13). Live CW builds a full-height bar left and right and a full-width bar
## top and bottom, each only where its margin comes out above zero
## (CWvsApp__SetResolutionAndUIScale_q 0x141126935).
static func get_view_rect(window_size: Vector2i) -> Rect2i:
	var size := Vector2i((Vector2(get_world_size(window_size)) * get_view_scale(window_size)).round())
	var bars: Vector2 = ((Vector2(window_size - size)) / 2.0).floor().max(Vector2.ZERO)
	return Rect2i(Vector2i(bars), size)


## Where the UI is drawn in a [param window_size] window: over the world view, except under Ideal Ratio, whose
## logical screen is the window itself, so the UI reaches into the bars the capped world view leaves.
static func get_ui_rect(window_size: Vector2i) -> Rect2i:
	if ui_size == UiSize.IDEAL:
		return Rect2i(Vector2i.ZERO, window_size)
	return get_view_rect(window_size)


## The screen [param viewport] draws the game in, in that viewport's own pixels: the game window's UI rect
## ([method get_ui_rect]), so nothing is placed in the letterbox bars; a world view is all screen itself.
static func get_screen_rect(viewport: Viewport) -> Rect2:
	var rect: Rect2 = viewport.get_visible_rect()
	if viewport is Window:
		return Rect2(get_ui_rect(Vector2i(rect.size)))
	return rect


## [param window_size] capped at [param limit], its width then narrowed to the window's shape when the capped size
## is the wider-shaped of the two. Only the width narrows (0x141126510), so a wider-shaped window keeps the full
## width and is pillarboxed. Widths round up, as 1366x768 is 16:9 with its width rounded up.
static func _fit_within(window_size: Vector2i, limit: Vector2i) -> Vector2i:
	var height: int = maxi(window_size.y, 1)
	var logical := Vector2i(mini(window_size.x, limit.x), mini(height, limit.y))
	if logical.x * height > maxi(window_size.x, 1) * logical.y:
		logical.x = maxi(ceili(float(logical.y) * window_size.x / height), 1)
	return logical


## Makes [param new_resolution] current, and its world the view's size until the real window size is known
## ([method ScreenScalerNode.fit_view] takes it from there).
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
