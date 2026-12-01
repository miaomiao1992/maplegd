## A channel's player shops (social.md "Player shops and hired merchants" 1-12; hired merchants aren't live in CW): a
## character with a Store Permit opens a shop on a map that allows it ("personalShop"), titles it, registers items
## while setting up (each listing: bundles × items per bundle at a price per bundle; the items leave the inventory),
## then opens it. Up to 3 visitors browse and buy whole bundles; the owner gets the price minus the 3% fee and a sold
## log. The owner can ban visitors and chat with them; closing (or leaving the map) gives unsold items back, and what
## doesn't fit goes to the Mailbox.
class_name ServerPlayerShops
extends RefCounted


class Shop:
	var id: int = 0
	var title: String = ""
	var permit_id: int = 0
	var max_listings: int = 12
	var state: int = PlayerShops.SETUP
	var field: ServerField
	## Seat 0 the owner, 1-3 visitors (null for empty).
	var seats: Array[ClientSession] = []
	## {"item": [item id, count, stats?] (count per bundle), "bundles", "price"}.
	var listings: Array[Dictionary] = []
	## {"buyer", "item_id", "quantity", "price"}.
	var sold: Array[Dictionary] = []
	var total_sales: int = 0
	var total_received: int = 0
	var banned: Array[String] = []


	func get_seat(session: ClientSession) -> int:
		return seats.find(session)


const SEATS: int = 4
const TITLE_LIMIT: int = 50
const TEXT_LIMIT: int = 70
const FEE_PERCENT: int = 3
const LEFTOVER_SENDER: String = "Fredrick"
const LEFTOVER_TITLE: String = "Unsold Store Items"
const LEFTOVER_BODY: String = "These items were left in your store when it closed."

var _server: GameServer
var _shops: Dictionary[int, Shop] = { }
var _shop_of: Dictionary[int, Shop] = { }
var _next_id: int = 1


func _init(server: GameServer) -> void:
	_server = server


func is_in_shop(session: ClientSession) -> bool:
	return session.character != null and _shop_of.has(session.character.id)


## The fee on a sale of [param amount] mesos.
static func get_fee(amount: int) -> int:
	@warning_ignore("integer_division")
	return amount * FEE_PERCENT / 100


## A request from [param session] ([constant Packet.PLAYER_SHOP]).
func handle(session: ClientSession, message: Dictionary) -> void:
	match int(message.get("action", -1)):
		PlayerShopPackets.CREATE:
			_create(session, message)
		PlayerShopPackets.ENTER:
			_enter(session, int(message.get("shop_id", 0)))
		PlayerShopPackets.LEAVE:
			leave(session)
		_:
			var shop: Shop = _shop_of.get(session.character.id)
			if shop != null:
				_handle_in_shop(shop, shop.get_seat(session), message)


## The balloons of the shops on [param session]'s map, for a character entering it.
func send_balloons(session: ClientSession) -> void:
	for shop: Shop in _shops.values():
		if shop.field == session.field:
			session.send_to_client(
				MiniRoomPackets.mini_room_balloon(shop.seats[0].character.id, _describe_balloon(shop))
			)


## [param session] leaves (also on leaving the map or the game): a visitor frees its seat; the owner closes the shop.
func leave(session: ClientSession) -> void:
	if session.character == null:
		return
	var shop: Shop = _shop_of.get(session.character.id)
	if shop == null:
		return
	var seat: int = shop.get_seat(session)
	if seat == 0:
		_close(shop)
		return
	_remove_visitor(shop, seat, PlayerShopPackets.LEFT)


