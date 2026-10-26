@tool
## An object placed in a map layer, playing its animation from a Map/Obj set at the node's position (mirrored
## when the node's x scale is negative). In the game, objects whose art moves (frame 0's "moveType") travel around
## the node's position, and named objects start shown or hidden by their keys (decomp/spec/map-rendering.md 1-5).
class_name MapObject
extends SpriteAnimationPlayer

## Frame motion types (frame 0's "moveType"): none, a horizontal swing, a vertical swing, an ellipse.
enum Motion {
	NONE = 0,
	HORIZONTAL = 1,
	VERTICAL = 2,
	ELLIPSE = 3,
}

## Motion defaults when frame 0 leaves a key out (map-rendering.md 3).
## Obstacle boxes under this size on both axes don't count; the dir impulse's strength (field.md "Obstacles").
const OBSTACLE_MIN_SIZE: int = 5
const OBSTACLE_IMPULSE: float = 400.0
const DEFAULT_MOVE_SIZE: int = 100
const DEFAULT_MOVE_PERIOD_MS: int = 5000
## Obstacle art whose damage the clone sets itself, by art path prefix: the Kerning lasers all hurt for 1, laserV's
## data value of 10 aside (the user's call, 2026-10-24; field.md Obstacles 8).
const DAMAGE_OVERRIDES: Dictionary[String, int] = { "laser/laserV": 1 }

## Object set (WZ "oS"), i.e. the Map/Obj image the animation lives in.
@export var object_set_name: String:
	set(value):
		object_set_name = value
		_update_animation()
## Path of the animation inside the set (WZ "l0/l1/l2").
@export var animation_path: String:
	set(value):
		animation_path = value
		_update_animation()
## Draw order within the layer (WZ "z").
@export var z: int
## Secondary draw order (WZ "zM"); kept for the data, the client doesn't read it for objects.
@export var z_m: int
## Every other object property (e.g. "name", "showNamedObject", "dynamic"), keyed by its WZ name.
@export var properties: Dictionary = { }

## The motion read from frame 0: its type, width, height and period (ms).
var _motion: Motion = Motion.NONE
var _move_size := Vector2i(DEFAULT_MOVE_SIZE, DEFAULT_MOVE_SIZE)
var _move_period_ms: int = DEFAULT_MOVE_PERIOD_MS
## When the object was built (game ms), where the motion's angle starts.
var _start_ms: int = 0


func _ready() -> void:
	_update_animation()
	if Engine.is_editor_hint():
		return
	_start_ms = GameClockNode.of(self).get_time_ms()
	_apply_initial_state()


func _process(delta: float) -> void:
	super(delta)
	if _motion != Motion.NONE and not Engine.is_editor_hint():
		_apply_motion()


func _validate_property(property: Dictionary) -> void:
	super(property)
	# The animation comes from the set and path; the scene doesn't store it.
	if property.name in [&"animation", &"zigzag"]:
		property.usage = PROPERTY_USAGE_NONE


## The object as [MapObjectData].
func to_data() -> MapObjectData:
	var data := MapObjectData.new()
	data.object_set_name = object_set_name
	data.animation_path = animation_path
	data.x = roundi(position.x)
	data.y = roundi(position.y)
	data.z = z
	data.z_m = z_m
	data.flipped = scale.x < 0.0
	data.properties = properties
	return data


## The offset frame motion adds to the object's position [param elapsed_ms] after it was built: θ = 360° ×
## (elapsed mod P) / P (a negative P runs backwards, 0 stands still), then W·cos θ across, H·cos θ down, or
## the ellipse (W·cos θ, H × round(W·sin θ) / W) (map-rendering.md 3).
static func get_motion_offset(motion: Motion, size: Vector2i, period_ms: int, elapsed_ms: int) -> Vector2i:
	var angle: float = 0.0
	if period_ms != 0:
		angle = TAU * float(elapsed_ms % period_ms) / float(period_ms)
	match motion:
		Motion.HORIZONTAL:
			return Vector2i(roundi(size.x * cos(angle)), 0)
		Motion.VERTICAL:
			return Vector2i(0, roundi(size.y * cos(angle)))
		Motion.ELLIPSE:
			var across: int = roundi(size.x * sin(angle))
			@warning_ignore("integer_division")
			var down: int = size.y * across / size.x if size.x != 0 else 0
			return Vector2i(roundi(size.x * cos(angle)), down)
	return Vector2i.ZERO


## Moves the drawn frame by the motion offset (in world pixels, so a mirrored object's offset is mirrored back).
func _apply_motion() -> void:
	var shown: SpriteData = get_current_frame()
	if shown == null:
		return
	var moved: Vector2i = get_motion_offset(
		_motion,
		_move_size,
		_move_period_ms,
		GameClockNode.of(self).get_time_ms() - _start_ms,
	)
	offset = Vector2(moved.x * signf(scale.x), moved.y) - Vector2(shown.origin)


## Shows (field effect 2: visible and playing from its first frame by the art's "repeat") or hides (3) this named
## object (map-rendering.md 4). The state's "sfx" isn't played yet.
func set_named_shown(shown: bool) -> void:
	visible = shown
	if shown:
		autoplay = true
		restart()


