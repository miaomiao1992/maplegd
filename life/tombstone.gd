## The tombstone dropped on a dead character (decomp/spec/field.md "Death and revive"; Effect/Tomb.img): it falls
## straight down from [constant FALL_HEIGHT] px above its landing point in [constant FALL_MS], playing "fall" once,
## then shows "land". A character already dead when shown gets "land" at once. It lands on a foothold below the
## character's (x, y − 20) within [constant SEARCH_DEPTH] px, else at x + 15, then x − 15, else at the character's y.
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
const SEARCH_SIDES: Array[int] = [0, 15, -15]

## Where it lands.
var landing := Vector2.ZERO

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
	landing = Vector2(x, y)
	for side: int in SEARCH_SIDES:
		var below: Array = space.find_foothold_below(x + side, y - SEARCH_RAISE)
		if below[0] != null and int(below[1]) - (y - SEARCH_RAISE) <= SEARCH_DEPTH:
			landing = Vector2(x + side, int(below[1]))
			break
	_elapsed_ms = FALL_MS if landed else 0.0
	_sprite.centered = false
	add_child(_sprite)
	_show()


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
