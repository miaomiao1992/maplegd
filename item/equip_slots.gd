## Where equipment goes (decomp/spec/items.md "Equipment"): equipped normal items sit in the Equip tab at position
## −slot (cash ones in the Deco tab at −100 − slot), the slot by the item's family (id / 10000). Also the avatar
## category an equip is drawn as, two-handed weapons, and an equip's stats as an item instance.
class_name EquipSlots
extends RefCounted

const CAP: int = 1
const FACE_ACCESSORY: int = 2
const EYE_ACCESSORY: int = 3
const EARRING: int = 4
const TOP: int = 5
const BOTTOM: int = 6
const SHOES: int = 7
const GLOVES: int = 8
const CAPE: int = 9
const SHIELD: int = 10
const WEAPON: int = 11
const RING: int = 12
## The four ring slots (items.md "Equipment" 1): a ring may go in any of them.
const RING_SLOTS: Array[int] = [RING, 13, 15, 16]
const PENDANT: int = 17
## The pet's equip (cash slot 14; pets.md "Commands and food" 2a).
const PET_EQUIP: int = 14
## Cash items are equipped at −(CASH_OFFSET + slot).
const CASH_OFFSET: int = 100
## Slot by family (id / 10000); weapons (130-170) are [constant WEAPON].
const SLOT_BY_FAMILY: Dictionary[int, int] = {
	100: CAP,
	101: FACE_ACCESSORY,
	102: EYE_ACCESSORY,
	103: EARRING,
	104: TOP,
	105: TOP,
	106: BOTTOM,
	107: SHOES,
	108: GLOVES,
	109: SHIELD,
	110: CAPE,
	111: RING,
	112: PENDANT,
	180: PET_EQUIP,
}
## The avatar category (Character.wz folder) by family.
const CATEGORY_BY_FAMILY: Dictionary[int, String] = {
	100: "Cap",
	101: "Accessory",
	102: "Accessory",
	103: "Accessory",
	104: "Coat",
	105: "Longcoat",
	106: "Pants",
	107: "Shoes",
	108: "Glove",
	109: "Shield",
	110: "Cape",
	111: "Ring",
	112: "Accessory",
}
const OVERALL_FAMILY: int = 105
const BOTTOM_FAMILY: int = 106
## An equip instance's stats: its "inc" values, the upgrade slots left ("tuc") and the upgrades done.
const STAT_KEYS: Array[String] = [
	"incSTR",
	"incDEX",
	"incINT",
	"incLUK",
	"incMHP",
	"incMMP",
	"incPAD",
	"incMAD",
	"incPDD",
	"incMDD",
	"incACC",
	"incEVA",
	"incSpeed",
	"incJump",
	"incCRT",
	"incCRD",
	"incWAT",
]
const UPGRADE_SLOTS: String = "tuc"
const UPGRADES: String = "upgrades"
## Drop variance (see [method make_stats]): ±(floor(stat / 10) + 1), at most ±5; the crit rate never varies.
const VARIANCE_STEP: int = 10
const VARIANCE_CAP: int = 5
const FIXED_KEYS: Array[String] = ["incCRT"]


static func get_family(item_id: int) -> int:
	@warning_ignore("integer_division")
	return item_id / 10000


static func is_weapon(item_id: int) -> bool:
	var family: int = get_family(item_id)
	return family >= 130 and family <= 170


## The slot [param item_id] goes in (0 for none).
static func get_slot(item_id: int) -> int:
	return WEAPON if is_weapon(item_id) else int(SLOT_BY_FAMILY.get(get_family(item_id), 0))


## The avatar category [param item_id] is drawn with ("" for none).
static func get_category(item_id: int) -> String:
	return "Weapon" if is_weapon(item_id) else str(CATEGORY_BY_FAMILY.get(get_family(item_id), ""))


## The look entry of worn inventory entry [param entry] ([item id, count, data]): [category, item id], plus its
## palette dye ([Dye]) as a third element when dyed.
static func look_entry(entry: Array) -> Array:
	var item_id: int = int(entry[0])
	var dye: Dictionary = Dye.of(entry[2]) if entry.size() > 2 and entry[2] is Dictionary else { }
	return [get_category(item_id), item_id, dye.duplicate()] if not dye.is_empty() else [get_category(item_id), item_id]


