## Item weather on the screen (decomp/spec/field.md "Weather" 3-4; cash items 512xxxx, info "path" and "type"): a
## layer above the field's effects and below the buff icons.
## - Falling (type 1) and falling-and-spinning (type 2): count × (30–54) / 100 particles (count 100, 300 for
##   flowerage, 200 for the GM sets), each a random numbered canvas of the weather node stretched to s × s,
##   s = 15 + (0–3) × (0–3), unless the node has "noresize". Each starts at a random screen point and falls H / 2 px
##   with a −100…+100 px drift over 50000 / s ms, forever, wrapping around the screen, swaying on a circle of
##   radius s / 2 every 2000 ms (mostly sideways, M); type 2 also spins once per 300–3299 ms.
## - Fireworks (type 3): for 30 s, five emitters play squib0-4 once at random points within 1.1 × the screen
##   (squib0 1 every 200 ms, squib1 5 every 1000 ms, squib2 3 every 500 ms, squib3 2 every 300 ms, squib4 1 every
##   200 ms).
## - Ending: each particle fades out over 1–2 s.
## A falling particle is a [Sprite2D] child scaled to its square and turned about the square's center, placed every
## frame (lighter than a Control per particle; same pixels).
class_name WeatherView
extends Control


## One falling particle: its sprite and where it is in its fall, sway and spin.
class Particle:
	var sprite: Sprite2D
	## The drawn square's size (s × s, or the canvas's own size with "noresize").
	var extent: Vector2
	var center: Vector2
	var velocity: Vector2
	var side: float
	var sway_ms: float
	var spin_ms: float
	## The turn in x (a Vector2 keeps it 32-bit, as a Control's rotation was) and the sprite's scale to the square.
	var turn := Vector2.ZERO
	var scale: Vector2


const UI_NAME: String = "MapHelper"
const PATH_PREFIX: String = "Map/MapHelper.img/"
const TYPE_FALLING: int = 1
const TYPE_SPINNING: int = 2
const TYPE_FIREWORKS: int = 3
const COUNT: int = 100
const FLOWERAGE_COUNT: int = 300
const GM_COUNT: int = 200
## The GM sets (5121xxx: blessings and invasions).
const GM_FAMILY: int = 5121
const FLOWERAGE: String = "flowerage"
const NO_RESIZE: String = "noresize"
const SIZE_BASE: int = 15
const FALL_TIME: float = 50000.0
const DRIFT: float = 100.0
const SWAY_MS: float = 2000.0
## The sway's vertical share (M: "mostly horizontal").
const SWAY_FLATTEN: float = 0.25
const SPIN_MIN_MS: int = 300
const SPIN_SPREAD_MS: int = 3000
const FADE_MIN_S: float = 1.0
const FIREWORKS_S: float = 30.0
const FIREWORKS_SPREAD: float = 1.1
## Per squib: [how many, every ms].
const SQUIBS: Array[Array] = [[1, 200], [5, 1000], [3, 500], [2, 300], [1, 200]]

## The weather item showing (0 for none).
var item_id: int = 0

var _particles: Array[Particle] = []
var _layout: UiLayoutData
var _node_path: String = ""
var _type: int = 0
var _fireworks_left_s: float = 0.0
var _squib_timers: Array[float] = []
## The squibs' animations by index, made once a weather.
var _squibs: Dictionary[int, SpriteAnimationData] = { }


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Starts weather item [param item] (replacing any running weather).
func start(item: ItemData) -> void:
	_clear()
	if item == null:
		return
	_layout = Assets.ui_layout(UI_NAME)
	_node_path = str(item.info.get("path", "")).trim_prefix(PATH_PREFIX)
	_type = int(item.info.get("type", TYPE_FALLING))
	item_id = item.id
	if _layout == null or _node_path.is_empty():
		return
	if _type == TYPE_FIREWORKS:
		_squibs.clear()
		_fireworks_left_s = FIREWORKS_S
		_squib_timers.assign(
			SQUIBS.map(
				func(_squib: Array) -> float:
					return 0.0,
			)
		)
		return
	var canvases: Array[SpriteData] = _get_canvases()
	if canvases.is_empty():
		return
	@warning_ignore("integer_division")
	var count: int = (
		GM_COUNT if item.id / 1000 == GM_FAMILY else FLOWERAGE_COUNT if _node_path.get_file() == FLOWERAGE else COUNT
	)
	var resize: bool = _layout.get_value("%s/%s" % [_node_path, NO_RESIZE]) == null
	@warning_ignore("integer_division")
	var particles: int = count * (30 + randi() % 25) / 100
	for index: int in particles:
		_add_particle(canvases.pick_random(), resize)


