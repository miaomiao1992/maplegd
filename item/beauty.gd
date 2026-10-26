## Beauty's shared rules (items.md "Beauty, crates and stamps"): the salon coupons by kind, the launch style pools
## (res://server/data/beauty_lists.json, from meowdb's launch lists: CW's pools are server data), and the looks a
## choice makes. A hair id is style + color (0-7, the last digit); a face id is style + 100 × eye color (0-8); the
## skin is 0-6 (bodies 2000-2006). A new hairstyle keeps the hair color, a new face the eye color; a color choice
## keeps the style.
class_name Beauty
extends RefCounted

const DATA_PATH: String = "res://server/data/beauty_lists.json"
const HAIR: String = "hair"
const HAIR_COLOR: String = "haircolor"
const FACE: String = "face"
const EYE_COLOR: String = "eyecolor"
const SKIN: String = "skin"
## The live coupons (cash, items.md 2): kind and whether the style is random (Mystery) or chosen (Signature).
const COUPONS: Dictionary[int, Array] = {
	5150000: [HAIR, true],
	5150100: [HAIR, false],
	5151000: [HAIR_COLOR, true],
	5151100: [HAIR_COLOR, false],
	5152000: [FACE, true],
	5152200: [FACE, false],
	5152100: [EYE_COLOR, false],
	5153000: [SKIN, false],
}
const HAIR_COLORS: int = 8
## The style dialog's color names (sub_1401F2D10 / sub_1401F2F00; not the Beauty Album's).
const HAIR_COLOR_NAMES: Array[String] = ["Black", "Red", "Orange", "Yellow", "Green", "Blue", "Violet", "Hazel"]
const LENS_COLOR_NAMES: Array[String] = [
	"Black",
	"Blue",
	"Red",
	"Green",
	"Hazel",
	"Sapphire",
	"Violet",
	"Amethyst",
	"White",
]
const MIXED_NAME: String = "ColorBlend %s ( %s %d : %s %d )"
const EYE_COLORS: int = 9
const SKINS: int = 7
## The appearance key each kind changes.
const KEYS: Dictionary[String, String] = {
	HAIR: "hair",
	HAIR_COLOR: "hair",
	FACE: "face",
	EYE_COLOR: "face",
	SKIN: "skin",
}

static var _lists: Dictionary = { }


static func get_kind(coupon_id: int) -> String:
	return str(COUPONS[coupon_id][0]) if COUPONS.has(coupon_id) else ""


static func is_random(coupon_id: int) -> bool:
	return COUPONS.has(coupon_id) and bool(COUPONS[coupon_id][1])


static func get_hair_color(hair: int) -> int:
	return hair % 10


static func get_eye_color(face: int) -> int:
	@warning_ignore("integer_division")
	return face / 100 % 10


## The style the coupon's pool lists for [param kind] ("hair" / "face"), [param random] or not, by gender (0 male).
static func get_pool(kind: String, random: bool, gender: int) -> Array[int]:
	_load()
	var pools: Dictionary = _lists.get(kind, { })
	var pool: Array[int] = []
	for id: Variant in (
		pools.get("mystery" if random else "signature", { }) as Dictionary
	).get("female" if gender == 1 else "male", []):
		pool.append(int(id))
	return pool


## The looks [param coupon_id] offers a character of [param appearance] and [param gender] (as full ids for the
## appearance key it changes), the current one left out (the client does that too; items.md 3).
static func get_choices(coupon_id: int, appearance: Dictionary, gender: int) -> Array[int]:
	var hair: int = int(appearance.get("hair", 30000))
	var face: int = int(appearance.get("face", 20000))
	var choices: Array[int] = []
	match get_kind(coupon_id):
		HAIR:
			for style: int in get_pool(HAIR, is_random(coupon_id), gender):
				choices.append(style + get_hair_color(hair))
		HAIR_COLOR:
			for color: int in HAIR_COLORS:
				choices.append(hair - get_hair_color(hair) + color)
		FACE:
			for style: int in get_pool(FACE, is_random(coupon_id), gender):
				choices.append(style + 100 * get_eye_color(face))
		EYE_COLOR:
			for color: int in EYE_COLORS:
				choices.append(face - 100 * get_eye_color(face) + 100 * color)
		SKIN:
			for skin: int in SKINS:
				choices.append(skin)
	var current: int = int(appearance.get(KEYS.get(get_kind(coupon_id), "hair"), 0))
	return choices.filter(
		func(id: int) -> bool:
			return id != current and _exists(coupon_id, id),
	)


