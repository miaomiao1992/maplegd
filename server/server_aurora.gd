## Aurora Stamps (decomp/spec/items.md 7, 10 "Aurora Stamps"; Nexon's Aurora Stamp Shop Season 1): a crate item not
## yet worn (its data's [constant ServerCrates.EXCHANGEABLE_KEY]) is traded for one stamp 2430044 by right-clicking it
## in the Deco tab (the client asks first); equipping it ends that. Double-clicking the stamps opens the stamp shop
## (a server script, [AuroraStampShopScript]); its exchange coupons 2430045 / 2430046 are script items that give a
## Mystery Palette / Palette Cleanser with 30 days. The result of each is a plain inventory change.
class_name ServerAurora
extends RefCounted

const STAMP: int = 2430044
const PALETTE_COUPON: int = 2430045
const CLEANSER_COUPON: int = 2430046
const MYSTERY_PALETTE: int = 5782002
const PALETTE_CLEANSER: int = 5782001
## The coupons' palettes last this long (Nexon: "resulting item has a 30-day duration").
const COUPON_ITEM_DAYS: int = 30
## Stamps per exchanged item (Nexon: one per item).
const STAMPS_PER_ITEM: int = 1


## Whether [param entry] (an inventory entry) can still be traded for a stamp.
static func is_exchangeable(entry: Array) -> bool:
	return entry.size() > 2 and bool((entry[2] as Dictionary).get(ServerCrates.EXCHANGEABLE_KEY, false))


## Trades the item in Deco slot [param slot] for a stamp: a cash item still exchangeable, with a free Use slot (CW
## asks for one even when stamps are stacked). Anything else changes nothing.
static func exchange(server: GameServer, session: ClientSession, slot: int) -> void:
	var inventory: Inventory = session.character.inventory
	var deco: Dictionary = inventory.tabs[ItemData.Tab.DECO]
	var entry: Array = deco.get(slot, [])
	var item: ItemData = Assets.item(int(entry[0])) if not entry.is_empty() else null
	if (
		slot < 1 or item == null or int(item.info.get("cash", 0)) == 0
		or not is_exchangeable(entry) or inventory.get_free_slot(ItemData.Tab.USE) == 0
	):
		session.send_to_client(Packet.stat_changed({ }, true))
		return
	var stamp: ItemData = Assets.item(STAMP)
	var added: Dictionary = inventory.add(
		STAMP,
		STAMPS_PER_ITEM,
		stamp.get_slot_max() if stamp != null else ItemData.DEFAULT_SLOT_MAX,
	)
	if added.is_empty():
		session.send_to_client(Packet.stat_changed({ }, true))
		return
	deco.erase(slot)
	server.save_character(session)
	session.send_to_client(Packet.inventory_operation(ItemData.Tab.DECO, { slot: [int(entry[0]), 0] }))
	session.send_to_client(Packet.inventory_operation(ItemData.Tab.USE, added, true))


## The script item in Use slot [param slot]: the stamps open the shop, a coupon gives its palette.
static func use(server: GameServer, session: ClientSession, slot: int) -> void:
	var inventory: Inventory = session.character.inventory
	var entry: Array = inventory.tabs[ItemData.Tab.USE].get(slot, [])
	var item_id: int = int(entry[0]) if not entry.is_empty() else 0
	match item_id:
		STAMP:
			ServerNpcs.run_script(server, session, AuroraStampShopScript.new(), AuroraStampShopScript.NPC)
		PALETTE_COUPON, CLEANSER_COUPON:
			var palette: int = MYSTERY_PALETTE if item_id == PALETTE_COUPON else PALETTE_CLEANSER
			var cash_slot: int = give_expiring(session, palette, 1, COUPON_ITEM_DAYS)
			if cash_slot == 0:
				session.send_to_client(Packet.notice_line(AuroraStampShopScript.CASH_FULL))
				session.send_to_client(Packet.stat_changed({ }, true))
				return
			inventory.take(ItemData.Tab.USE, slot, 1)
			session.send_to_client(
				Packet.inventory_operation(
					ItemData.Tab.USE,
					{ slot: inventory.tabs[ItemData.Tab.USE].get(slot, [item_id, 0]) },
				)
			)
			server.save_character(session)
		_:
			session.send_to_client(Packet.stat_changed({ }, true))


## Puts [param count] of [param item_id] lasting [param days] in the first free slot of its tab as one stack (its
## end in the data, as the Cash Shop's items carry it) and sends the change. Returns the slot, 0 when the tab is full.
static func give_expiring(session: ClientSession, item_id: int, count: int, days: int) -> int:
	var tab: int = ItemData.get_tab(item_id)
	var inventory: Inventory = session.character.inventory
	var slot: int = inventory.get_free_slot(tab)
	if slot == 0:
		return 0
	var now: int = int(Time.get_unix_time_from_system() * 1000.0)
	inventory.tabs[tab][slot] = [item_id, count, { ServerCashShop.EXPIRE_KEY: now + days * ServerCashShop.DAY_MS }]
	session.send_to_client(Packet.inventory_operation(tab, { slot: inventory.tabs[tab][slot] }))
	return slot
