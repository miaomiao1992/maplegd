## Mixed hair and lens colors (decomp/spec/items.md 9a; the Cash Shop's Color Blend): a hair or face id of
## 10,000,000 or more is base × 1000 + mix color × 100 + ratio. The mix variant is the base with its color digit
## (a hair's last, a face's hundreds) set to the mix color. Each canvas of the part is the base and the mix's same
## canvas blended per pixel on 4 bits a channel: ⌊base × (100 − ratio) / 100 + mix × ratio / 100⌋, the alpha the mix's.
## Canvases of different sizes show the base. Blends are cached copies; the art itself is never changed.
class_name ColorMix
extends RefCounted

const MIXED_BASE: int = 10000000

static var _cache: Dictionary = { }


static func is_mixed(id: int) -> bool:
	return id >= MIXED_BASE


## The base style id of [param id] (itself when not mixed).
static func get_base(id: int) -> int:
	@warning_ignore("integer_division")
	return id / 1000 if is_mixed(id) else id


## The mix's share (1..99 %; 0 when not mixed).
static func get_ratio(id: int) -> int:
	return id % 100 if is_mixed(id) else 0


## The mix variant's id: the base with its color digit set to the mix color.
static func get_mix_id(id: int) -> int:
	var color: int = floori(id / 100.0) % 10
	var base: int = get_base(id)
	if is_face(base):
		return base - (floori(base / 100.0) % 10) * 100 + color * 100
	return base - base % 10 + color


## The mixed id of [param base] (its own color) with [param color] at [param ratio] %.
static func make(base: int, color: int, ratio: int) -> int:
	return base * 1000 + color * 100 + clampi(ratio, 1, 99)


static func is_face(id: int) -> bool:
	return id >= 20000 and id < 30000


## [param base] and [param mix] blended at [param ratio] % (cached), or [param base] when they differ in size.
static func blend(base: Texture2D, mix: Texture2D, ratio: int) -> Texture2D:
	if base == null or mix == null or base.get_size() != mix.get_size():
		return base
	var key: String = "%d:%d:%d" % [base.get_instance_id(), mix.get_instance_id(), ratio]
	if _cache.has(key):
		return _cache[key]
	var base_image: Image = base.get_image()
	var mix_image: Image = mix.get_image()
	if base_image == null or mix_image == null:
		return base
	base_image = base_image.duplicate()
	base_image.decompress()
	base_image.convert(Image.FORMAT_RGBA8)
	mix_image = mix_image.duplicate()
	mix_image.decompress()
	mix_image.convert(Image.FORMAT_RGBA8)
	for y: int in base_image.get_height():
		for x: int in base_image.get_width():
			var from: Color = base_image.get_pixel(x, y)
			var to: Color = mix_image.get_pixel(x, y)
			base_image.set_pixel(
				x,
				y,
				Color8(
					_mix_nibble(from.r8, to.r8, ratio),
					_mix_nibble(from.g8, to.g8, ratio),
					_mix_nibble(from.b8, to.b8, ratio),
					to.a8,
				),
			)
	var blended := ImageTexture.create_from_image(base_image)
	_cache[key] = blended
	return blended


static func _mix_nibble(base: int, mix: int, ratio: int) -> int:
	var from: int = floori(base / 17.0)
	var to: int = floori(mix / 17.0)
	return floori(from * (100 - ratio) / 100.0 + to * ratio / 100.0 + 0.00001) * 17