## [param session]'s character was hit (social.md "Player shops" 10, leave reason 8; that a hit is what makes the
## server send it is inferred): an owner's shop closes, setting up or open, and a visitor is put out, each with
## [constant PlayerShopPackets.ATTACKED]. The visitors of a closed shop hear the ordinary close.
func on_hit(session: ClientSession) -> void:
	if session.character == null:
		return
	var shop: Shop = _shop_of.get(session.character.id)
	if shop == null:
		return
	var seat: int = shop.get_seat(session)
	if seat == 0:
		_close(shop, PlayerShopPackets.ATTACKED)
		return
	_remove_visitor(shop, seat, PlayerShopPackets.ATTACKED)


func _create(session: ClientSession, message: Dictionary) -> void:
	var character: ServerCharacter = session.character
	var slot: int = int(message.get("slot", 0))
	var held: Array = character.inventory.tabs.get(ItemData.Tab.CASH, { }).get(slot, [])
	var permit: int = int(held[0]) if not held.is_empty() else 0
	var title: String = TextFilter.keep_typable(str(message.get("title", ""))).strip_edges().left(TITLE_LIMIT)
	var info: MapInfoData = session.field.data.info if session.field != null else null
	if info == null or int(info.properties.get("personalShop", 0)) == 0:
		_refuse(session, PlayerShopPackets.NOT_HERE)
		return
	if (
		not PlayerShops.PERMIT_LISTINGS.has(permit) or title.is_empty() or character.stats.hp <= 0
		or is_in_shop(session) or _server.mini_rooms.is_in_room(session) or _server.trades.is_trading(session)
	):
		_refuse(session, PlayerShopPackets.UNABLE)
		return
	var shop := Shop.new()
	shop.id = _next_id
	_next_id += 1
	shop.title = title
	shop.permit_id = permit
	shop.max_listings = PlayerShops.PERMIT_LISTINGS[permit]
	shop.field = session.field
	shop.seats.resize(SEATS)
	shop.seats[0] = session
	_shops[shop.id] = shop
	_shop_of[character.id] = shop
	session.send_to_client(
		PlayerShopPackets.player_shop_event(PlayerShopPackets.EVENT_ENTERED, _describe_shop(shop, 0))
	)
	_send_balloon(shop)


func _enter(session: ClientSession, shop_id: int) -> void:
	var shop: Shop = _shops.get(shop_id)
	if is_in_shop(session) or _server.mini_rooms.is_in_room(session) or _server.trades.is_trading(session):
		_refuse(session, PlayerShopPackets.UNABLE)
		return
	if shop == null or shop.field != session.field or shop.state != PlayerShops.OPEN:
		_refuse(session, PlayerShopPackets.CLOSED)
		return
	if session.character.stats.character_name in shop.banned:
		_refuse(session, PlayerShopPackets.BANNED)
		return
	var seat: int = shop.seats.find(null)
	if seat < 0:
		_refuse(session, PlayerShopPackets.FULL)
		return
	shop.seats[seat] = session
	_shop_of[session.character.id] = shop
	session.send_to_client(
		PlayerShopPackets.player_shop_event(PlayerShopPackets.EVENT_ENTERED, _describe_shop(shop, seat))
	)
	_send_others(
		shop,
		seat,
		PlayerShopPackets.player_shop_event(
			PlayerShopPackets.EVENT_SEAT,
			{ "slot": seat, "user": _describe_user(shop, seat) },
		),
	)
	_send_balloon(shop)


