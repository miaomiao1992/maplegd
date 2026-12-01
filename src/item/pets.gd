## Pets' shared rules and wire codes (decomp/spec/pets.md): the actions and events of [constant Packet.PET] /
## [constant Packet.PET_EVENT], the hidden reasons and reaction kinds, which items are pets and pet food, the pet
## items (Premium Pet Food, the Name Tag, Water of Life), the skill flags and the items that add them, a pet's
## life and name rules, and where the pet's equip is worn. The pets themselves live on the server ([ServerPets]).
class_name Pets
extends RefCounted

## Client → server actions ([constant Packet.PET]).
enum Action {
	SUMMON = 0,
	MOVE = 1,
	COMMAND = 2,
	FEED = 3,
	PICKUP = 4,
	POUCH = 5,
	POTION = 6,
	NAME = 7,
	SKILL = 8,
	REVIVE = 9,
}

## Server → client events ([constant Packet.PET_EVENT]).
enum Event {
	SHOWN = 0,
	HIDDEN = 1,
	MOVED = 2,
	REACTION = 3,
	LEVEL_UP = 4,
	CLOSENESS = 5,
	POUCH = 6,
	NAME = 7,
	EQUIP = 8,
	NO_FOOD_PET = 9,
	SKILL_ADDED = 10,
	NO_SKILL_PET = 11,
	BAD_NAME = 12,
}

## Hidden reasons (pets.md "Summoning" 4).
enum Hidden {
	SILENT = 0,
	HUNGER = 1,
	DOLL = 2,
	MAP = 3,
	FOLLOWING = 4,
	REMOVED = 5,
}

## Reaction kinds (pets.md "Speech and actions" 3).
enum Reaction {
	COMMAND = 0,
	FOOD = 1,
}
const FIRST_PET: int = 5000000
const LAST_PET: int = 5000099
const FOOD_FIRST: int = 2120000
const FOOD_LAST: int = 2129999
## Premium Pet Food (cash; its spec: +100 fullness, +100 closeness; pets.md 2a0): the first pet, no pet list.
const PREMIUM_FOOD: int = 5249000
const MAX_NAME_LENGTH: int = 12
## A full pet's fullness.
const MAX_FULLNESS: int = 100
## The pet skill flags (pets.md "The pet skill flags").
const SKILL_PICKUP_ITEM: int = 0x1
const SKILL_LONG_RANGE: int = 0x2
const SKILL_DROP_SWEEP: int = 0x4
const SKILL_CONSUME_HP: int = 0x20
const SKILL_CONSUME_MP: int = 0x40
## The Pet Name Tag and Water of Life (pets.md "Commands and food" 2c, "Summoning" 5).
const NAME_TAG: int = 5170000
const WATER_OF_LIFE: int = 5180000
const SKILL_IGNORE_ITEM: int = 0x8
const SKILL_PICKUP_ALL: int = 0x10
const SKILL_AUTO_BUFF: int = 0x80
const SKILL_SMART: int = 0x100
const SKILL_GIANT: int = 0x200
const SKILL_SHOP: int = 0x400
## The skill names, by flag, in bit order (pets.md "The pet tooltip" 5; SP 2499-2509).
const SKILL_NAMES: Dictionary[int, String] = {
	SKILL_PICKUP_ITEM: "Item Pouch",
	SKILL_LONG_RANGE: "Expanded Auto Move",
	SKILL_DROP_SWEEP: "Auto Move",
	SKILL_IGNORE_ITEM: "Ignore Item",
	SKILL_PICKUP_ALL: "Compulsory Meso Magnet & Item Pouch",
	SKILL_CONSUME_HP: "Auto HP Potion Pouch",
	SKILL_CONSUME_MP: "Auto MP Potion Pouch",
	SKILL_AUTO_BUFF: "Auto Buff",
	SKILL_SMART: "Auto Feed and Movement Skill",
	SKILL_GIANT: "Fatten Up",
	SKILL_SHOP: "Pet Shop Skill",
}
## The order of the tooltip's learned / unregistered lines (pets.md "The pet tooltip" 5b).
const SKILL_LINE_ORDER: Array[int] = [
	SKILL_PICKUP_ITEM,
	SKILL_CONSUME_HP,
	SKILL_LONG_RANGE,
	SKILL_DROP_SWEEP,
	SKILL_CONSUME_MP,
	SKILL_IGNORE_ITEM,
	SKILL_AUTO_BUFF,
	SKILL_SMART,
	SKILL_GIANT,
	SKILL_SHOP,
]
## A pet template's info key → the default skill flag it gives (pets.md "The pet skill flags").
const TEMPLATE_SKILL_KEYS: Dictionary[String, int] = {
	"pickupItem": SKILL_PICKUP_ITEM,
	"longRange": SKILL_LONG_RANGE,
	"sweepForDrop": SKILL_DROP_SWEEP,
	"dropSweep": SKILL_DROP_SWEEP,
	"ignorePickup": SKILL_IGNORE_ITEM,
	"pickupAll": SKILL_PICKUP_ALL,
	"consumeHP": SKILL_CONSUME_HP,
	"consumeMP": SKILL_CONSUME_MP,
	"autoBuff": SKILL_AUTO_BUFF,
	"smartPet": SKILL_SMART,
	"giantPet": SKILL_GIANT,
	"shop": SKILL_SHOP,
}
## A skill item's info key → the flag it adds.
const SKILL_KEYS: Dictionary[String, int] = {
	"pickupItem": SKILL_PICKUP_ITEM,
	"longRange": SKILL_LONG_RANGE,
	"dropSweep": SKILL_DROP_SWEEP,
	"consumeHP": SKILL_CONSUME_HP,
	"consumeMP": SKILL_CONSUME_MP,
}


