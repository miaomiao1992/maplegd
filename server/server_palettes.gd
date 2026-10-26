## Palettes (decomp/spec/items.md 10 "Palettes"): the Mystery Palette 5782002 dyes a Deco-tab item with a random
## color the server picks ([method Dye.random]); the Palette Cleanser 5782001 takes a dye off. The item must be a cash
## equip, not a pet equip or a ring, without noPrism, bound (no longer exchangeable for Aurora Stamps), not
## time-limited, and for the Mystery Palette dyeable (colorvar 1); the Cleanser needs a dyed one. The palette is used
## up and the result carries the old and new dye.
class_name ServerPalettes
extends RefCounted

## Aliases of [Palettes] kept for the tests and files being edited elsewhere.
const MYSTERY_PALETTE: int = Palettes.MYSTERY_PALETTE
const PALETTE_CLEANSER: int = Palettes.PALETTE_CLEANSER
const NOT_LABEL: String = Palettes.NOT_LABEL
const NOT_DYED: String = Palettes.NOT_DYED


## Uses the palette in Cash slot [param palette_slot] on Deco slot [param deco_slot].
static func use(server: GameServer, session: ClientSession, palette_slot: int, deco_slot: int) -> void:
	var inventory: Inventory = session.character.inventory
	var cash: Dictionary = inventory.tabs[ItemData.Tab.CASH]
	var palette_id: int = int((cash.get(palette_slot, [0]) as Array)[0])
	var entry: Array = inventory.tabs[ItemData.Tab.DECO].get(deco_slot, [])
	if (
		session.in_cash_shop or palette_slot < 1 or deco_slot < 1 or not Palettes.is_palette(palette_id)
		or not Palettes.get_refusal(palette_id, entry).is_empty()
	):
		session.send_to_client(Packet.cash_shop_event(CashShopRules.Event.PALETTE_FAILED, { }))
		GameServer.unlock(session)
		return
	if entry.size() < 3:
		entry.append({ })
	var data: Dictionary = entry[2]
	var old_dye: Dictionary = Dye.of(data).duplicate()
	var new_dye: Dictionary = Dye.random() if palette_id == Palettes.MYSTERY_PALETTE else { }
	if new_dye.is_empty():
		data.erase(Dye.DATA_KEY)
	else:
		data[Dye.DATA_KEY] = new_dye
	GameServer.consume(session, ItemData.Tab.CASH, palette_slot)
	server.save_character(session)
	session.send_to_client(Packet.inventory_operation(ItemData.Tab.DECO, { deco_slot: entry }, true))
	session.send_to_client(
		Packet.cash_shop_event(
			CashShopRules.Event.PALETTE_RESULT,
			{ "item_id": int(entry[0]), "slot": deco_slot, "palette_id": palette_id, "old": old_dye, "new": new_dye },
		)
	)


## Forwards to [Palettes] for the tests and files being edited elsewhere.
static func get_refusal(palette_id: int, entry: Array) -> String:
	return Palettes.get_refusal(palette_id, entry)