func _handle_in_shop(shop: Shop, seat: int, message: Dictionary) -> void:
	var owner: bool = seat == 0
	match int(message.get("action", -1)):
		PlayerShopPackets.CHAT:
			var text: String = TextFilter.keep_typable(str(message.get("text", ""))).left(TEXT_LIMIT)
			if not text.is_empty():
				_send_all(
					shop,
					PlayerShopPackets.player_shop_event(
						PlayerShopPackets.EVENT_CHAT,
						{ "slot": seat, "name": shop.seats[seat].character.stats.character_name, "text": text },
					),
				)
		PlayerShopPackets.ADD:
			if owner:
				_add_listing(shop, message)
		PlayerShopPackets.TAKE_BACK:
			if owner and shop.state == PlayerShops.SETUP:
				_take_back(shop, int(message.get("index", -1)))
		PlayerShopPackets.OPEN:
			if owner and shop.state == PlayerShops.SETUP and not shop.listings.is_empty():
				shop.state = PlayerShops.OPEN
				_send_all(
					shop,
					PlayerShopPackets.player_shop_event(PlayerShopPackets.EVENT_STATE, { "state": PlayerShops.OPEN }),
				)
				_send_balloon(shop)
		PlayerShopPackets.CLOSE:
			if owner:
				_close(shop)
		PlayerShopPackets.BUY:
			if not owner:
				_buy(shop, seat, int(message.get("index", -1)), int(message.get("bundles", 0)))
		PlayerShopPackets.BAN:
			var target: int = int(message.get("slot", -1))
			if owner and target > 0 and target < SEATS and shop.seats[target] != null:
				shop.banned.append(shop.seats[target].character.stats.character_name)
				_remove_visitor(shop, target, PlayerShopPackets.BANNED)


## Registers a listing from an inventory slot: bundles × items per bundle (equipment and rechargeables 1 × the whole
## slot) at a price per bundle, within the permit's listings.
func _add_listing(shop: Shop, message: Dictionary) -> void:
	var session: ClientSession = shop.seats[0]
	var inventory: Inventory = session.character.inventory
	var tab: int = int(message.get("tab", 0))
	var slot: int = int(message.get("slot", 0))
	var held: Array = inventory.tabs.get(tab, { }).get(slot, [])
	var bundles: int = int(message.get("bundles", 0))
	var per_bundle: int = int(message.get("per_bundle", 1))
	var price: int = int(message.get("price", 0))
	if shop.state != PlayerShops.SETUP or shop.listings.size() >= shop.max_listings or slot <= 0 or held.is_empty():
		_send_result(session, PlayerShopPackets.RESULT_STATE)
		return
	var item: ItemData = Assets.item(int(held[0]))
	if item == null or not ServerTrades.is_tradable(item):
		_send_result(session, PlayerShopPackets.RESULT_CANT_TRADE)
		return
	if held.size() > 2 or ItemData.is_rechargeable(item.id):
		bundles = 1
		per_bundle = int(held[1])
	if (
		bundles <= 0 or per_bundle <= 0 or per_bundle > PlayerShops.MAX_PER_BUNDLE
		or bundles * per_bundle > int(held[1]) or price <= 0 or bundles * price > PlayerShops.MAX_TOTAL_PRICE
	):
		_send_result(session, PlayerShopPackets.RESULT_STATE)
		return
	var entry: Array = [item.id, per_bundle]
	if held.size() > 2:
		entry.append((held[2] as Dictionary).duplicate(true))
	GameServer.consume(session, tab, slot, bundles * per_bundle)
	shop.listings.append({ "item": entry, "bundles": bundles, "price": price })
	_send_listings(shop)


func _take_back(shop: Shop, index: int) -> void:
	if index < 0 or index >= shop.listings.size():
		return
	var listing: Dictionary = shop.listings[index]
	if _give(shop.seats[0], listing):
		shop.listings.remove_at(index)
		_send_listings(shop)
	else:
		_send_result(shop.seats[0], PlayerShopPackets.RESULT_FULL)


