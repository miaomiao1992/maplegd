## The character creation rules (characters.md "Name rules", "Creation"), converted from Etc/MakeCharInfo.img and
## Etc/ForbiddenName.img. The server checks every new character against them; the creation screen offers the looks.
class_name CreationRules
extends Resource

## Name limits: 4–12 bytes of A–Z, a–z, 0–9, fewer than 4 of 'I' and 'l' together.
const NAME_MIN_LENGTH: int = 4
const NAME_MAX_LENGTH: int = 12
const NAME_MAX_I_AND_L: int = 3
## Each stat starts at 4 and stays within 4..12; the four sum to 25.
const STAT_MIN: int = 4
const STAT_MAX: int = 12
const STAT_TOTAL: int = 25

## 1 = both genders, 2 = male only, 3 = female only.
@export var choosable_gender: int = 1
## The skin numbers (MakeCharInfo's ids − 12000; v2.0.0: 0–3, 7 Alabaster and 8 Clay).
@export var skins: Array = []
## Gender (0 male, 1 female) → {"face", "hair", "top", "bottom", "shoes", "weapon": item ids in display order,
## "hair_colors": listed hair id → its 8 color ids}.
@export var looks: Dictionary = { }
## The names nobody may take, lowercase.
@export var forbidden_names: PackedStringArray = []


## Whether [param character_name] passes the client's own checks (length, letters and digits, 'I' / 'l').
static func is_name_well_formed(character_name: String) -> bool:
	var length: int = character_name.to_utf8_buffer().size()
	if length < NAME_MIN_LENGTH or length > NAME_MAX_LENGTH:
		return false
	var i_and_l: int = 0
	for character: String in character_name:
		var code: int = character.unicode_at(0)
		var is_letter_or_digit: bool = (
			(code >= 0x41 and code <= 0x5A) or (code >= 0x61 and code <= 0x7A) or (code >= 0x30 and code <= 0x39)
		)
		if not is_letter_or_digit:
			return false
		if character == "I" or character == "l":
			i_and_l += 1
	return i_and_l <= NAME_MAX_I_AND_L


## Whether [param character_name] is on the forbidden list.
func is_name_forbidden(character_name: String) -> bool:
	return forbidden_names.has(character_name.to_lower())


## Whether [param gender] may be chosen.
func is_gender_allowed(gender: int) -> bool:
	match choosable_gender:
		2:
			return gender == 0
		3:
			return gender == 1
	return gender == 0 or gender == 1


## Whether [param choice] (a create request: gender, skin, face, hair, top, bottom, shoes, weapon and the four stats)
## keeps to the rules; the name is checked on its own.
func is_choice_allowed(choice: Dictionary) -> bool:
	var gender: int = int(choice.get("gender", -1))
	if not is_gender_allowed(gender) or not looks.has(gender) or int(choice.get("skin", -1)) not in skins:
		return false
	var parts: Dictionary = looks[gender]
	for part: String in ["face", "top", "bottom", "shoes", "weapon"]:
		if int(choice.get(part, 0)) not in parts[part]:
			return false
	var hair_allowed: bool = false
	for colors: Array in (parts["hair_colors"] as Dictionary).values():
		hair_allowed = hair_allowed or int(choice.get("hair", 0)) in colors
	if not hair_allowed:
		return false
	var total: int = 0
	for stat: String in ["strength", "dexterity", "intelligence", "luck"]:
		var value: int = int(choice.get(stat, 0))
		if value < STAT_MIN or value > STAT_MAX:
			return false
		total += value
	return total == STAT_TOTAL
