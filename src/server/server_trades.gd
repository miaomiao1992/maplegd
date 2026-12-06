## A channel's trades (social.md "Trade" 1-8): an invite to someone in the same map, the room both see, items (taken
## from the inventory while offered) and mesos (taken too) on each side, the room's chat, and the swap once both
## pressed Trade. The swap is all-or-nothing: each side must have room for what it gets, may not get a second
## one-of-a-kind item, and stays under the meso cap; the receiver of mesos gets them minus the fee. Leaving the map,
## the game or the room cancels it and gives everything back.
class_name ServerTrades
extends RefCounted


## One trade between two characters (index 0 the inviter, 1 the invitee).
class Trade:
	var id: int = 0
	var sessions: Array[ClientSession] = [null, null]
	## Whether the invitee joined.
	var started: bool = false
	## Per side, per cell: [item id, count, stats] or [].
	var items: Array[Array] = [[], []]
	var mesos: Array[int] = [0, 0]
	var confirmed: Array[bool] = [false, false]


	func _init(trade_id: int) -> void:
		id = trade_id
		for side: int in 2:
			var cells: Array = []
			cells.resize(CELLS)
			cells.fill([])
			items[side] = cells


	func get_side(session: ClientSession) -> int:
		return sessions.find(session)


const CELLS: int = 9
## The fee on received mesos (social.md "Trade" 11: a flat 5%, rounded down; no tiers or minimum).
const FEE_PERCENT: int = 5
const TEXT_LIMIT: int = 70

var _server: GameServer
var _trades: Dictionary[int, Trade] = { }
## character id → its trade.
var _trade_of: Dictionary[int, Trade] = { }
var _next_id: int = 1


func _init(server: GameServer) -> void:
	_server = server


## The meso fee on [param amount] traded.
static func get_fee(amount: int) -> int:
	@warning_ignore("integer_division")
	return amount * FEE_PERCENT / 100


## The time [param session]'s account is trade-restricted until ([TradeRestriction]; unix seconds), from its account
## data. Admin accounts are never restricted (items.md "Dropping an item on the field": the restriction test is
## false for them).
static func get_restricted_until(session: ClientSession) -> int:
	if session == null or ServerDevTools.is_admin(session):
		return TradeRestriction.NONE
	return int(session.account_data.get(TradeRestriction.ACCOUNT_KEY, TradeRestriction.NONE))


## Whether [param session]'s account is trade-restricted now.
static func is_restricted(session: ClientSession) -> bool:
	return TradeRestriction.is_restricted(get_restricted_until(session), int(GameServer.get_unix_time()))


## Whether [param session] may drop item [param item_id] on the field under its account's trade restriction.
static func can_drop(session: ClientSession, item_id: int) -> bool:
	return TradeRestriction.can_drop(item_id, get_restricted_until(session), int(GameServer.get_unix_time()))


## Tells [param session]'s client its account's trade restriction while one runs ([constant Packet.TRADE_RESTRICTION]).
static func send_restriction(session: ClientSession) -> void:
	if is_restricted(session):
		session.send_to_client(TradePackets.trade_restriction(get_restricted_until(session)))


## A trade request from [param session] ([constant Packet.TRADE]).
func handle(session: ClientSession, message: Dictionary) -> void:
	match int(message.get("action", -1)):
		TradePackets.INVITE:
			_invite(session, int(message.get("character_id", 0)))
		TradePackets.ACCEPT:
			_accept(session, int(message.get("trade_id", 0)))
		TradePackets.DECLINE:
			_decline(
				session,
				int(message.get("trade_id", 0)),
				int(message.get("reason", TradePackets.REFUSED_DECLINED)),
			)
		TradePackets.PUT_ITEM:
			_put_item(session, message)
		TradePackets.PUT_MESOS:
			_put_mesos(session, int(message.get("amount", 0)))
		TradePackets.CHAT:
			_chat(session, str(message.get("text", "")))
		TradePackets.CONFIRM:
			_confirm(session)
		TradePackets.CANCEL:
			cancel(session, TradePackets.RESULT_PARTNER_CANCELED)


## Whether [param session]'s character is in a trade (or inviting).
func is_trading(session: ClientSession) -> bool:
	return session.character != null and _trade_of.has(session.character.id)


