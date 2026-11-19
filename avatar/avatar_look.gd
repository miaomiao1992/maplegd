## A character's look as the client and the server share it: [code][category, item id][/code] pairs, the body and
## head first (characters.md), and the worn rings' styles (decomp/spec/social.md "Balloon styles"). A look sent to
## other clients may end with the character's Effects Settings ([method EffectOptions.put_in_look]; avatar.md 33a).
class_name AvatarLook
extends RefCounted

## The body and head ids of skin 0 (each skin adds its number; characters.md).
const BODY_ID: int = 2000
const HEAD_ID: int = 12000
## The ring slots, in the order their styles are read.
const RING_SLOTS: Array[int] = EquipSlots.RING_SLOTS
## The face and hair a look without them wears (a new character's defaults).
const DEFAULT_FACE: int = 20000
const DEFAULT_HAIR: int = 30000


## The look of [param appearance] ({"skin", "face", "hair"}) wearing what inventory tabs [param tabs] have
## equipped ([method get_base_parts] + [method get_worn_parts]): what the select screen, the player and the others
## in the map draw.
static func build(appearance: Dictionary, tabs: Dictionary) -> Array:
	return get_base_parts(appearance) + get_worn_parts(tabs)


## The body, head, face and hair of [param appearance] ({"skin", "face", "hair"}); the face and hair default to
## [constant DEFAULT_FACE] and [constant DEFAULT_HAIR].
static func get_base_parts(appearance: Dictionary) -> Array:
	var skin: int = int(appearance.get("skin", 0))
	return [
		["", BODY_ID + skin],
		["", HEAD_ID + skin],
		["Face", int(appearance.get("face", DEFAULT_FACE))],
		["Hair", int(appearance.get("hair", DEFAULT_HAIR))],
	]


## The worn items of inventory tabs [param tabs] (the negative Equip / Deco positions) as look entries
## ([method EquipSlots.look_entry]): a cash item hides the normal one of its slot, and the pet's equip is left out
## (it's drawn on the pet). The weapon under a cash weapon stays, ahead of it: the cash weapon is drawn by the
## weapon's type ([CashWeaponSkin]) and the weapon keeps its stance, attacks and afterimage.
static func get_worn_parts(tabs: Dictionary) -> Array:
	var parts: Array = []
	var covers: Dictionary = tabs.get(ItemData.Tab.DECO, { })
	for tab: int in [ItemData.Tab.EQUIP, ItemData.Tab.DECO]:
		var slots: Dictionary = tabs.get(tab, { })
		for slot: Variant in slots:
			if int(slot) >= 0:
				continue
			if (
				tab == ItemData.Tab.EQUIP and int(slot) != -EquipSlots.WEAPON
				and covers.has(int(slot) - EquipSlots.CASH_OFFSET)
			):
				continue
			var item_id: int = int((slots[slot] as Array)[0])
			if EquipSlots.get_slot(item_id) == EquipSlots.PET_EQUIP:
				continue
			parts.append(EquipSlots.look_entry(slots[slot]))
	return parts


## The worn rings' [param key] ("chatBalloon", "nameTag"; decomp/spec/social.md "Balloon styles") over inventory
## tabs [param tabs]: over ring slots 12, 13, 15 and 16, each slot's shown ring (its cash one first), the last that
## has the key wins; 0 for none.
static func get_ring_value(tabs: Dictionary, key: String) -> int:
	var found: int = 0
	for slot: int in RING_SLOTS:
		for place: Array in [[ItemData.Tab.DECO, -(EquipSlots.CASH_OFFSET + slot)], [ItemData.Tab.EQUIP, -slot]]:
			var slots: Dictionary = tabs.get(place[0], { })
			if not slots.has(place[1]):
				continue
			var item: ItemData = Assets.item(int(slots[place[1]][0]))
			if item != null and item.info.has(key):
				found = int(item.info[key])
			break
	return found
