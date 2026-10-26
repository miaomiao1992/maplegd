## Palette dyes (decomp/spec/items.md 10 "Palettes"): an equip's dye is {"range", "tone", "chroma", "brightness"} in its
## entry's data ([constant DATA_KEY]): the color range (0 All, 1 Red, 2 Yellow, 3 Green, 4 Cyan, 5 Blue, 6 Magenta),
## the hue rotation (0..359°) and the chroma / brightness bytes (1..199, 100 neutral; shown − 100). Worn, it travels
## as the look entry's third element, so others see it. Drawing recolors every canvas of the part per pixel the
## client's way ([method recolor]: a recolored copy, cached; the art itself is never changed). Inventory icons aren't
## dyed.
class_name Dye
extends RefCounted

const DATA_KEY: String = "dye"
## SP 3316–3322.
const RANGE_NAMES: Array[String] = [
	"All Color Series",
	"Red Color Series",
	"Yellow Color Series",
	"Green Color Series",
	"Cyan Color Series",
	"Blue Color Series",
	"Magenta Color Series",
]
## SP 6177 (its leading line break is the tooltip's paragraph gap).
const LINE_FORMAT: String = "%s, Tone: %s, Chroma: %s, Brightness: %s"
const NEUTRAL: int = 100

## [texture instance id, dye key] → the recolored copy.
static var _cache: Dictionary = { }


## The dye in [param data] (an inventory entry's data), or {} when undyed.
static func of(data: Dictionary) -> Dictionary:
	var dye: Variant = data.get(DATA_KEY, { })
	return dye if dye is Dictionary and is_dyed(dye) else { }


static func is_dyed(dye: Dictionary) -> bool:
	return (
		not dye.is_empty()
		and (
			int(dye.get("tone", 0)) != 0 or int(dye.get("chroma", NEUTRAL)) != NEUTRAL
			or int(dye.get("brightness", NEUTRAL)) != NEUTRAL
		)
	)


## A random dye, as CW's server picks for the Mystery Palette: tone 0..359, chroma and brightness 1..199, the All
## range (the live samples are all "All Color Series"; the server may pick others, M).
static func random(random_source: RandomNumberGenerator = null) -> Dictionary:
	var source: RandomNumberGenerator = random_source if random_source != null else RandomNumberGenerator.new()
	if random_source == null:
		source.randomize()
	return {
		"range": 0,
		"tone": source.randi_range(0, 359),
		"chroma": source.randi_range(1, 199),
		"brightness": source.randi_range(1, 199),
	}


## The tooltip's dye line (SP 6177): "All Color Series, Tone: +177, Chroma: -33, Brightness: -30".
static func describe(dye: Dictionary) -> String:
	var color_range: int = clampi(int(dye.get("range", 0)), 0, RANGE_NAMES.size() - 1)
	return LINE_FORMAT % [
		RANGE_NAMES[color_range],
		_signed(int(dye.get("tone", 0))),
		_signed(int(dye.get("chroma", NEUTRAL)) - NEUTRAL),
		_signed(int(dye.get("brightness", NEUTRAL)) - NEUTRAL),
	]


static func _signed(value: int) -> String:
	return "%+d" % value


## [param texture] recolored by [param dye] (cached), or [param texture] itself when undyed.
static func recolor(texture: Texture2D, dye: Dictionary) -> Texture2D:
	if texture == null or not is_dyed(dye):
		return texture
	var key: String = "%d:%d:%d:%d:%d" % [
		texture.get_instance_id(),
		int(dye.get("range", 0)),
		int(dye.get("tone", 0)),
		int(dye.get("chroma", NEUTRAL)),
		int(dye.get("brightness", NEUTRAL)),
	]
	if _cache.has(key):
		return _cache[key]
	var image: Image = texture.get_image()
	if image == null:
		return texture
	image = image.duplicate()
	image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	for y: int in image.get_height():
		for x: int in image.get_width():
			var pixel: Color = image.get_pixel(x, y)
			if pixel.a8 == 0:
				continue
			image.set_pixel(x, y, recolor_pixel(pixel, dye))
	var recolored := ImageTexture.create_from_image(image)
	_cache[key] = recolored
	return recolored


## One pixel by [param dye] (items.md 10: RGB → HSV; the range gate; chroma, clamped; brightness (with the
## original S), clamped; the hue rotated; HSV → RGB). The result is stored with 4 bits a channel, ⌊value × 15⌋ × 17,
## not the spec's ⌊value × 255⌋: the user's live image.png matches only so (243 of 244 pixels on both shirts).
## Alpha is kept.
static func recolor_pixel(pixel: Color, dye: Dictionary) -> Color:
	var hue: float = pixel.h * 360.0
	var saturation: float = pixel.s
	var value: float = pixel.v
	var color_range: int = int(dye.get("range", 0))
	if color_range > 0:
		if saturation == 0.0 or value == 0.0:
			return pixel
		var center: float = 60.0 * (color_range - 1)
		var distance: float = fmod(absf(hue - center), 360.0)
		if minf(distance, 360.0 - distance) > 30.0:
			return pixel
	var chroma: float = int(dye.get("chroma", NEUTRAL)) / 100.0
	var new_saturation: float = saturation
	var new_value: float = value
	if chroma < 1.0:
		new_saturation = saturation * chroma
		new_value = value - 0.5 * saturation * value * (1.0 - chroma)
	elif chroma > 1.0 and saturation != 0.0 and value != 1.0:
		var more: float = chroma - 1.0
		new_saturation = saturation + (1.0 - value) * more * (2.0 - saturation)
		new_value = value + value * more * (1.0 - saturation)
	# Clamped before the brightness step too (live image.png: the 177-chroma shirt only matches so).
	new_saturation = clampf(new_saturation, 0.0, 1.0)
	new_value = clampf(new_value, 0.0, 1.0)
	var brightness: float = int(dye.get("brightness", NEUTRAL)) / 100.0
	if brightness < 1.0:
		new_value = new_value - saturation * new_value * (1.0 - brightness)
	elif brightness > 1.0 and value > 0.0:
		var more: float = brightness - 1.0
		new_saturation = new_saturation - new_saturation * more
		new_value = new_value + (1.0 - 0.8 * saturation) * (1.0 - new_value) * more
	new_saturation = clampf(new_saturation, 0.0, 1.0)
	new_value = clampf(new_value, 0.0, 1.0)
	var new_hue: float = fposmod(hue + int(dye.get("tone", 0)), 360.0)
	var shifted := Color.from_hsv(new_hue / 360.0, new_saturation, new_value, 1.0)
	# The recolored canvas keeps 4 bits a channel: ⌊value × 15⌋ × 17 (live: every dyed pixel is a multiple of 17).
	return Color8(_four_bits(shifted.r), _four_bits(shifted.g), _four_bits(shifted.b), pixel.a8)


static func _four_bits(channel: float) -> int:
	return floori(channel * 15.0 + 0.00001) * 17
