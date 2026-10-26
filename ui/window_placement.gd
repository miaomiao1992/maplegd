## Where the HUD's windows go (decomp/spec/ui.md 9-12). Every window's drag snaps on each mouse move: to the other
## open windows, then to the screen edges, and lets go once the cursor drifts more than [constant RELEASE_DISTANCE]
## from where it grabbed. Each window with an id has its position saved per resolution under the client's keys
## (subkey ui\<W>x<H>, values <id>x / <id>y), and an option such as the minimap's state once for every resolution
## (uiOpt<id> at the root), in a ConfigFile of the clone's own ([constant CONFIG_PATH]).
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
	USER_LIST = 7,
	QUEST_HELPER = 13,
	WORLD_MAP = 40,
}

const CONFIG_PATH: String = "user://ui_windows.cfg"
## The registry root's values (uiOpt<id>), shared by every resolution.
const ROOT_SECTION: String = "ui"
## An edge this close to another window's or the screen's snaps to it (ui.md 9).
const SNAP_DISTANCE: float = 10.0
## A snapped axis goes back under the cursor once the cursor is this far from where it grabbed (ui.md 9c).
const RELEASE_DISTANCE: float = 15.0
## Edge alignment with another window applies only outside it shrunk by this much (ui.md 9a).
const ALIGN_INSET: float = 5.0
## Saved positions are read clamped into −5 .. W − 16 and −5 .. H − 16 (ui.md 10's range; M that it clamps).
const CLAMP_LOW: float = -5.0
const CLAMP_HIGH_INSET: float = 16.0
## The cascade default table (ui.md 11): k = 2·id − 39·⌊id / 20⌋ + 2, at (15k, 15k), (12k, 12k) at 800 × 600.
const CASCADE_STEP: float = 15.0
const CASCADE_STEP_SMALL: float = 12.0
const SMALL_SCREEN := Vector2(800, 600)

## The open windows others snap to (registered by the HUD).
static var _windows: Array[Control] = []
static var _config: ConfigFile


## Lets other windows snap to [param window] while it is shown.
static func register(window: Control) -> void:
	_windows.assign(
		_windows.filter(
			func(known: Variant) -> bool:
				return is_instance_valid(known),
		)
	)
	if not _windows.has(window):
		_windows.append(window)


## Where [param window] goes for drag step [param motion], grabbed at [param grab] (the cursor's offset in it when
## the drag began; ui.md 9): moved by the cursor's step, snapped to the other open windows (each other open window
## whose rect grown by 10 px it overlaps: outside edges, then edge alignment unless it overlaps the other shrunk by
## 5 px), then to the screen edges, each axis on its own; an axis more than [constant RELEASE_DISTANCE] from under
## the cursor goes back there.
static func drag(window: Control, motion: InputEventMouseMotion, grab: Vector2) -> Vector2:
	var target: Vector2 = window.position + motion.position - grab
	var at: Vector2 = (window.position + motion.relative).round()
	var size: Vector2 = window.size
	for other: Control in _windows:
		if other == window or not is_instance_valid(other) or not other.is_visible_in_tree():
			continue
		at = _snap_to_window(at, size, Rect2(other.position, other.size))
	var screen: Vector2 = get_screen(window)
	at.x = _snap_to_line(at.x, size.x, 0.0, screen.x)
	at.y = _snap_to_line(at.y, size.y, 0.0, screen.y)
	if absf(at.x - target.x) > RELEASE_DISTANCE:
		at.x = target.x
	if absf(at.y - target.y) > RELEASE_DISTANCE:
		at.y = target.y
	return at.round()


## The size of the screen [param window] is placed on (its parent's, else the viewport's).
static func get_screen(window: Control) -> Vector2:
	var parent := window.get_parent() as Control
	return parent.size if parent != null else window.get_viewport_rect().size