## Ends [param session]'s trade: everything goes back; it closes its window without a notice, the partner hears
## [param result] (canceled by the other side, or the other side moved away).
func cancel(session: ClientSession, result: int) -> void:
	if session.character == null:
		return
	var trade: Trade = _trade_of.get(session.character.id)
	if trade == null:
		return
	var side: int = trade.get_side(session)
	_return_all(trade)
	_close(trade)
	session.send_to_client(TradePackets.trade_event(TradePackets.EVENT_RESULT, { "result": TradePackets.RESULT_LEFT }))
	var partner: ClientSession = trade.sessions[1 - side]
	if partner != null and trade.started:
		partner.send_to_client(TradePackets.trade_event(TradePackets.EVENT_RESULT, { "result": result }))


## [param session] left its map or the game: its trade ends.
func on_left_map(session: ClientSession) -> void:
	cancel(session, TradePackets.RESULT_MOVED)


## Opens [param session]'s room (it waits alone) and invites [param target_id] from the same map; a missing,
## busy or GM target is refused with a chat line and the room stays open alone (social.md "Trade" 1-2).
func _invite(session: ClientSession, target_id: int) -> void:
	if is_trading(session) or _server.mini_rooms.is_in_room(session) or _server.player_shops.is_in_shop(session):
		session.send_to_client(
			TradePackets.trade_event(TradePackets.EVENT_REFUSED, { "reason": TradePackets.REFUSED_LATER })
		)
		return
	# A trade-restricted account can't start a trade ([TradeRestriction]).
	if is_restricted(session):
		session.send_to_client(
			TradePackets.trade_event(TradePackets.EVENT_REFUSED, { "reason": TradePackets.REFUSED_RESTRICTED })
		)
		return
	var trade := Trade.new(_next_id)
	_next_id += 1
	trade.sessions[0] = session
	_trades[trade.id] = trade
	_trade_of[session.character.id] = trade
	session.send_to_client(TradePackets.trade_event(TradePackets.EVENT_OPENED, { "partner": { } }))
	var target: ClientSession = _find_in_map(session, target_id)
	if target == null or target == session:
		session.send_to_client(
			TradePackets.trade_event(TradePackets.EVENT_REFUSED, { "reason": TradePackets.REFUSED_NOT_FOUND })
		)
		return
	# A busy target refuses as busy.
	if is_trading(target) or _server.mini_rooms.is_in_room(target) or _server.player_shops.is_in_shop(target):
		session.send_to_client(
			TradePackets.trade_event(
				TradePackets.EVENT_REFUSED,
				{ "reason": TradePackets.REFUSED_BUSY, "name": target.character.stats.character_name },
			)
		)
		return
	target.send_to_client(
		TradePackets.trade_event(
			TradePackets.EVENT_INVITED,
			{ "trade_id": trade.id, "name": session.character.stats.character_name },
		)
	)


func _accept(session: ClientSession, trade_id: int) -> void:
	var trade: Trade = _trades.get(trade_id)
	var inviter: ClientSession = trade.sessions[0] if trade != null else null
	if trade == null or trade.started or is_trading(session) or inviter.field != session.field:
		session.send_to_client(
			TradePackets.trade_event(TradePackets.EVENT_REFUSED, { "reason": TradePackets.REFUSED_LATER })
		)
		return
	# A trade-restricted account can't join one: it hears why, and the inviter that it isn't accepting.
	if is_restricted(session):
		session.send_to_client(
			TradePackets.trade_event(TradePackets.EVENT_REFUSED, { "reason": TradePackets.REFUSED_RESTRICTED })
		)
		_decline(session, trade_id, TradePackets.REFUSED_NOT_ACCEPTING)
		return
	trade.sessions[1] = session
	trade.started = true
	_trade_of[session.character.id] = trade
	session.send_to_client(TradePackets.trade_event(TradePackets.EVENT_OPENED, { "partner": _describe(inviter) }))
	inviter.send_to_client(TradePackets.trade_event(TradePackets.EVENT_JOINED, { "partner": _describe(session) }))


## The invitee declined: the inviter hears it and its room waits on alone.
## The invitee turned the invite down: by hand, or its client on its own ([param reason]: not accepting, busy).
func _decline(session: ClientSession, trade_id: int, reason: int) -> void:
	var trade: Trade = _trades.get(trade_id)
	if trade == null or trade.started:
		return
	if not reason in [TradePackets.REFUSED_DECLINED, TradePackets.REFUSED_NOT_ACCEPTING, TradePackets.REFUSED_BUSY]:
		reason = TradePackets.REFUSED_DECLINED
	trade.sessions[0].send_to_client(
		TradePackets.trade_event(
			TradePackets.EVENT_REFUSED,
			{ "reason": reason, "name": session.character.stats.character_name },
		)
	)