## A visitor buys [param bundles] of listing [param index]: it needs the mesos and the room; the owner gets the price
## minus the fee and a sold-log line.
func _buy(shop: Shop, seat: int, index: int, bundles: int) -> void:
	var buyer: ClientSession = shop.seats[seat]
	if shop.state != PlayerShops.OPEN or index < 0 or index >= shop.listings.size():
		_send_result(buyer, PlayerShopPackets.RESULT_STATE)
		return
	var listing: Dictionary = shop.listings[index]
	if bundles <= 0 or bundles > int(listing["bundles"]):
		_send_result(buyer, PlayerShopPackets.RESULT_SOLD_OUT)
		return
	var total: int = bundles * int(listing["price"])
	if buyer.character.stats.meso < total:
		_send_result(buyer, PlayerShopPackets.RESULT_NO_MESOS)
		return
	var owner: ClientSession = shop.seats[0]
	var received: int = total - get_fee(total)
	if owner.character.stats.meso + received > ServerCharacter.MESO_CAP:
		_send_result(buyer, PlayerShopPackets.RESULT_SELLER_CAP)
		return
	var item: Array = listing["item"]
	var data: ItemData = Assets.item(int(item[0]))
	if int(data.info.get("only", 0)) != 0 and buyer.character.inventory.has(data.id):
		_send_result(buyer, PlayerShopPackets.RESULT_FULL)
		return
	var bought: Dictionary = { "item": item, "bundles": bundles }
	if not _give(buyer, bought):
		_send_result(buyer, PlayerShopPackets.RESULT_FULL)
		return
	buyer.character.add_mesos(-total)
	buyer.send_to_client(CharacterPackets.stat_changed(buyer.character.get_stat_values(["meso"])))
	owner.character.add_mesos(received)
	owner.send_to_client(CharacterPackets.stat_changed(owner.character.get_stat_values(["meso"])))
	listing["bundles"] = int(listing["bundles"]) - bundles
	shop.total_sales += total
	shop.total_received += received
	shop.sold.append(
		{
			"buyer": buyer.character.stats.character_name,
			"item_id": int(item[0]),
			"quantity": bundles * int(item[1]),
			"price": total,
		}
	)
	_send_listings(shop)
	owner.send_to_client(PlayerShopPackets.player_shop_event(PlayerShopPackets.EVENT_SOLD, _describe_sold(shop)))
	_send_result(buyer, PlayerShopPackets.RESULT_BOUGHT)


## Gives [param listing]'s remaining bundles to [param session]; false (and nothing given) when they don't fit.
func _give(session: ClientSession, listing: Dictionary) -> bool:
	var item: Array = listing["item"]
	var data: ItemData = Assets.item(int(item[0]))
	if data == null:
		return false
	var stats: Dictionary = item[2] if item.size() > 2 else { }
	var count: int = int(listing["bundles"]) * int(item[1])
	if count <= 0:
		return true
	var changed: Dictionary = session.character.inventory.add(data.id, count, data.get_slot_max(), stats)
	if changed.is_empty():
		return false
	session.send_to_client(InventoryPackets.inventory_operation(ItemData.get_tab(data.id), changed))
	return true


func _remove_visitor(shop: Shop, seat: int, reason: int) -> void:
	var visitor: ClientSession = shop.seats[seat]
	shop.seats[seat] = null
	_shop_of.erase(visitor.character.id)
	visitor.send_to_client(PlayerShopPackets.player_shop_event(PlayerShopPackets.EVENT_CLOSED, { "reason": reason }))
	_send_all(
		shop,
		PlayerShopPackets.player_shop_event(
			PlayerShopPackets.EVENT_SEAT,
			{ "slot": seat, "user": { }, "name": visitor.character.stats.character_name },
		),
	)
	_send_balloon(shop)


