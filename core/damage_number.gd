## A damage number (or "Miss") that rises from where a hit landed and fades out, like the v83 client's
## (0x437D0F for numbers, 0x438A21 / 0x43DE28 for misses): the digits are composed into one image, shown fully
## opaque for a moment, then faded out while it rises.
## The Options window's Damage Skin Effects (decomp/spec/animation-and-effects.md 18) pick the motion: Basic (that
## rise), Cascading ("volcano": a 0.6 s arc to a random side, dx = 166.67 t² · side, dy = −26 |dx|^0.3, scale 2 → 1
## over 0.15 s then → 0.7) or Blade (0.6 s in place, scale 1.4 → 1 over 0.12 s), both fading as clamp((0.6 − t) /
## 0.2, 0, 1); the Mini rows scale it all by 0.75. Scaling is around the run's top center (x, anchor y − 57). The
## style applies to mob damage, mob heals and damage to characters, not to a character's heal or its Miss / guard;
## a mob's Miss only loses its rise under Blade.
class_name DamageNumber
extends Node2D

## Colors by what happened: damage dealt to a mob (red), healing (blue) or damage the character took (violet).
enum Style {
	DEALT,
	HEALED,
	TAKEN,
}

## Digit set names by style; critical hits dealt use [constant CRITICAL_SET].
const STYLE_SETS: Dictionary = { Style.DEALT: "NoRed", Style.HEALED: "NoBlue", Style.TAKEN: "NoViolet" }
const CRITICAL_SET: String = "NoCri"
## Suffixes of the larger first digit's set and of the rest.
const FIRST_DIGIT_SUFFIX: String = "1"
const DIGIT_SUFFIX: String = "0"
## Digits stand alternately higher and lower, each nudged up a further pixel at random.
const EVEN_BASELINE_RAISE: int = 4
const ODD_BASELINE_RAISE: int = 1
## Each digit overlaps the one before it by this fraction of the previous digit's width right of its origin.
const OVERLAP_NUMERATOR: int = 3
const OVERLAP_DENOMINATOR: int = 5
## The top of the tallest digit (before the jitter) is drawn this far above the point the number is shown at, and
## a critical hit's backdrop has its top-left corner this far left of the leading digit and above the tallest
## digit's top.
const TOP_OFFSET: int = 57
const BACKDROP_OFFSET := Vector2i(31, 12)
## Shown fully opaque for [constant OPAQUE_MS], then faded out over [constant FADE_MS], rising
## [constant RISE] pixels over the whole time.
const OPAQUE_MS: float = 400.0
const FADE_MS: float = 600.0
const RISE: float = 30.0
## Damage Skin Effects motions (option % 3) and the Mini rows' factor (options 3–5).
enum Motion {
	BASIC,
	VOLCANO,
	BLADE,
}
const MINI_FROM: int = 3
const MINI_SCALE: float = 0.75
const STYLED_LIFE_MS: float = 600.0
const STYLED_FADE_MS: float = 200.0
const VOLCANO_DX: float = 166.67
const VOLCANO_DY: float = -26.0
const VOLCANO_DY_POWER: float = 0.3
const VOLCANO_STEP_S: float = 0.03
const VOLCANO_GROW_UNTIL_S: float = 0.15
const BLADE_START_SCALE: float = 1.4
const BLADE_SHRINK_PER_S: float = 3.3333

## Images to draw as [code][texture, top_left][/code], back to front.
var _draw_list: Array = []
var _start := Vector2.ZERO
var _elapsed_ms: float = 0.0
var _motion: Motion = Motion.BASIC
var _mini: bool = false
## Volcano's side (±1).
var _side: float = 1.0
## The scaling origin from [member _start] (the run's top center).
var _origin := Vector2.ZERO
var _miss: bool = false


## Shows [param value] in [param style] at [param at] (in [param parent]'s space) on [param parent]; a value
## of 0 shows "Miss" ("guard" for a shield block when [param guard]). [param critical] uses the critical digits
## (for damage dealt). It starts [param delay_ms] late. Returns the number, or null when the client data has no
## images for it.
## [param styled]: whether the Damage Skin Effects option applies (not to a character's own heal).
static func show_at(
	parent: Node,
	images: DamageNumberData,
	value: int,
	style: Style,
	at: Vector2i,
	critical: bool = false,
	guard: bool = false,
	delay_ms: int = 0,
	styled: bool = true,
) -> DamageNumber:
	if images == null:
		return null
	var number := DamageNumber.new()
	if not number.setup(images, value, style, at, critical, guard, delay_ms, styled):
		number.free()
		return null
	parent.add_child(number)
	return number