## Weapon types 40-59 are two-handed (items.md "Equipment" 5).
static func is_two_handed(item_id: int) -> bool:
	return is_weapon(item_id) and get_family(item_id) % 100 >= 40 and get_family(item_id) % 100 <= 59


static func is_overall(item_id: int) -> bool:
	return get_family(item_id) == OVERALL_FAMILY


static func is_bottom(item_id: int) -> bool:
	return get_family(item_id) == BOTTOM_FAMILY


## The equipped position of [param item_id] (negative; cash items in the Deco tab's range).
static func get_position(item_id: int, cash: bool = false) -> int:
	return -(get_slot(item_id) + (CASH_OFFSET if cash else 0))


## Every position [param item_id] may be worn at: a ring's four, else its one.
static func get_positions(item_id: int, cash: bool = false) -> Array[int]:
	if get_slot(item_id) != RING:
		return [get_position(item_id, cash)]
	var positions: Array[int] = []
	for slot: int in RING_SLOTS:
		positions.append(-(slot + (CASH_OFFSET if cash else 0)))
	return positions


## Where equipping [param item_id] puts it, given the tab's [param slots]: a ring takes the first empty ring slot
## (the first one when all four are taken), anything else its own position.
static func pick_position(item_id: int, cash: bool, slots: Dictionary) -> int:
	var positions: Array[int] = get_positions(item_id, cash)
	for position: int in positions:
		if not slots.has(position):
			return position
	return positions[0]


## The worn items equipping [param item_id] pushes out besides the one at its own position (positions in the
## Equip tab's [param slots]): a two-handed weapon the shield, a shield a two-handed weapon, an overall the bottom,
## a bottom an overall (items.md "Equipment" 5).
static func get_displaced(slots: Dictionary, item_id: int) -> Array[int]:
	var displaced: Array[int] = []
	if is_two_handed(item_id) and slots.has(-SHIELD):
		displaced.append(-SHIELD)
	elif get_slot(item_id) == SHIELD and slots.has(-WEAPON) and is_two_handed(int(slots[-WEAPON][0])):
		displaced.append(-WEAPON)
	elif is_overall(item_id) and slots.has(-BOTTOM):
		displaced.append(-BOTTOM)
	elif is_bottom(item_id) and slots.has(-TOP) and is_overall(int(slots[-TOP][0])):
		displaced.append(-TOP)
	return displaced


## The worn equipment's own stats in [param tabs] (tab → slot → entry) summed by key, leaving out the items at
## [param excluded] positions.
static func get_bonus(tabs: Dictionary, excluded: Array) -> Dictionary:
	var bonus: Dictionary = { }
	for tab: int in [ItemData.Tab.EQUIP, ItemData.Tab.DECO]:
		var slots: Dictionary = tabs.get(tab, { })
		for position: int in slots:
			if position >= 0 or position in excluded or slots[position].size() < 3:
				continue
			var stats: Dictionary = slots[position][2]
			for key: String in STAT_KEYS:
				bonus[key] = int(bonus.get(key, 0)) + int(stats.get(key, 0))
	return bonus


## A new instance's stats from [param info] (the item's "info"): its nonzero stats, each varied by [param random]
## when given (a drop, a craft) by up to ±(floor(stat / 10) + 1), at most ±[constant VARIANCE_CAP], never below 1;
## the crit rate ([constant FIXED_KEYS]) stays as it is. MeowDB's stat roll estimator (the user, 2026-10-29), which
## the reported live rolls fit (docs/research/meowdb-equip-rolls-2026-10-29.json: base-10 HP at ±2); its upgrade
## slots. [param best]: every stat at the top of its variance (the dev tools' item maker).
static func make_stats(info: Dictionary, random: RandomNumberGenerator = null, best: bool = false) -> Dictionary:
	var stats: Dictionary = { }
	for key: String in STAT_KEYS:
		var value: int = int(info.get(key, 0))
		if value > 0 and (random != null or best) and key not in FIXED_KEYS:
			@warning_ignore("integer_division")
			var reach: int = mini(value / VARIANCE_STEP + 1, VARIANCE_CAP)
			# A stat the item has never rolls away: at least 1 (the user, 2026-10-29, as in CW).
			value = maxi(value + (reach if best else random.randi_range(-reach, reach)), 1)
		if value != 0:
			stats[key] = value
	stats[UPGRADE_SLOTS] = int(info.get(UPGRADE_SLOTS, 0))
	stats[UPGRADES] = 0
	return stats