## Records window [param id]'s position for the [param screen] resolution.
static func save(id: int, at: Vector2, screen: Vector2) -> void:
	var section: String = _section(screen)
	var config: ConfigFile = _get_config()
	config.set_value(section, "%dx" % id, int(at.x))
	config.set_value(section, "%dy" % id, int(at.y))
	config.save(CONFIG_PATH)


## Records window [param id]'s option ([param value]): uiOpt<id> at the root, one value for every resolution
## (ui.md 10). [param _screen] is unused.
static func save_option(id: int, value: Variant, _screen: Vector2) -> void:
	var config: ConfigFile = _get_config()
	config.set_value(ROOT_SECTION, "uiOpt%d" % id, value)
	config.save(CONFIG_PATH)


## Window [param id]'s saved option (uiOpt<id>, at the root), or [param default] (which may be null). [param _screen]
## is unused.
static func load_option(id: int, _screen: Vector2, default: Variant) -> Variant:
	var config: ConfigFile = _get_config()
	if not config.has_section_key(ROOT_SECTION, "uiOpt%d" % id):
		return default
	return config.get_value(ROOT_SECTION, "uiOpt%d" % id)


## Window [param id]'s saved position at the [param screen] resolution, clamped into ui.md 10's range, or null
## when there is none.
static func load_saved(id: int, screen: Vector2) -> Variant:
	var section: String = _section(screen)
	var config: ConfigFile = _get_config()
	if not config.has_section_key(section, "%dx" % id) or not config.has_section_key(section, "%dy" % id):
		return null
	var at := Vector2(int(config.get_value(section, "%dx" % id)), int(config.get_value(section, "%dy" % id)))
	return Vector2(
		clampf(at.x, CLAMP_LOW, screen.x - CLAMP_HIGH_INSET),
		clampf(at.y, CLAMP_LOW, screen.y - CLAMP_HIGH_INSET),
	)


## Window [param id]'s cascade default position at [param screen] (ui.md 11): a window still there isn't saved.
static func get_cascade_default(id: int, screen: Vector2) -> Vector2:
	@warning_ignore("integer_division")
	var k: int = 2 * id - 39 * (id / 20) + 2
	var step: float = CASCADE_STEP_SMALL if screen == SMALL_SCREEN else CASCADE_STEP
	return Vector2(step * k, step * k)


## Snaps a window at [param at] sized [param size] to [param other] when it comes within 10 px of it (ui.md 9a).
static func _snap_to_window(at: Vector2, size: Vector2, other: Rect2) -> Vector2:
	if not Rect2(at, size).intersects(other.grow(SNAP_DISTANCE)):
		return at
	# Outside: against the other's far edge, else its near edge.
	at.x = _snap_outside(at.x, size.x, other.position.x, other.size.x)
	at.y = _snap_outside(at.y, size.y, other.position.y, other.size.y)
	# Edge alignment, unless it overlaps the other's inner part.
	if not Rect2(at, size).intersects(other.grow(-ALIGN_INSET)):
		at.x = _snap_to_line(at.x, size.x, other.position.x, other.end.x)
		at.y = _snap_to_line(at.y, size.y, other.position.y, other.end.y)
	return at


## One axis outside another window: the start onto its end, else the end onto its start.
static func _snap_outside(start: float, length: float, other_start: float, other_length: float) -> float:
	if absf(start - (other_start + other_length)) <= SNAP_DISTANCE:
		return other_start + other_length
	if absf(start + length - other_start) <= SNAP_DISTANCE:
		return other_start - length
	return start


## One axis onto a span's lines: the start onto [param low], else the end onto [param high] (ui.md 9b, 9a's
## alignment).
static func _snap_to_line(start: float, length: float, low: float, high: float) -> float:
	if absf(start - low) <= SNAP_DISTANCE:
		return low
	if absf(start + length - high) <= SNAP_DISTANCE:
		return high - length
	return start


static func _section(screen: Vector2) -> String:
	return "ui\\%dx%d" % [int(screen.x), int(screen.y)]


static func _get_config() -> ConfigFile:
	if _config == null:
		_config = ConfigFile.new()
		_config.load(CONFIG_PATH)
	return _config