## Sets up a new number with the arguments of [method show_at] (minus the parent). Returns false when the client
## data has no images for it.
func setup(
	images: DamageNumberData,
	value: int,
	style: Style,
	at: Vector2i,
	critical: bool = false,
	guard: bool = false,
	delay_ms: int = 0,
	styled: bool = true,
) -> bool:
	# A character's Miss and guard never take the style; a mob's Miss only Blade's lack of rise.
	var effect: int = get_effect() if styled and not (value == 0 and style != Style.DEALT) else 0
	_motion = effect % 3 as Motion
	_mini = effect >= MINI_FROM and value != 0
	_miss = value == 0
	_side = 1.0 if randi() % 2 == 0 else -1.0
	var built: bool = (
		_build_miss(images, style, at, guard)
		if value == 0
		else _build_digits(images, value, style, at, critical and style == Style.DEALT)
	)
	if not built:
		return false
	_elapsed_ms = -delay_ms
	visible = delay_ms <= 0
	return true


## The Damage Skin Effects option (0–5).
static func get_effect() -> int:
	return GameOptions.get_options().get_value(GameOptions.DAMAGE_EFFECT)


## Whether mob numbers stand at one spot (Blade: no line step).
static func is_blade() -> bool:
	return get_effect() % 3 == Motion.BLADE


func _process(delta: float) -> void:
	_elapsed_ms += delta * 1000.0
	if _elapsed_ms < 0.0:
		return
	visible = true
	var basic: bool = _motion == Motion.BASIC or _miss
	if _elapsed_ms >= (OPAQUE_MS + FADE_MS if basic else STYLED_LIFE_MS):
		queue_free()
		return
	var t: float = _elapsed_ms / 1000.0
	var offset := Vector2.ZERO
	var size_scale: float = 1.0
	if basic:
		# Blade keeps a mob's Miss in place.
		if _motion != Motion.BLADE:
			offset.y = -RISE * _elapsed_ms / (OPAQUE_MS + FADE_MS)
		modulate.a = 1.0 - clampf((_elapsed_ms - OPAQUE_MS) / FADE_MS, 0.0, 1.0)
	else:
		modulate.a = clampf((STYLED_LIFE_MS - _elapsed_ms) / STYLED_FADE_MS, 0.0, 1.0)
		if _motion == Motion.VOLCANO:
			offset.x = VOLCANO_DX * t * t * _side
			offset.y = VOLCANO_DY * pow(absf(offset.x), VOLCANO_DY_POWER)
			var steps: float = t / VOLCANO_STEP_S
			size_scale = 2.0 - steps * 0.2 if t < VOLCANO_GROW_UNTIL_S else 1.0 - 0.02 * (steps - 5.0)
		else:
			size_scale = clampf(BLADE_START_SCALE - BLADE_SHRINK_PER_S * t, 1.0, BLADE_START_SCALE)
	if _mini:
		size_scale *= MINI_SCALE
	scale = Vector2(size_scale, size_scale)
	# Scaled around the run's top center, which moves by the offset.
	position = (_start + _origin * (1.0 - size_scale) + offset).round()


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
	_layout(digits, backdrop, at)
	return true


## Places the digits bottom-aligned, the tallest one's top (before the jitter) [constant TOP_OFFSET] above
## [param at], the run centered on it by round(−width / 2). A critical hit's backdrop sits [constant BACKDROP_OFFSET]
## left of the leading digit and above the tallest top; it isn't counted in the width.
func _layout(digits: Array[SpriteData], backdrop: Texture2D, at: Vector2i) -> void:
	var tallest: int = 0
	for digit: SpriteData in digits:
		tallest = maxi(tallest, digit.texture.get_height())
	if backdrop != null:
		_draw_list.append([backdrop, Vector2(-BACKDROP_OFFSET.x, -BACKDROP_OFFSET.y)])
	var right: int = 0
	var overlap: int = 0
	for index: int in digits.size():
		var digit: SpriteData = digits[index]
		var left: int = right - overlap
		var top: int = tallest + _jitter(index) - digit.texture.get_height()
		_draw_list.append([digit.texture, Vector2(left, top)])
		right = left + digit.texture.get_width()
		overlap = _get_overlap(digit)
	_start = Vector2(at.x + roundi(-right / 2.0), at.y - TOP_OFFSET)
	_origin = Vector2(at.x - _start.x, 0.0)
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


## Shows the style's "Miss" image ("guard" when [param guard]) centered on [param at] with its bottom there
## (damage dealt and taken have them).
func _build_miss(images: DamageNumberData, style: Style, at: Vector2i, guard: bool) -> bool:
	var digit_set: String = STYLE_SETS[style] + DIGIT_SUFFIX
	var miss: SpriteData = images.get_guard(digit_set) if guard else null
	if miss == null:
		miss = images.get_miss(digit_set)
	if miss == null:
		return false
	_draw_list.append([miss.texture, Vector2.ZERO])
	@warning_ignore("integer_division")
	_start = Vector2(at.x - miss.texture.get_width() / 2, at.y - miss.texture.get_height())
	position = _start
	return true