## Offers [code]quantity[/code] from an inventory slot in a free cell (the given one, else the first free): not after
## pressing Trade, only tradable items (not trade-blocked or quest items), a rechargeable stack whole.
func _put_item(session: ClientSession, message: Dictionary) -> void:
	var trade: Trade = _get_started(session)
	if trade == null:
		return
	var side: int = trade.get_side(session)
	if trade.confirmed[side]:
		return
	var inventory: Inventory = session.character.inventory
	var tab: int = int(message.get("tab", 0))
	var slot: int = int(message.get("slot", 0))
	var held: Array = inventory.tabs.get(tab, { }).get(slot, [])
	if slot <= 0 or held.is_empty() or int(held[0]) != int(message.get("item_id", 0)):
		return
	var item: ItemData = Assets.item(int(held[0]))
	if item == null or not is_tradable(item):
		return
	var cells: Array = trade.items[side]
	var cell: int = int(message.get("cell", -1))
	if cell < 0 or cell >= CELLS or not (cells[cell] as Array).is_empty():
		cell = cells.find([])
	if cell < 0:
		return
	var quantity: int = (
		int(held[1])
		if ItemData.is_rechargeable(item.id)
		else clampi(int(message.get("quantity", 1)), 1, int(held[1]))
	)
	# A rechargeable fired down to 0 keeps its slot but holds nothing to offer.
	if quantity < 1:
		return
	var entry: Array = [item.id, quantity]
	if held.size() > 2:
		entry.append((held[2] as Dictionary).duplicate(true))
	GameServer.consume(session, tab, slot, quantity)
	cells[cell] = entry
	_send_both(
		trade,
		func(viewer: int) -> Dictionary:
			return TradePackets.trade_event(
				TradePackets.EVENT_ITEM,
				{ "own": viewer == side, "cell": cell, "item": entry },
			),
	)


## Whether [param item] may be traded (the client's checks mirror these).
static func is_tradable(item: ItemData) -> bool:
	return (
		int(item.info.get("tradeBlock", 0)) == 0 and int(item.info.get("quest", 0)) == 0
		and int(item.info.get("accountSharable", 0)) == 0
	)


## Adds [param amount] mesos to the side's offer (taken from the character), within what it has and the cap.
func _put_mesos(session: ClientSession, amount: int) -> void:
	var trade: Trade = _get_started(session)
	if trade == null:
		return
	var side: int = trade.get_side(session)
	var stats: CharacterStats = session.character.stats
	if (
		trade.confirmed[side] or amount <= 0 or amount > stats.meso
		or trade.mesos[side] + amount > Trades.MESO_OFFER_CAP
	):
		return
	session.character.add_mesos(-amount)
	trade.mesos[side] += amount
	session.send_to_client(CharacterPackets.stat_changed(session.character.get_stat_values(["meso"])))
	_send_both(
		trade,
		func(viewer: int) -> Dictionary:
			return TradePackets.trade_event(
				TradePackets.EVENT_MESOS,
				{ "own": viewer == side, "amount": trade.mesos[side] },
			),
	)


func _chat(session: ClientSession, raw_text: String) -> void:
	var trade: Trade = _trade_of.get(session.character.id)
	var text: String = TextFilter.keep_typable(raw_text).left(TEXT_LIMIT)
	if trade == null or text.is_empty():
		return
	var side: int = trade.get_side(session)
	_send_both(
		trade,
		func(viewer: int) -> Dictionary:
			return TradePackets.trade_event(
				TradePackets.EVENT_CHAT,
				{ "own": viewer == side, "name": session.character.stats.character_name, "text": text },
			),
	)


## [param session] pressed Trade; once both have, the swap happens.
func _confirm(session: ClientSession) -> void:
	var trade: Trade = _get_started(session)
	if trade == null:
		return
	var side: int = trade.get_side(session)
	if trade.confirmed[side]:
		return
	trade.confirmed[side] = true
	var partner: ClientSession = trade.sessions[1 - side]
	if not trade.confirmed[1 - side]:
		partner.send_to_client(TradePackets.trade_event(TradePackets.EVENT_PARTNER_CONFIRMED))
		return
	_complete(trade)


