## A character's Effects Settings (avatar.md 33a; CW v2.0.0): five on / off flags, all on by default, that belong to
## the character's look, so each client applies a character's own flags to that character. Held as bits (bit n = flag
## n of [enum Flag]); on the wire and in the window they are five 0 / 1 values in [enum Flag] order; the server keeps
## them in QuestEx [constant RECORD], which is also what the client reads its own character's flags from.
class_name EffectOptions
extends RefCounted

## The flags, in the order they travel. "Weapon" is only the heading of the first three.
enum Flag {
	## Default Effects: a cash weapon skin's effect pieces in every action but jump.
	WP_NORMAL,
	## Jump Effects: a cash weapon skin's effect pieces in the jump action.
	WP_JUMP,
	## Special Effects: the weapon's per-action "particle" effect (no live data has one).
	WP_PARTICLE,
	## Cape: the cape's ItemEff effect and its info/effect trail.
	CAPE,
	## Hat: the cap's ItemEff effect and its info/effect trail.
	CAP,
}

const COUNT: int = 5
const ALL_ON: int = (1 << COUNT) - 1
## The QuestEx record the flags are kept in and its keys, by [enum Flag] ("0" is off; anything else, or a missing
## key, is on).
const RECORD: int = 90013
const KEYS: Array[String] = ["wp_normal", "wp_jump", "wp_particle", "cape", "cap"]
## The category of the look entry that carries the flags: [code][LOOK_CATEGORY, bits][/code], left out while every
## flag is on.
const LOOK_CATEGORY: String = "EffectOptions"


## Whether [param flag] is on in [param options].
static func is_on(options: int, flag: Flag) -> bool:
	return options & (1 << flag) != 0


## [param options] with [param flag] turned [param on].
static func with_flag(options: int, flag: Flag, on: bool) -> int:
	return (options | (1 << flag)) if on else (options & ~(1 << flag))


## Whether [param values] is what a request may carry: [constant COUNT] whole numbers, each 0 or 1.
static func are_valid_values(values: Variant) -> bool:
	if not values is Array or (values as Array).size() != COUNT:
		return false
	for value: Variant in values:
		if not (value is int or value is float) or (value != 0 and value != 1):
			return false
	return true


## The bits of five 0 / 1 [param values] (missing ones are on).
static func from_values(values: Array) -> int:
	var options: int = ALL_ON
	for flag: int in mini(values.size(), COUNT):
		if int(values[flag]) == 0:
			options &= ~(1 << flag)
	return options


## [param options] as five 0 / 1 values in [enum Flag] order.
static func to_values(options: int) -> Array[int]:
	var values: Array[int] = []
	for flag: int in COUNT:
		values.append(1 if options & (1 << flag) != 0 else 0)
	return values


## The bits of QuestEx [constant RECORD]'s [param text].
static func from_record(text: String) -> int:
	var saved: Dictionary = QuestRecords.parse_ex(text)
	var options: int = ALL_ON
	for flag: int in COUNT:
		if str(saved.get(KEYS[flag], "1")) == "0":
			options &= ~(1 << flag)
	return options


## [param options] as QuestEx [constant RECORD]'s text, every key written.
static func to_record(options: int) -> String:
	var saved: Dictionary = { }
	for flag: int in COUNT:
		saved[KEYS[flag]] = 1 if options & (1 << flag) != 0 else 0
	return QuestRecords.format_ex(saved)


## The flags [param look] carries (all on without the entry).
static func get_from_look(look: Array) -> int:
	for entry: Array in look:
		if is_look_entry(entry):
			return int(entry[1]) & ALL_ON
	return ALL_ON


## [param look] carrying [param options] (a copy; the entry goes last and is left out while every flag is on).
static func put_in_look(look: Array, options: int) -> Array:
	var with_options: Array = look.filter(
		func(entry: Array) -> bool:
			return not is_look_entry(entry),
	)
	if options & ALL_ON != ALL_ON:
		with_options.append([LOOK_CATEGORY, options & ALL_ON])
	return with_options


## Whether look entry [param entry] is the flags' entry rather than a part.
static func is_look_entry(entry: Array) -> bool:
	return entry.size() >= 2 and entry[0] is String and entry[0] == LOOK_CATEGORY