## [param appearance] with [param kind]'s key set to [param value].
static func apply(appearance: Dictionary, kind: String, value: int) -> Dictionary:
	var changed: Dictionary = appearance.duplicate()
	changed[KEYS[kind]] = value
	return changed


## [param look] ([category, id] pairs: body, head, face, hair, worn items) with [param kind]'s part set to
## [param value]: the body and head for a skin.
static func swap_look(look: Array, kind: String, value: int) -> Array:
	var swapped: Array = []
	for entry: Variant in look:
		var pair: Array = (entry as Array).duplicate()
		match KEYS.get(kind, ""):
			"hair":
				if pair[0] == "Hair":
					pair[1] = value
			"face":
				if pair[0] == "Face":
					pair[1] = value
			"skin":
				if pair[0] == "" and int(pair[1]) < AvatarLook.HEAD_ID:
					pair[1] = AvatarLook.BODY_ID + value
				elif pair[0] == "" and int(pair[1]) < AvatarLook.HEAD_ID + 1000:
					pair[1] = AvatarLook.HEAD_ID + value
		swapped.append(pair)
	return swapped


## The name of a hair or face (its String/Eqp name), "" for a skin.
static func get_style_name(kind: String, value: int) -> String:
	if kind == SKIN:
		return ""
	var part: AvatarPartData = Assets.avatar_part("Hair" if KEYS[kind] == "hair" else "Face", value)
	return part.item_name if part != null else ""


## The style dialog's name of hair / face [param value] (login-and-channels.md 7 "Style names"): "<color> <name>",
## the color by a hair's last digit or a face's hundreds digit ([constant HAIR_COLOR_NAMES] / [constant
## LENS_COLOR_NAMES]); none for a style with noColorName or a skin. A mixed id ([ColorMix]) is "ColorBlend <name>
## ( <base> <100 − ratio> : <add> <ratio> )" (SP 5287; the joining is M).
static func get_display_name(kind: String, value: int) -> String:
	if kind == SKIN:
		return ""
	var base: int = ColorMix.get_base(value)
	var style_name: String = get_style_name(kind, base)
	var part: AvatarPartData = Assets.avatar_part("Hair" if KEYS[kind] == "hair" else "Face", base)
	if part != null and int(part.info.get("noColorName", 0)) != 0:
		return style_name
	var face: bool = KEYS[kind] == "face"
	var names: Array[String] = LENS_COLOR_NAMES if face else HAIR_COLOR_NAMES
	var color: int = get_eye_color(base) if face else get_hair_color(base)
	if ColorMix.is_mixed(value):
		var add: int = floori(value / 100.0) % 10
		var ratio: int = ColorMix.get_ratio(value)
		return MIXED_NAME % [style_name, names[color], 100 - ratio, names[clampi(add, 0, names.size() - 1)], ratio]
	return "%s %s" % [names[clampi(color, 0, names.size() - 1)], style_name]


## Whether the look exists in the converted data (a missing color of a style isn't offered).
static func _exists(coupon_id: int, id: int) -> bool:
	match KEYS.get(get_kind(coupon_id), ""):
		"hair":
			return Assets.avatar_part("Hair", id) != null
		"face":
			return Assets.avatar_part("Face", id) != null
	return true


static func _load() -> void:
	if not _lists.is_empty():
		return
	var file := FileAccess.open(DATA_PATH, FileAccess.READ)
	if file == null:
		push_warning("Missing beauty lists: " + DATA_PATH)
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if parsed is Dictionary:
		_lists = parsed


## A hair or face's gender from its id (3x0xx / 2x0xx male, 3x1xx / 2x1xx female), -1 for the unisex 32xxx / 22xxx.
static func get_style_gender(style: int) -> int:
	@warning_ignore("integer_division")
	var digit: int = style / 1000 % 10
	return digit if digit <= 1 else -1


## Whether [param item] is a direct cosmetic coupon.
static func is_cosmetic(item: ItemData) -> bool:
	return item != null and int(item.spec.get("cosmetic", 0)) > 0