## Swaps both offers when each side can take the other's; otherwise everything goes back with the reason.
func _complete(trade: Trade) -> void:
	var result: int = TradePackets.RESULT_SUCCESS
	for side: int in 2:
		var problem: int = _check_receive(trade.sessions[side], trade.items[1 - side], trade.mesos[1 - side])
		if problem != TradePackets.RESULT_SUCCESS:
			result = problem
	if result != TradePackets.RESULT_SUCCESS:
		_return_all(trade)
		_close(trade)
		for session: ClientSession in trade.sessions:
			session.send_to_client(TradePackets.trade_event(TradePackets.EVENT_RESULT, { "result": result }))
		return
	for side: int in 2:
		var session: ClientSession = trade.sessions[side]
		_give_items(session, trade.items[1 - side])
		var offered: int = trade.mesos[1 - side]
		var received: int = offered - get_fee(offered)
		if received > 0:
			session.character.add_mesos(received)
			session.send_to_client(CharacterPackets.stat_changed(session.character.get_stat_values(["meso"])))
		session.send_to_client(
			TradePackets.trade_event(
				TradePackets.EVENT_RESULT,
				{ "result": result, "offered": offered, "received": received },
			)
		)
	_close(trade)


## Why [param session] can't take [param cells] and [param mesos] (SUCCESS when it can): its inventory has no room,
## it would hold a second one-of-a-kind item, or the mesos pass the cap.
func _check_receive(session: ClientSession, cells: Array, mesos: int) -> int:
	var trial := Inventory.new()
	trial.tabs = session.character.inventory.tabs.duplicate(true)
	trial.slot_counts = session.character.inventory.slot_counts.duplicate()
	var seen: Array[int] = []
	for entry: Array in cells:
		if entry.is_empty():
			continue
		var item: ItemData = Assets.item(int(entry[0]))
		if item == null:
			return TradePackets.RESULT_FAILED
		if int(item.info.get("only", 0)) != 0 and (session.character.inventory.has(item.id) or item.id in seen):
			return TradePackets.RESULT_ONE_OF_A_KIND
		seen.append(item.id)
		var stats: Dictionary = entry[2] if entry.size() > 2 else { }
		if trial.add(item.id, int(entry[1]), item.get_slot_max(), stats).is_empty():
			return TradePackets.RESULT_FAILED
	if session.character.stats.meso + mesos - get_fee(mesos) > ServerCharacter.MESO_CAP:
		return TradePackets.RESULT_MESO_CAP
	return TradePackets.RESULT_SUCCESS


func _give_items(session: ClientSession, cells: Array) -> void:
	for entry: Array in cells:
		if entry.is_empty():
			continue
		var item: ItemData = Assets.item(int(entry[0]))
		var stats: Dictionary = entry[2] if entry.size() > 2 else { }
		var changed: Dictionary = session.character.inventory.add(item.id, int(entry[1]), item.get_slot_max(), stats)
		session.send_to_client(InventoryPackets.inventory_operation(ItemData.get_tab(item.id), changed))


## Gives each side back its own offer. The mesos go straight back, past the cap if need be: they were the side's own
## before it offered them, so a returned offer is never lost.
func _return_all(trade: Trade) -> void:
	for side: int in 2:
		var session: ClientSession = trade.sessions[side]
		if session == null or session.character == null:
			continue
		_give_items(session, trade.items[side])
		if trade.mesos[side] > 0:
			session.character.stats.meso += trade.mesos[side]
			session.send_to_client(CharacterPackets.stat_changed(session.character.get_stat_values(["meso"])))
		trade.mesos[side] = 0
		var cells: Array = trade.items[side]
		cells.fill([])


func _close(trade: Trade) -> void:
	_trades.erase(trade.id)
	for session: ClientSession in trade.sessions:
		if session != null and session.character != null and _trade_of.get(session.character.id) == trade:
			_trade_of.erase(session.character.id)


func _get_started(session: ClientSession) -> Trade:
	var trade: Trade = _trade_of.get(session.character.id)
	return trade if trade != null and trade.started else null


## Sends each side its own view of a change ([param make] gets the viewer's side).
func _send_both(trade: Trade, make: Callable) -> void:
	for side: int in 2:
		if trade.sessions[side] != null:
			trade.sessions[side].send_to_client(make.call(side))


func _describe(session: ClientSession) -> Dictionary:
	return { "name": session.character.stats.character_name, "look": session.character.get_look() }


func _find_in_map(session: ClientSession, character_id: int) -> ClientSession:
	if session.field == null:
		return null
	for other: ClientSession in session.field.sessions:
		if other.character != null and other.character.id == character_id:
			return other
	return null