## Closes the shop: visitors are sent out, the owner gets unsold items back (by Mailbox when they don't fit) and
## hears [param owner_reason].
func _close(shop: Shop, owner_reason: int = PlayerShopPackets.LEFT) -> void:
	_shops.erase(shop.id)
	var owner: ClientSession = shop.seats[0]
	for seat: int in range(1, SEATS):
		var visitor: ClientSession = shop.seats[seat]
		if visitor != null and visitor.character != null:
			_shop_of.erase(visitor.character.id)
			visitor.send_to_client(
				PlayerShopPackets.player_shop_event(
					PlayerShopPackets.EVENT_CLOSED,
					{ "reason": PlayerShopPackets.CLOSED_BY_OWNER },
				)
			)
	if owner != null and owner.character != null:
		_shop_of.erase(owner.character.id)
		for listing: Dictionary in shop.listings:
			if int(listing["bundles"]) > 0 and not _give(owner, listing):
				var item: Array = listing["item"]
				var contents: Dictionary = { "item_id": int(item[0]), "count": int(listing["bundles"]) * int(item[1]) }
				if item.size() > 2:
					contents["stats"] = (item[2] as Dictionary).duplicate(true)
				ServerMail.send(
					owner.character,
					ServerMail.make(Mail.TYPE_ITEM, LEFTOVER_SENDER, LEFTOVER_TITLE, LEFTOVER_BODY, contents),
					owner,
				)
		owner.send_to_client(
			PlayerShopPackets.player_shop_event(PlayerShopPackets.EVENT_CLOSED, { "reason": owner_reason })
		)
		if shop.field != null:
			shop.field.broadcast(MiniRoomPackets.mini_room_balloon(owner.character.id, { }))


func _refuse(session: ClientSession, reason: int) -> void:
	session.send_to_client(
		PlayerShopPackets.player_shop_event(PlayerShopPackets.EVENT_ENTER_FAILED, { "reason": reason })
	)


func _send_result(session: ClientSession, result: int) -> void:
	session.send_to_client(PlayerShopPackets.player_shop_event(PlayerShopPackets.EVENT_RESULT, { "result": result }))


func _send_all(shop: Shop, message: Dictionary) -> void:
	for session: ClientSession in shop.seats:
		if session != null:
			session.send_to_client(message)


func _send_others(shop: Shop, seat: int, message: Dictionary) -> void:
	for index: int in SEATS:
		if index != seat and shop.seats[index] != null:
			shop.seats[index].send_to_client(message)


func _send_listings(shop: Shop) -> void:
	_send_all(
		shop,
		PlayerShopPackets.player_shop_event(
			PlayerShopPackets.EVENT_LISTINGS,
			{ "listings": shop.listings.duplicate(true) },
		),
	)


func _send_balloon(shop: Shop) -> void:
	if shop.field != null:
		shop.field.broadcast(MiniRoomPackets.mini_room_balloon(shop.seats[0].character.id, _describe_balloon(shop)))


## The shop balloon: kind, shop id, title, permit, state (only an open shop can be entered), visitors.
func _describe_balloon(shop: Shop) -> Dictionary:
	var visitors: int = shop.seats.slice(1).filter(
		func(seat: ClientSession) -> bool:
			return seat != null,
	).size()
	return {
		"kind": MiniRoomPackets.PLAYER_SHOP,
		"room_id": shop.id,
		"title": shop.title,
		"permit": shop.permit_id,
		"open": shop.state == PlayerShops.OPEN,
		"users": visitors,
		"max": SEATS - 1,
	}


func _describe_user(shop: Shop, seat: int) -> Dictionary:
	var session: ClientSession = shop.seats[seat]
	if session == null:
		return { }
	return {
		"character_id": session.character.id,
		"name": session.character.stats.character_name,
		"look": session.character.get_look(),
	}


func _describe_sold(shop: Shop) -> Dictionary:
	return { "sold": shop.sold.duplicate(true), "total_sales": shop.total_sales, "total_received": shop.total_received }


## The shop for a new seat [param seat]: id, title, state, permit, max listings, seats, listings (and the sold log for
## the owner).
func _describe_shop(shop: Shop, seat: int) -> Dictionary:
	var users: Array = []
	for index: int in SEATS:
		users.append(_describe_user(shop, index))
	var described: Dictionary = {
		"shop_id": shop.id,
		"title": shop.title,
		"state": shop.state,
		"permit": shop.permit_id,
		"max_listings": shop.max_listings,
		"slot": seat,
		"users": users,
		"listings": shop.listings.duplicate(true),
	}
	if seat == 0:
		described.merge(_describe_sold(shop))
	return described