## Whether this object hurts the local character on contact (field.md "Obstacles": its art has "obstacle" ≠ 0).
func is_obstacle() -> bool:
	return animation != null and int(animation.properties.get("obstacle", 0)) != 0


## The obstacle's hit box in the map (field.md "Obstacles" 2): the shown frame's lt / rb (live: a laser fading in,
## on frames without a box, doesn't hurt), around the object's current position (it follows its frame motion),
## mirrored for a flipped placement; empty when it's hidden, either point is missing, or the box is under 5 px both
## ways.
func get_obstacle_box() -> Rect2i:
	if not is_visible_in_tree() or animation == null or animation.frames.is_empty():
		return Rect2i()
	var first: SpriteData = get_current_frame()
	if first == null or not first.properties.has("lt") or not first.properties.has("rb"):
		return Rect2i()
	var lt: Vector2i = first.properties["lt"]
	var rb: Vector2i = first.properties["rb"]
	if rb.x - lt.x < OBSTACLE_MIN_SIZE and rb.y - lt.y < OBSTACLE_MIN_SIZE:
		return Rect2i()
	var moved: Vector2i = get_motion_offset(
		_motion,
		_move_size,
		_move_period_ms,
		GameClockNode.of(self).get_time_ms() - _start_ms,
	)
	var flipped: bool = scale.x < 0.0
	# The art's motion offset is mirrored inside the flipped node, so on screen it moves by +moved.x either way.
	var at := Vector2i(roundi(position.x) + moved.x, roundi(position.y) + moved.y)
	var left: int = at.x - rb.x if flipped else at.x + lt.x
	var right: int = at.x - lt.x if flipped else at.x + rb.x
	return Rect2i(left, at.y + lt.y, right - left, rb.y - lt.y)


## The obstacle's damage (its art's "damage").
func get_obstacle_damage() -> int:
	if animation == null:
		return 0
	for prefix: String in DAMAGE_OVERRIDES:
		if animation_path.begins_with(prefix):
			return DAMAGE_OVERRIDES[prefix]
	return int(animation.properties.get("damage", 0))


## The obstacle's knockback from its "dir" (the art node's, else frame 0's; field.md "Obstacles" 3), or null for none:
## θ = 90 − 30 · dir taken as radians (a client quirk), (trunc(400 cos θ), trunc(−400 sin θ)), x negated when flipped.
func get_obstacle_impulse() -> Variant:
	if animation == null:
		return null
	var dir: Variant = animation.properties.get("dir")
	if dir == null and not animation.frames.is_empty():
		dir = (animation.frames[0] as SpriteData).properties.get("dir")
	if dir == null:
		return null
	var theta: float = 90.0 - 30.0 * float(dir)
	var impulse := Vector2i(int(OBSTACLE_IMPULSE * cos(theta)), int(-OBSTACLE_IMPULSE * sin(theta)))
	if scale.x < 0.0:
		impulse.x = -impulse.x
	return impulse


## Hides objects marked "hide", and sets named objects' first state: shown and playing with "showNamedObject",
## else hidden unless "dynamic" (then shown still on frame 0) (map-rendering.md 1, 4).
func _apply_initial_state() -> void:
	if int(properties.get("hide", 0)) != 0:
		visible = false
		return
	if str(properties.get("name", "")).is_empty() or int(properties.get("showNamedObject", 0)) != 0:
		return
	if int(properties.get("dynamic", 0)) == 0:
		visible = false
	else:
		autoplay = false
		restart()


func _update_animation() -> void:
	if not is_inside_tree():
		return
	MapScene.use_assets_of(self)
	var object_set: MapObjectSetData = Assets.object_set(object_set_name) if not object_set_name.is_empty() else null
	animation = object_set.get_animation(animation_path) if object_set != null else null
	material = MapBlend.material_for(animation.properties if animation != null else { })
	_read_repeat()
	_read_motion()


## The art's "repeat" (map-rendering.md 5a), with more than one frame: ≥ 0 loops from that frame, −1 plays once
## (holding the last frame); absent or −2 (nothing else is ever pending on an object) loops plainly.
func _read_repeat() -> void:
	var repeat: int = int(animation.properties.get("repeat", -2)) if animation != null else -2
	var counts: bool = animation != null and animation.frames.size() > 1
	looping = not (counts and repeat == -1)
	loop_from = repeat if counts and repeat >= 0 else 0


## Reads the motion keys from frame 0 of the art.
func _read_motion() -> void:
	_motion = Motion.NONE
	if animation == null or animation.frames.is_empty():
		return
	var first: SpriteData = animation.frames[0]
	_motion = int(first.get_property("moveType", Motion.NONE)) as Motion
	_move_size = Vector2i(
		int(first.get_property("moveW", DEFAULT_MOVE_SIZE)),
		int(first.get_property("moveH", DEFAULT_MOVE_SIZE)),
	)
	_move_period_ms = int(first.get_property("moveP", DEFAULT_MOVE_PERIOD_MS))
