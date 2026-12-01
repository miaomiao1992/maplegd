## The tombstone dropped on a dead character (decomp/spec/field.md "Death and revive"; Effect/Tomb.img): it falls
## straight down from [constant FALL_HEIGHT] px above its landing point in [constant FALL_MS], playing "fall" once,
## then shows "land". A character already dead when shown gets "land" at once. Where it lands is
## [method find_landing]'s search chain; a tomb that would fall out of sight isn't shown.
## The field puts it just behind the character and removes it when the character revives or the map changes; whoever
## drops it plays the Tombstone sound (Sound/Game.img/Tombstone).
class_name Tombstone
extends Node2D

const EFFECT: String = "Tomb"
const FALL: String = "fall"
const LAND: String = "land"
const FALL_HEIGHT: float = 600.0
const FALL_MS: float = 880.0
const SEARCH_RAISE: int = 20
const SEARCH_DEPTH: int = 80
const SEARCH_SIDE: int = 15

## Where it lands.
var landing := Vector2.ZERO
## False when the search found no floor where it has to land: CW sends it to y 2147483647, out of sight.
var shown: bool = true

var _fall: SpriteAnimationData
var _land: SpriteAnimationData
var _elapsed_ms: float = 0.0
var _sprite := Sprite2D.new()


## A tombstone for a character at ([param x], [param y]) in [param space]; [param landed] skips the fall.
static func drop(space: PhysicalSpace, x: int, y: int, landed: bool) -> Tombstone:
	var tomb := Tombstone.new()
	tomb.setup(space, x, y, landed)
	return tomb


## Sets up a new tombstone for a character at ([param x], [param y]) in [param space] (see [method drop]).
func setup(space: PhysicalSpace, x: int, y: int, landed: bool) -> void:
	var effects: SpriteAnimationSetData = Assets.effect(EFFECT)
	if effects != null:
		_fall = effects.get_animation(FALL)
		_land = effects.get_animation(LAND)
	var found: Array = find_landing(space, x, y)
	landing = found[0]
	shown = found[1]
	visible = shown
	_elapsed_ms = FALL_MS if landed else 0.0
	_sprite.centered = false
	add_child(_sprite)
	_show()


## Where a tomb for a character at ([param x], [param y]) lands (field.md "Death and revive" 1): the first floor
## below x searched from y − 20 at any depth; none → (x, y); within [constant SEARCH_DEPTH] px of the feet → there;
## else x + 15 the same way (none → out of sight), then x − 15 at any depth (none → out of sight). Fly (swim) maps
## don't search. Returns [landing, shown].
static func find_landing(space: PhysicalSpace, x: int, y: int) -> Array:
	if space.default_field_attributes.fly < 0.0:
		return [Vector2(x, y), true]
	var below: Array = space.find_foothold_below(x, y - SEARCH_RAISE)
	if below[0] == null:
		return [Vector2(x, y), true]
	if int(below[1]) <= y + SEARCH_DEPTH:
		return [Vector2(x, int(below[1])), true]
	below = space.find_foothold_below(x + SEARCH_SIDE, y - SEARCH_RAISE)
	if below[0] == null:
		return [Vector2(x, y), false]
	if int(below[1]) <= y + SEARCH_DEPTH:
		return [Vector2(x + SEARCH_SIDE, int(below[1])), true]
	below = space.find_foothold_below(x - SEARCH_SIDE, y - SEARCH_RAISE)
	if below[0] == null:
		return [Vector2(x + SEARCH_SIDE, y), false]
	return [Vector2(x - SEARCH_SIDE, int(below[1])), true]


func _process(delta: float) -> void:
	if _elapsed_ms >= _get_fall_length():
		return
	_elapsed_ms += delta * 1000.0
	_show()


## The fall animation's length: its frame delays (at least the fall itself).
func _get_fall_length() -> float:
	var total: float = 0.0
	if _fall != null:
		for frame: SpriteData in _fall.frames:
			total += frame.delay
	return maxf(total, FALL_MS)


func _show() -> void:
	position = landing - Vector2(0.0, FALL_HEIGHT * (1.0 - clampf(_elapsed_ms / FALL_MS, 0.0, 1.0)))
	var frame: SpriteData = _get_frame()
	if frame != null:
		_sprite.texture = frame.texture
		_sprite.position = -Vector2(frame.origin)


## The fall frame at the elapsed time, then the landed one.
func _get_frame() -> SpriteData:
	var time: float = _elapsed_ms
	if _fall != null:
		for frame: SpriteData in _fall.frames:
			if time < frame.delay:
				return frame
			time -= frame.delay
	if _land != null and not _land.frames.is_empty():
		return _land.frames[0]
	return _fall.frames[-1] if _fall != null and not _fall.frames.is_empty() else null
