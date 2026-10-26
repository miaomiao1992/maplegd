## Aurora Stamps (decomp/spec/items.md 7, 10 "Aurora Stamps"; Nexon's Aurora Stamp Shop Season 1): a crate item not
## yet worn (its data's [constant ServerCrates.EXCHANGEABLE_KEY]) is traded for one stamp 2430044 by right-clicking it
## in the Deco tab (the client asks first); equipping it ends that. Double-clicking the stamps opens the stamp shop
## (a server script, [AuroraStampShopScript]); its exchange coupons 2430045 / 2430046 are script items that give a
## Mystery Palette / Palette Cleanser with 30 days. The result of each is a plain inventory change.
class_name ServerAurora
extends RefCounted

## Aliases of [Aurora] kept for the tests and files being edited elsewhere.
const STAMP: int = Aurora.STAMP
const PALETTE_COUPON: int = Aurora.PALETTE_COUPON
const CLEANSER_COUPON: int = Aurora.CLEANSER_COUPON

const MYSTERY_PALETTE: int = 5782002
const PALETTE_CLEANSER: int = 5782001
## The coupons' palettes last this long (Nexon: "resulting item has a 30-day duration").
const COUPON_ITEM_DAYS: int = 30
## Stamps per exchanged item (Nexon: one per item).
const STAMPS_PER_ITEM: int = 1


## Trades the item in Deco slot [param slot] for a stamp: a cash item still exchangeable, with a free Use slot (CW
## asks for one even when stamps are stacked). Anything else changes nothing.
static func exchange(server: GameServer, session: ClientSession, slot: int) -> void:
	var inventory: Inventory = session.character.inventory
	var deco: Dictionary = inventory.tabs[ItemData.Tab.DECO]
	var entry: Array = deco.get(slot, [])
	var item: ItemData = Assets.item(int(entry[0])) if not entry.is_empty() else null
	if (
		slot < 1 or item == null or int(item.info.get("cash", 0)) == 0
		or not Aurora.is_exchangeable(entry) or inventory.get_free_slot(ItemData.Tab.USE) == 0
	):
		GameServer.unlock(session)
		return
	var stamp: ItemData = Assets.item(Aurora.STAMP)
	var added: Dictionary = inventory.add(
		Aurora.STAMP,
		STAMPS_PER_ITEM,
		stamp.get_slot_max() if stamp != null else ItemData.DEFAULT_SLOT_MAX,
	)
	if added.is_empty():
		GameServer.unlock(session)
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
		Aurora.STAMP:
			ServerNpcs.run_script(server, session, AuroraStampShopScript.new(), AuroraStampShopScript.NPC)
		Aurora.PALETTE_COUPON, Aurora.CLEANSER_COUPON:
			var palette: int = MYSTERY_PALETTE if item_id == Aurora.PALETTE_COUPON else PALETTE_CLEANSER
			var cash_slot: int = give_expiring(session, palette, 1, COUPON_ITEM_DAYS)
			if cash_slot == 0:
				session.send_to_client(Packet.notice_line(AuroraStampShopScript.CASH_FULL))
				GameServer.unlock(session)
				return
			GameServer.consume(session, ItemData.Tab.USE, slot)
			server.save_character(session)
		_:
			GameServer.unlock(session)


## Puts [param count] of [param item_id] lasting [param days] in the first free slot of its tab as one stack (its
## end in the data, as the Cash Shop's items carry it) and sends the change. Returns the slot, 0 when the tab is full.
static func give_expiring(session: ClientSession, item_id: int, count: int, days: int) -> int:
	var tab: int = ItemData.get_tab(item_id)
	var inventory: Inventory = session.character.inventory
	var slot: int = inventory.get_free_slot(tab)
	if slot == 0:
		return 0
	var now: int = int(Time.get_unix_time_from_system() * 1000.0)
	inventory.tabs[tab][slot] = [item_id, count, { CashShopRules.EXPIRE_KEY: now + days * ServerCashShop.DAY_MS }]
	session.send_to_client(Packet.inventory_operation(tab, { slot: inventory.tabs[tab][slot] }))
	return slot


## Forwards to [Aurora] for the tests and files being edited elsewhere.
static func is_exchangeable(entry: Array) -> bool:
	return Aurora.is_exchangeable(entry)