static func is_pet(item_id: int) -> bool:
	return item_id >= FIRST_PET and item_id <= LAST_PET


static func is_food(item_id: int) -> bool:
	return (item_id >= FOOD_FIRST and item_id <= FOOD_LAST) or item_id == PREMIUM_FOOD


## Whether the pet record [param pet] is a doll (its life ran out) at [param now_unix_ms].
static func is_dead(pet: Dictionary, now_unix_ms: int = -1) -> bool:
	if now_unix_ms < 0:
		now_unix_ms = int(Time.get_unix_time_from_system() * 1000.0)
	var expire: int = int(pet.get("expire", 0))
	return expire > 0 and now_unix_ms >= expire


## The pet-wear slot's position in the Deco tab (pets.md 2a; items.md: cash slot 14).
static func get_equip_position() -> int:
	return EquipSlots.CASH_OFFSET + EquipSlots.PET_EQUIP


## Whether [param pet_name] can name a pet (SP 1120: one space at most).
static func is_valid_name(pet_name: String) -> bool:
	return (
		not pet_name.is_empty() and pet_name.length() <= MAX_NAME_LENGTH
		and TextFilter.is_all_typable(pet_name) and pet_name.count(" ") <= 1
	)


## The default skill flags of pet template [param data] (its info keys, [constant TEMPLATE_SKILL_KEYS]).
static func get_template_skills(data: PetData) -> int:
	var flags: int = 0
	if data == null:
		return flags
	for key: String in TEMPLATE_SKILL_KEYS:
		if int(data.info.get(key, 0)) != 0:
			flags |= TEMPLATE_SKILL_KEYS[key]
	return flags


## Whether pet record [param pet] of pet item [param pet_item_id] can take skill [param flag] (pets.md "Commands
## and food" 2b): it lacks the skill, its template has no noScroll, it isn't a doll, and the result keeps Auto Move
## only with Item Pouch and Expanded Auto Move only with Auto Move.
static func can_take_skill(pet_item_id: int, pet: Dictionary, flag: int) -> bool:
	var data: PetData = Assets.pet(pet_item_id)
	var skill: int = int(pet.get("skill", 0))
	if flag == 0 or skill & flag != 0 or is_dead(pet):
		return false
	if data != null and int(data.info.get("noScroll", 0)) != 0:
		return false
	var after: int = skill | flag
	if after & SKILL_DROP_SWEEP != 0 and after & SKILL_PICKUP_ITEM == 0:
		return false
	return after & SKILL_LONG_RANGE == 0 or after & SKILL_DROP_SWEEP != 0


## The Cash-tab slots of the pets in [param cash_slots] (slot → [item id, count, record]) that can take skill
## [param flag], in slot order.
static func get_skill_candidates(cash_slots: Dictionary, flag: int) -> Array[int]:
	var slots: Array[int] = []
	for slot: Variant in cash_slots:
		var entry: Array = cash_slots[slot]
		if (
			int(slot) > 0 and entry.size() > 2 and is_pet(int(entry[0]))
			and can_take_skill(int(entry[0]), entry[2], flag)
		):
			slots.append(int(slot))
	slots.sort()
	return slots


## The pet skill flag a skill item adds (its info key, [constant SKILL_KEYS]); 0 for other items.
static func get_skill_flag(item: ItemData) -> int:
	if item == null:
		return 0
	for key: String in SKILL_KEYS:
		if int(item.info.get(key, 0)) != 0:
			return SKILL_KEYS[key]
	return 0
