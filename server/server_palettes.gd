## Palettes (decomp/spec/items.md 10 "Palettes"): the Mystery Palette 5782002 dyes a Deco-tab item with a random
## color the server picks ([method Dye.random]); the Palette Cleanser 5782001 takes a dye off. The item must be a cash
## equip, not a pet equip or a ring, without noPrism, bound (no longer exchangeable for Aurora Stamps), not
## time-limited, and for the Mystery Palette dyeable (colorvar 1); the Cleanser needs a dyed one. The palette is used
## up and the result carries the old and new dye.
class_name ServerPalettes
extends RefCounted

const MYSTERY_PALETTE: int = 5782002
const PALETTE_CLEANSER: int = 5782001
const RING_FAMILY: int = 111
## SP 6187 / 6181: the refusals.
const NOT_LABEL: String = "The Mystery Palette can only be used on untradable Label items."
const NOT_DYED: String = "The Palette Cleanser can be used only on items that have had their colors change with a Palette."


static func is_palette(item_id: int) -> bool:
	return item_id == MYSTERY_PALETTE or item_id == PALETTE_CLEANSER


## Why [param palette_id] can't be used on the Deco entry [param entry] ("" when it can).
static func get_refusal(palette_id: int, entry: Array) -> String:
	var refusal: String = NOT_LABEL if palette_id == MYSTERY_PALETTE else NOT_DYED
	if entry.is_empty():
		return refusal
	var item_id: int = int(entry[0])
	var item: ItemData = Assets.item(item_id)
	var data: Dictionary = entry[2] if entry.size() > 2 and entry[2] is Dictionary else { }
	if (
		item == null or item_id < 1000000 or item_id >= 2000000 or int(item.info.get("cash", 0)) == 0
		or EquipSlots.get_slot(item_id) == EquipSlots.PET_EQUIP or EquipSlots.get_family(item_id) == RING_FAMILY
		or int(item.info.get("noPrism", 0)) != 0 or int(item.info.get("noTradeLimitCash", 0)) != 0
		or bool(data.get(ServerCrates.EXCHANGEABLE_KEY, false)) or int(data.get(ServerCashShop.EXPIRE_KEY, 0)) > 0
	):
		return refusal
	if palette_id == MYSTERY_PALETTE and int(item.info.get("colorvar", 0)) != 1:
		return refusal
	if palette_id == PALETTE_CLEANSER and Dye.of(data).is_empty():
		return refusal
	return ""


## Uses the palette in Cash slot [param palette_slot] on Deco slot [param deco_slot].
static func use(server: GameServer, session: ClientSession, palette_slot: int, deco_slot: int) -> void:
	var inventory: Inventory = session.character.inventory
	var cash: Dictionary = inventory.tabs[ItemData.Tab.CASH]
	var palette_id: int = int((cash.get(palette_slot, [0]) as Array)[0])
	var entry: Array = inventory.tabs[ItemData.Tab.DECO].get(deco_slot, [])
	if (
		session.in_cash_shop or palette_slot < 1 or deco_slot < 1
		or not is_palette(palette_id) or not get_refusal(palette_id, entry).is_empty()
	):
		session.send_to_client(Packet.cash_shop_event(ServerCashShop.Event.PALETTE_FAILED, { }))
		session.send_to_client(Packet.stat_changed({ }, true))
		return
	if entry.size() < 3:
		entry.append({ })
	var data: Dictionary = entry[2]
	var old_dye: Dictionary = Dye.of(data).duplicate()
	var new_dye: Dictionary = Dye.random() if palette_id == MYSTERY_PALETTE else { }
	if new_dye.is_empty():
		data.erase(Dye.DATA_KEY)
	else:
		data[Dye.DATA_KEY] = new_dye
	inventory.take(ItemData.Tab.CASH, palette_slot, 1)
	server.save_character(session)
	session.send_to_client(
		Packet.inventory_operation(ItemData.Tab.CASH, { palette_slot: cash.get(palette_slot, [palette_id, 0]) })
	)
	session.send_to_client(Packet.inventory_operation(ItemData.Tab.DECO, { deco_slot: entry }, true))
	session.send_to_client(
		Packet.cash_shop_event(
			ServerCashShop.Event.PALETTE_RESULT,
			{ "item_id": int(entry[0]), "slot": deco_slot, "palette_id": palette_id, "old": old_dye, "new": new_dye },
		)
	)
