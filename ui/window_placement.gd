## Where the HUD's windows go (decomp/spec/ui.md 9-12): dragged windows are clamped to the screen and snap to its
## edges, and each window with an id has its position saved per resolution (the client's uiWnd keys) and restored
## when it is next shown, at that resolution.
## Assumed: the keys live in a ConfigFile of their own ([constant CONFIG_PATH]); the window z (uiWndZ<id>) isn't
## saved.
class_name WindowPlacement
extends RefCounted

## Window ids (ui.md 12).
enum Id {
	ITEM = 0,
	EQUIPMENT = 1,
	STATS = 2,
	SKILLS = 3,
	MINIMAP = 4,
	KEY_BINDINGS = 5,
	QUEST = 6,
	QUEST_HELPER = 13,
	WORLD_MAP = 40,
}

const CONFIG_PATH: String = "user://ui_windows.cfg"
const SECTION: String = "windows"
## After a move an edge this close to a screen edge snaps to it (ui.md 9).
const SNAP_DISTANCE: float = 10.0
## A position is kept within −5 .. W − 16 and −5 .. H − 16 (ui.md 10).
const CLAMP_LOW: float = -5.0
const CLAMP_HIGH_INSET: float = 16.0
## A saved position this far outside the screen is ignored (ui.md 11).
const OFF_SCREEN_MARGIN: float = 5.0
## The client's two named resolutions; any other uses the custom keys.
const SMALL := Vector2i(800, 600)
const LARGE := Vector2i(1024, 768)

static var _config: ConfigFile


## Where a window dragged to [param target] goes on a [param screen]-sized screen: clamped (ui.md 10), then an edge
## within [constant SNAP_DISTANCE] of a screen edge snapped to it (ui.md 9).
static func dragged(window: Control, target: Vector2, screen: Vector2) -> Vector2:
	var at := Vector2(clampf(target.x, CLAMP_LOW, screen.x - CLAMP_HIGH_INSET),
			clampf(target.y, CLAMP_LOW, screen.y - CLAMP_HIGH_INSET)).round()
	if absf(at.x) <= SNAP_DISTANCE:
		at.x = 0.0
	elif absf(screen.x - (at.x + window.size.x)) <= SNAP_DISTANCE:
		at.x = screen.x - window.size.x
	if absf(at.y) <= SNAP_DISTANCE:
		at.y = 0.0
	elif absf(screen.y - (at.y + window.size.y)) <= SNAP_DISTANCE:
		at.y = screen.y - window.size.y
	return at


## The size of the screen [param window] is placed on (its parent's, else the viewport's).
static func get_screen(window: Control) -> Vector2:
	var parent := window.get_parent() as Control
	return parent.size if parent != null else window.get_viewport_rect().size


## Saves [param window]'s position as window [param id]'s for the [param screen] resolution.
static func save(id: int, at: Vector2, screen: Vector2) -> void:
	var keys: Array[String] = _keys(id, Vector2i(screen))
	var config: ConfigFile = _get_config()
	config.set_value(SECTION, keys[0], int(at.x))
	config.set_value(SECTION, keys[1], int(at.y))
	config.save(CONFIG_PATH)


## Window [param id]'s saved position at the [param screen] resolution, clamped like the client reads it (ui.md 10),
## or null when there is none or it lies off the screen.
static func load_saved(id: int, screen: Vector2) -> Variant:
	var keys: Array[String] = _keys(id, Vector2i(screen))
	var config: ConfigFile = _get_config()
	if not config.has_section_key(SECTION, keys[0]) or not config.has_section_key(SECTION, keys[1]):
		return null
	var at := Vector2(int(config.get_value(SECTION, keys[0])), int(config.get_value(SECTION, keys[1])))
	if at.x < -OFF_SCREEN_MARGIN or at.y < -OFF_SCREEN_MARGIN or at.x > screen.x - OFF_SCREEN_MARGIN \
			or at.y > screen.y - OFF_SCREEN_MARGIN:
		return null
	return Vector2(clampf(at.x, CLAMP_LOW, screen.x - CLAMP_HIGH_INSET),
			clampf(at.y, CLAMP_LOW, screen.y - CLAMP_HIGH_INSET))


## The client's key names for window [param id] at [param screen] (ui.md 10).
static func _keys(id: int, screen: Vector2i) -> Array[String]:
	if screen == SMALL:
		return ["uiWndX%d" % id, "uiWndY%d" % id]
	if screen == LARGE:
		return ["uiWndLargeX%d" % id, "uiWndLargeY%d" % id]
	return ["uiWndCustomX%d_%dx%d" % [id, screen.x, screen.y], "uiWndCustomY%d_%dx%d" % [id, screen.x, screen.y]]


static func _get_config() -> ConfigFile:
	if _config == null:
		_config = ConfigFile.new()
		_config.load(CONFIG_PATH)
	return _config
