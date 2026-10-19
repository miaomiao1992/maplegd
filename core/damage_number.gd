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
## Classic World: the top of the tallest digit (before the jitter) is drawn this far above the point the number is
## shown at, and a critical hit's backdrop has its top-left corner this far left of the leading digit and above
## the tallest digit's top.
const CW_TOP_OFFSET: int = 57
const CW_BACKDROP_OFFSET := Vector2i(31, 12)
## v83: the composed number's top sits this far above the point it's shown at.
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
## last, standing on a jittered baseline; the whole run is centered on [param at] (a critical hit adds its backdrop).
func _build_digits(images: DamageNumberData, value: int, style: Style, at: Vector2i, critical: bool) -> bool:
	var digit_set: String = CRITICAL_SET if critical else STYLE_SETS[style]
	var text: String = str(absi(value))
	var digits: Array[SpriteData] = []
	for index: int in text.length():
		var suffix: String = FIRST_DIGIT_SUFFIX if index == 0 else DIGIT_SUFFIX
		var digit: SpriteData = images.get_digit(digit_set + suffix, int(text[index]))
		if digit == null:
			return false
		digits.append(digit)
	var backdrop: Texture2D = images.critical_effect.texture if critical and images.critical_effect != null else null
	if ClientRules.classic_world:
		_layout_cw(digits, backdrop, at)
	else:
		_layout_v83(digits, backdrop, at)
	return true


## v83 (0x437D0F): the digits stand on a baseline near the bottom of a [constant IMAGE_HEIGHT] image whose top sits
## [constant NUMBER_TOP_OFFSET] above [param at]; a critical hit's backdrop fills the image's left corner.
func _layout_v83(digits: Array[SpriteData], backdrop: Texture2D, at: Vector2i) -> void:
	var right: int = V83_CRITICAL_PADDING if backdrop != null else 0
	if backdrop != null:
		_draw_list.append([backdrop, Vector2.ZERO])
	var overlap: int = 0
	for index: int in digits.size():
		var digit: SpriteData = digits[index]
		var left: int = right - overlap
		var top: int = IMAGE_HEIGHT + _jitter(index) - digit.texture.get_height()
		_draw_list.append([digit.texture, Vector2(left, top)])
		right = left + digit.texture.get_width()
		overlap = _get_overlap(digit)
	@warning_ignore("integer_division")
	_start = Vector2(at.x - right / 2, at.y - NUMBER_TOP_OFFSET)
	position = _start


## Classic World: the digits are bottom-aligned, the tallest one's top (before the jitter) [constant CW_TOP_OFFSET]
## above [param at], and the run is centered on it by round(−width / 2). A critical hit's backdrop sits
## [constant CW_BACKDROP_OFFSET] left of the leading digit and above the tallest top; it isn't counted in the width.
func _layout_cw(digits: Array[SpriteData], backdrop: Texture2D, at: Vector2i) -> void:
	var tallest: int = 0
	for digit: SpriteData in digits:
		tallest = maxi(tallest, digit.texture.get_height())
	if backdrop != null:
		_draw_list.append([backdrop, Vector2(-CW_BACKDROP_OFFSET.x, -CW_BACKDROP_OFFSET.y)])
	var right: int = 0
	var overlap: int = 0
	for index: int in digits.size():
		var digit: SpriteData = digits[index]
		var left: int = right - overlap
		var top: int = tallest + _jitter(index) - digit.texture.get_height()
		_draw_list.append([digit.texture, Vector2(left, top)])
		right = left + digit.texture.get_width()
		overlap = _get_overlap(digit)
	_start = Vector2(at.x + roundi(-right / 2.0), at.y - CW_TOP_OFFSET)
	position = _start


## How far a digit's bottom is raised: by 4 px (even positions) or 1 px (odd), and a further pixel at random (the C
## runtime's rand()).
static func _jitter(index: int) -> int:
	return -(ODD_BASELINE_RAISE if index % 2 != 0 else EVEN_BASELINE_RAISE) - randi() % 2


## How far the next digit overlaps [param digit]: 3/5 of its width right of its origin (so it advances
## originX + ceil(0.4 × (width − originX))).
static func _get_overlap(digit: SpriteData) -> int:
	@warning_ignore("integer_division")
	return OVERLAP_NUMERATOR * (digit.texture.get_width() - digit.origin.x) / OVERLAP_DENOMINATOR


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