## Ends the weather: the particles fade out over 1–2 s.
func stop() -> void:
	item_id = 0
	_fireworks_left_s = 0.0
	for particle: Particle in _particles:
		var node: CanvasItem = particle.sprite
		var tween: Tween = node.create_tween()
		tween.tween_property(node, ^"modulate:a", 0.0, FADE_MIN_S + randf())
		tween.tween_callback(node.queue_free)
	_particles.clear()


func _clear() -> void:
	for child: Node in get_children():
		child.queue_free()
	_particles.clear()
	_fireworks_left_s = 0.0
	item_id = 0


## Squib [param index]'s frames as a one-shot animation (the path names their prefix, "weather/squib/squib": squib0 …
## squib4, each a node of numbered canvases).
func _get_squib(index: int) -> SpriteAnimationData:
	if not _squibs.has(index):
		var animation := SpriteAnimationData.new()
		animation.frames = _get_canvases("%s%d" % [_node_path, index])
		_squibs[index] = animation
	return _squibs[index]


## The numbered canvases under [param path] (the weather node by default).
func _get_canvases(path: String = _node_path) -> Array[SpriteData]:
	var canvases: Array[SpriteData] = []
	var index: int = 0
	while true:
		var canvas: SpriteData = _layout.get_canvas("%s/%d" % [path, index])
		if canvas == null:
			break
		canvases.append(canvas)
		index += 1
	return canvases


func _add_particle(canvas: SpriteData, resize: bool) -> void:
	var particle := Particle.new()
	var sprite := Sprite2D.new()
	sprite.texture = canvas.texture
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var side: int = SIZE_BASE + (randi() % 4) * (randi() % 4)
	particle.extent = Vector2(side, side) if resize else canvas.texture.get_size()
	sprite.centered = false
	particle.scale = particle.extent / canvas.texture.get_size()
	sprite.scale = particle.scale
	add_child(sprite)
	particle.sprite = sprite
	var fall_s: float = FALL_TIME / side / 1000.0
	particle.center = Vector2(randf() * size.x, randf() * size.y)
	particle.velocity = Vector2(randf_range(-DRIFT, DRIFT), size.y / 2.0) / fall_s
	particle.side = float(side)
	particle.sway_ms = randf() * SWAY_MS
	particle.spin_ms = float(SPIN_MIN_MS + randi() % SPIN_SPREAD_MS) if _type == TYPE_SPINNING else 0.0
	_particles.append(particle)


func _process(delta: float) -> void:
	if _fireworks_left_s > 0.0:
		_fire(delta)
	for particle: Particle in _particles:
		var center: Vector2 = particle.center + particle.velocity * delta
		center = Vector2(fposmod(center.x, maxf(size.x, 1.0)), fposmod(center.y, maxf(size.y, 1.0)))
		particle.center = center
		particle.sway_ms = fmod(particle.sway_ms + delta * 1000.0, SWAY_MS)
		var angle: float = particle.sway_ms / SWAY_MS * TAU
		var radius: float = particle.side / 2.0
		var sprite: Sprite2D = particle.sprite
		var top_left: Vector2 = (
			center + Vector2(cos(angle), sin(angle) * SWAY_FLATTEN) * radius - particle.extent / 2.0
		).floor()
		if particle.spin_ms > 0.0:
			particle.turn.x = fmod(particle.turn.x + delta * 1000.0 / particle.spin_ms * TAU, TAU)
		# Turned about the square's center (as a Control turns about its pivot), then scaled to the square.
		var pivot: Vector2 = particle.extent / 2.0
		var turned := Transform2D(particle.turn.x, Vector2.ONE, 0.0, pivot).translated_local(-pivot)
		turned.origin += top_left
		sprite.transform = turned * Transform2D(0.0, particle.scale, 0.0, Vector2.ZERO)


## The fireworks' emitters.
func _fire(delta: float) -> void:
	_fireworks_left_s -= delta
	for index: int in SQUIBS.size():
		_squib_timers[index] -= delta * 1000.0
		if _squib_timers[index] > 0.0:
			continue
		_squib_timers[index] += float(SQUIBS[index][1])
		var animation: SpriteAnimationData = _get_squib(index)
		if animation.frames.is_empty():
			continue
		for burst: int in int(SQUIBS[index][0]):
			var squib := UiAnimation.new()
			squib.animation = animation
			squib.looping = false
			var spread: Vector2 = size * FIREWORKS_SPREAD
			squib.position = (size - spread) / 2.0 + Vector2(randf() * spread.x, randf() * spread.y)
			squib.finished.connect(squib.queue_free)
			add_child(squib)
			squib.play_once()
