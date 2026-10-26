## A character's look as the client and the server share it: [code][category, item id][/code] pairs, the body and
## head first (characters.md), and the worn rings' styles (decomp/spec/social.md "Balloon styles").
class_name AvatarLook
extends RefCounted

## The body and head ids of skin 0 (each skin adds its number; characters.md).
const BODY_ID: int = 2000
const HEAD_ID: int = 12000
## The ring slots, in the order their styles are read.
const RING_SLOTS: Array[int] = [12, 13, 15, 16]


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
