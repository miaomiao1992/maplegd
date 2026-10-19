## A damage number (or "Miss") that rises from where a hit landed and fades out, like the v83 client's
## (0x437D0F for numbers, 0x438A21 / 0x43DE28 for misses): the digits are composed into one image, shown fully
## opaque for a moment, then faded out while it rises.
class_name DamageNumber
extends Node2D

## Colors by what happened: damage dealt to a mob (red), healing (blue) or damage the character took (violet).
enum Style { DEALT, HEALED, TAKEN }

## Digit set names by style; critical hits dealt use [constant CRITICAL_SET].
const STYLE_SETS: Dictionary = {
	Style.DEALT: "NoRed",
	Style.HEALED: "NoBlue",
	Style.TAKEN: "NoViolet",
}
const CRITICAL_SET: String = "NoCri"
## Suffixes of the larger first digit's set and of the rest.
const FIRST_DIGIT_SUFFIX: String = "1"
const DIGIT_SUFFIX: String = "0"
## The composed image is this tall; digits stand on a baseline near its bottom, alternately higher and lower,
## each nudged up a further pixel at random.
const IMAGE_HEIGHT: int = 57
const EVEN_BASELINE_RAISE: int = 4
const ODD_BASELINE_RAISE: int = 1
## Each digit overlaps the one before it by this fraction of the previous digit's width right of its origin.
const OVERLAP_NUMERATOR: int = 3
const OVERLAP_DENOMINATOR: int = 5
## v83: critical hits leave room on the left for the backdrop, drawn at the image's corner.
const V83_CRITICAL_PADDING: int = 30
## Classic World: a critical hit's backdrop is centered this far left of the leading digit's center, level with it (Classic
## World live screenshot; approximate).
const CRITICAL_BACKDROP_OFFSET: int = 20
## The composed number's top sits this far above the point it's shown at.
const NUMBER_TOP_OFFSET: int = 47
## Shown fully opaque for [constant OPAQUE_MS], then faded out over [constant FADE_MS], rising
## [constant RISE] pixels over the whole time.
const OPAQUE_MS: float = 400.0
const FADE_MS: float = 600.0
const RISE: float = 30.0

## Images to draw as [code][texture, top_left][/code], back to front.
var _draw_list: Array = []
var _start := Vector2.ZERO
var _elapsed_ms: float = 0.0


## Shows [param value] in [param style] at [param at] (in [param parent]'s space) on [param parent]; a value
## of 0 shows "Miss". [param critical] uses the critical digits (for damage dealt). Returns the number, or
## null when the client data has no images for it.
static func show_at(parent: Node, images: DamageNumberData, value: int, style: Style, at: Vector2i,
		critical: bool = false) -> DamageNumber:
	if images == null:
		return null
	var number := DamageNumber.new()
	var built: bool = number._build_miss(images, style, at) if value == 0 \
			else number._build_digits(images, value, style, at, critical and style == Style.DEALT)
	if not built:
		number.free()
		return null
	parent.add_child(number)
	return number


func _process(delta: float) -> void:
	_elapsed_ms += delta * 1000.0
	if _elapsed_ms >= OPAQUE_MS + FADE_MS:
		queue_free()
		return
	position = (_start + Vector2(0.0, -RISE * _elapsed_ms / (OPAQUE_MS + FADE_MS))).round()
	modulate.a = 1.0 - clampf((_elapsed_ms - OPAQUE_MS) / FADE_MS, 0.0, 1.0)


func _draw() -> void:
	for entry: Array in _draw_list:
		draw_texture(entry[0], entry[1])


## Lays out the digits of [param value] left to right: the first from the larger set, each overlapping the
## last, standing on a jittered baseline; the whole image is centered on [param at].
func _build_digits(images: DamageNumberData, value: int, style: Style, at: Vector2i, critical: bool) -> bool:
	var digit_set: String = CRITICAL_SET if critical else STYLE_SETS[style]
	var text: String = str(absi(value))
	var backdrop: Texture2D = images.critical_effect.texture if critical and images.critical_effect != null else null
	var right: int = V83_CRITICAL_PADDING if critical and not ClientRules.classic_world else 0
	var overlap: int = 0
	if backdrop != null and not ClientRules.classic_world:
		_draw_list.append([backdrop, Vector2.ZERO])
	for index: int in text.length():
		var suffix: String = FIRST_DIGIT_SUFFIX if index == 0 else DIGIT_SUFFIX
		var digit: SpriteData = images.get_digit(digit_set + suffix, int(text[index]))
		if digit == null:
			return false
		var width: int = digit.texture.get_width()
		var left: int = right - overlap
		# The client's C runtime rand() nudges each digit up a pixel or not.
		var baseline: int = IMAGE_HEIGHT - (ODD_BASELINE_RAISE if index % 2 != 0 else EVEN_BASELINE_RAISE) \
				- randi() % 2
		_draw_list.append([digit.texture, Vector2(left, baseline - digit.texture.get_height())])
		right = left + width
		@warning_ignore("integer_division")
		overlap = OVERLAP_NUMERATOR * (width - digit.origin.x) / OVERLAP_DENOMINATOR
	if backdrop != null and ClientRules.classic_world:
		right += _add_critical_backdrop(backdrop)
	@warning_ignore("integer_division")
	_start = Vector2(at.x - right / 2, at.y - NUMBER_TOP_OFFSET)
	position = _start
	return true


## Puts [param backdrop] behind the digits, centered [constant CRITICAL_BACKDROP_OFFSET] left of the leading
## digit's center and level with it, moving the digits right when it would stick out on the left. Returns how
## far they moved.
func _add_critical_backdrop(backdrop: Texture2D) -> int:
	var leading: Array = _draw_list[0]
	var leading_center: Vector2 = leading[1] + Vector2(leading[0].get_size()) / 2.0
	var top_left: Vector2 = (leading_center - Vector2(CRITICAL_BACKDROP_OFFSET, 0.0)
			- Vector2(backdrop.get_size()) / 2.0).floor()
	var shift: int = maxi(-int(top_left.x), 0)
	for entry: Array in _draw_list:
		entry[1].x += shift
	top_left.x += shift
	_draw_list.push_front([backdrop, top_left])
	return shift


## Shows the style's "Miss" image centered on [param at] with its bottom there (damage dealt and taken have
## one).
func _build_miss(images: DamageNumberData, style: Style, at: Vector2i) -> bool:
	var miss: SpriteData = images.get_miss(STYLE_SETS[style] + DIGIT_SUFFIX)
	if miss == null:
		return false
	_draw_list.append([miss.texture, Vector2.ZERO])
	@warning_ignore("integer_division")
	_start = Vector2(at.x - miss.texture.get_width() / 2, at.y - miss.texture.get_height())
	position = _start
	return true
