## Palettes (decomp/spec/items.md 10 "Palettes"): the Mystery Palette 5782002 dyes a Deco-tab item with a random
## color the server picks ([method Dye.random]); the Premium Coloring Prism 5782000, the Premium Palette 5782003 and
## the Weapon Effect Prism 5782004 dye it with the color the player chose in the picker window, which the client
## sends ([method pick]); the Palette Cleanser 5782001 takes both dyes off. The item must be a cash equip, not a pet
## equip or a ring, without noPrism, bound (no longer exchangeable for Aurora Stamps), not time-limited, and for the
## dye palettes dyeable (colorvar 1); the Cleanser needs a dyed one. The palette is used up and the result carries
## the old and new dye.
class_name ServerPalettes
extends RefCounted


## Uses the palette in Cash slot [param palette_slot] on Deco slot [param deco_slot], rolling the color. The three
## palettes whose color the player picks go through [method pick] instead.
static func use(server: GameServer, session: ClientSession, palette_slot: int, deco_slot: int) -> void:
	var entry: Array = _target(session, palette_slot, deco_slot)
	var palette_id: int = get_palette_id(session, palette_slot)
	if entry.is_empty() or Palettes.picks_color(palette_id):
		_refuse(session)
		return
	var data: Dictionary = entry[2] if entry.size() > 2 and entry[2] is Dictionary else { }
	# The Mystery Palette writes the legacy unflagged form (mode 0), which leaves any effect dye alone; the
	# Cleanser takes both off.
	var pair: Dictionary = { Dye.DATA_KEY: { }, Dye.EFFECT_KEY: { } }
	if Palettes.dyes(palette_id):
		pair = Dye.apply_mode(0, Dye.random(), Dye.of(data), Dye.effect_of(data))
	_dye(server, session, palette_slot, deco_slot, entry, pair)


## The color picked in the picker window: [param dye] (the sliders' color) applied in [param mode], which says
## which of the item's two dyes it replaces and which is kept ([method Dye.apply_mode]). The clone sends the
## picked color and the mode where CW sends the two finished dwords; either way the server picks no color, only
## clamping what it is given.
static func pick(
	server: GameServer,
	session: ClientSession,
	palette_slot: int,
	deco_slot: int,
	mode: int,
	dye: Variant,
) -> void:
	var entry: Array = _target(session, palette_slot, deco_slot)
	var palette_id: int = get_palette_id(session, palette_slot)
	if entry.is_empty() or not Palettes.picks_color(palette_id) or not dye is Dictionary:
		_refuse(session)
		return
	var data: Dictionary = entry[2] if entry.size() > 2 and entry[2] is Dictionary else { }
	var picked: Dictionary = Dye.clamped(dye as Dictionary)
	var pair: Dictionary = Dye.apply_mode(mode, picked, Dye.of(data), Dye.effect_of(data))
	_dye(server, session, palette_slot, deco_slot, entry, pair)


## The palette item in Cash slot [param palette_slot] (0 for none).
static func get_palette_id(session: ClientSession, palette_slot: int) -> int:
	var cash: Dictionary = session.character.inventory.tabs[ItemData.Tab.CASH]
	return int((cash.get(palette_slot, [0]) as Array)[0])


## The Deco entry [param palette_slot]'s palette may be used on, or [] when the use is refused.
static func _target(session: ClientSession, palette_slot: int, deco_slot: int) -> Array:
	var palette_id: int = get_palette_id(session, palette_slot)
	var entry: Array = session.character.inventory.tabs[ItemData.Tab.DECO].get(deco_slot, [])
	if (
		session.in_cash_shop or palette_slot < 1 or deco_slot < 1 or not Palettes.is_palette(palette_id)
		or not Palettes.get_refusal(palette_id, entry).is_empty()
	):
		return []
	return entry


static func _refuse(session: ClientSession) -> void:
	session.send_to_client(CashShopPackets.cash_shop_event(CashShopRules.Event.PALETTE_FAILED, { }))
	GameServer.unlock(session)


## Writes [param pair] (the new item and effect dyes) onto [param entry], uses the palette up and tells the client.
static func _dye(
	server: GameServer,
	session: ClientSession,
	palette_slot: int,
	deco_slot: int,
	entry: Array,
	pair: Dictionary,
) -> void:
	# Read before the palette is used up, which empties its slot.
	var palette_id: int = get_palette_id(session, palette_slot)
	if entry.size() < 3:
		entry.append({ })
	var data: Dictionary = entry[2]
	var old_dye: Dictionary = Dye.of(data).duplicate()
	var old_effect: Dictionary = Dye.effect_of(data).duplicate()
	_store(data, Dye.DATA_KEY, pair.get(Dye.DATA_KEY, { }))
	_store(data, Dye.EFFECT_KEY, pair.get(Dye.EFFECT_KEY, { }))
	GameServer.consume(session, ItemData.Tab.CASH, palette_slot)
	server.save_character(session)
	session.send_to_client(InventoryPackets.inventory_operation(ItemData.Tab.DECO, { deco_slot: entry }, true))
	session.send_to_client(
		CashShopPackets.cash_shop_event(
			CashShopRules.Event.PALETTE_RESULT,
			{
				"item_id": int(entry[0]),
				"slot": deco_slot,
				"palette_id": palette_id,
				"old": old_dye,
				"new": Dye.of(data),
				"old_effect": old_effect,
				"new_effect": Dye.effect_of(data),
			},
		)
	)


static func _store(data: Dictionary, key: String, dye: Dictionary) -> void:
	if Dye.is_dyed(dye):
		data[key] = dye
	else:
		data.erase(key)
