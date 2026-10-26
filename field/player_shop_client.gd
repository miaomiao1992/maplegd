## The client's side of player shops (social.md "Player shops" 2-10): opening one from a Store Permit (only on maps
## that allow it, then the title prompt), entering an open shop from its balloon, the window and the sold-items
## window, registering items while setting up (an inventory item dragged onto the window or double-clicked opens the
## To Sell dialog), opening and closing, buying (single items ask Yes / No; stacks ask how many, in whole bundles,
## then confirm the total), bans, chat and the result notices.
class_name PlayerShopClient
extends FieldClient

## The room's claim: the Report window on [param records], the room's chat (social.md "Report" 5).
signal report_wanted(records: Array[Dictionary])

const NOT_HERE: String = "The Store can only be opened in fields or the Free Market."
const TITLE_PROMPT: String = "Please enter the name of your store."
const ASK_OPEN: String = "Are you sure you want to open your store?"
const ASK_CLOSE: String = "Are you sure you want to close your store?"
const ASK_BAN: String = "Would you like to ban %s?"
const NEED_LISTING: String = "You must have at least one item for sale."
const ASK_BUY_ONE: String = "Are you sure you want to buy it?"
const ASK_HOW_MANY: String = "How many are you willing to buy?"
const NOT_A_BUNDLE: String = "The number of items should be based\r\non the number of items in a bundle."
const ASK_TOTAL: String = "The total price is %s mesos.\r\nWill you make the purchase?"
const NOT_ENOUGH_MESOS: String = "You don't have enough Mesos."
const SHOP_CLOSED: String = "The shop has been closed."
const ENTERED_LINE: String = "%s has entered."
const LEFT_LINE: String = "%s has left the room."
const ERRORS: Dictionary[int, String] = {
	Packet.PLAYER_SHOP_UNABLE: "You cannot do that while doing something else.",
	Packet.PLAYER_SHOP_NOT_HERE: NOT_HERE,
	Packet.PLAYER_SHOP_CLOSED: "The room is already closed.",
	Packet.PLAYER_SHOP_FULL: "The store is already full.",
	Packet.PLAYER_SHOP_BANNED: "You may not enter this room.",
}
const RESULTS: Dictionary[int, String] = {
	Packet.PLAYER_SHOP_RESULT_SOLD_OUT: "The item has been sold already.",
	Packet.PLAYER_SHOP_RESULT_NO_MESOS: NOT_ENOUGH_MESOS,
	Packet.PLAYER_SHOP_RESULT_SELLER_CAP: "You cannot do that right now.",
	Packet.PLAYER_SHOP_RESULT_FULL: "Please check if your inventory is full or not.",
	Packet.PLAYER_SHOP_RESULT_STATE: "Not available in the current state.",
	Packet.PLAYER_SHOP_RESULT_CANT_TRADE: "This item cannot be traded.",
}
const TITLE_LIMIT: int = 50
const SOLD_GAP: float = 1.0

## The room's chat lines for a report ({"sender", "text", "kind"}), oldest first; a new room starts empty.
var chat_records: Array[Dictionary] = []
## The room chat's throttle (ChatThrottle; social.md Trade 8, MapleChat 5c): refused lines show its notice.
var _throttle := ChatThrottle.new()
var _window: PlayerShopWindow
var _sold_window: PlayerShopSoldWindow
var _sold_log: Dictionary = { }


func is_open() -> bool:
	return is_instance_valid(_window)


## Whether the open shop is yours and still being set up (an inventory item then goes to the To Sell dialog).
func is_setting_up() -> bool:
	return is_open() and _window.own_seat == 0 and _window.state == PlayerShops.SETUP


## A Store Permit in Cash tab [param slot] double-clicked: the map must allow shops, then the title.
func open_from_permit(slot: int, _item_id: int) -> void:
	if is_open():
		return
	if not _map_allows_shop():
		hud.show_notice(NOT_HERE)
		return
	hud.ask_text(
		TITLE_PROMPT,
		TITLE_LIMIT,
		func(title: String) -> void:
			if not title.is_empty():
				send(Packet.player_shop(Packet.PLAYER_SHOP_CREATE, { "slot": slot, "title": title })),
	)


## Whether the map allows shops (its info "personalShop").
func _map_allows_shop() -> bool:
	return field.data != null and int(field.data.info.properties.get("personalShop", 0)) != 0


## A click on an open shop's balloon.
func enter(balloon: Dictionary) -> void:
	if not is_open():
		send(Packet.player_shop(Packet.PLAYER_SHOP_ENTER, { "shop_id": int(balloon.get("room_id", 0)) }))


## An inventory item offered while setting up (double-clicked, or dropped on the window): the To Sell dialog.
func offer_item(tab: int, slot: int, at: Vector2) -> void:
	if not is_setting_up():
		return
	if at.is_finite() and not _window.get_global_rect().has_point(at):
		return
	var entry: Array = field.inventory.get(tab, { }).get(slot, [])
	if entry.is_empty():
		return
	var whole: bool = entry.size() > 2 or ItemData.is_rechargeable(int(entry[0]))
	var dialog := PlayerShopSellDialog.ask(int(entry[1]), whole)
	dialog.notice_wanted.connect(hud.show_notice)
	dialog.confirmed.connect(
		func(bundles: int, per_bundle: int, price: int) -> void:
			send(
				Packet.player_shop(
					Packet.PLAYER_SHOP_ADD,
					{ "tab": tab, "slot": slot, "bundles": bundles, "per_bundle": per_bundle, "price": price },
				)
			),
	)
	hud.show_dialog(dialog)


## The inventory window's store permits.
func bind_hud() -> void:
	hud.item_window.store_permit_used.connect(open_from_permit)


func register(router: MessageRouter) -> void:
	router.on(Packet.PLAYER_SHOP_EVENT, _on_player_shop_event)


## A player-shop event.
func _on_player_shop_event(message: Dictionary) -> void:
	var action: int = int(message.get("action", -1))
	if action == Packet.PLAYER_SHOP_EVENT_ENTERED:
		_open(message)
		return
	if action == Packet.PLAYER_SHOP_EVENT_ENTER_FAILED:
		hud.show_notice(ERRORS.get(int(message.get("reason", 0)), ERRORS[Packet.PLAYER_SHOP_UNABLE]))
		return
	if not is_open():
		return
	match action:
		Packet.PLAYER_SHOP_EVENT_SEAT:
			var slot: int = int(message.get("slot", 0))
			var users: Array = _window.users.duplicate()
			var user: Dictionary = message.get("user", { })
			var before: Dictionary = users[slot]
			users[slot] = user
			_window.set_users(users)
			if user.is_empty():
				_window.add_system_line(LEFT_LINE % str(message.get("name", before.get("name", ""))))
			else:
				_window.add_system_line(ENTERED_LINE % str(user.get("name", "")))
		Packet.PLAYER_SHOP_EVENT_CLOSED:
			var reason: int = int(message.get("reason", 0))
			_close()
			if reason == Packet.PLAYER_SHOP_CLOSED_BY_OWNER:
				hud.show_notice(SHOP_CLOSED)
			elif reason == Packet.PLAYER_SHOP_BANNED:
				hud.show_notice(ERRORS[Packet.PLAYER_SHOP_BANNED])
		Packet.PLAYER_SHOP_EVENT_CHAT:
			var sender: String = str(message.get("name", ""))
			if not is_blacklisted(sender):
				chat_records.append({ "sender": sender, "text": str(message.get("text", "")), "kind": 0 })
				_window.add_chat_line(int(message.get("slot", 0)), sender, str(message.get("text", "")))
		Packet.PLAYER_SHOP_EVENT_LISTINGS:
			_window.set_listings(message.get("listings", []))
		Packet.PLAYER_SHOP_EVENT_STATE:
			_window.state = int(message.get("state", PlayerShops.SETUP))
			_window.refresh()
		Packet.PLAYER_SHOP_EVENT_SOLD:
			_sold_log = message.duplicate()
			if is_instance_valid(_sold_window):
				_sold_window.set_sold(_sold_log)
		Packet.PLAYER_SHOP_EVENT_RESULT:
			var text: String = RESULTS.get(int(message.get("result", 0)), "")
			if not text.is_empty():
				hud.show_notice(text)


## Your mesos changed (the window shows them).
func set_mesos(amount: int) -> void:
	if is_open():
		_window.mesos = amount
		_window.refresh()


func _open(message: Dictionary) -> void:
	_window = PlayerShopWindow.create()
	chat_records = []
	_window.title = str(message.get("title", ""))
	_window.own_seat = int(message.get("slot", 0))
	_window.state = int(message.get("state", PlayerShops.SETUP))
	_window.mesos = field.player_stats.meso
	_window.listings = message.get("listings", [])
	_sold_log = message.duplicate() if message.has("sold") else { }
	_window.button_pressed.connect(_on_button)
	_window.chat_requested.connect(_send_chat)
	_window.listing_activated.connect(
		func(index: int) -> void:
			if _window.own_seat == 0:
				if _window.state == PlayerShops.SETUP:
					send(Packet.player_shop(Packet.PLAYER_SHOP_TAKE_BACK, { "index": index }))
			else:
				_buy(index),
	)
	hud.show_room_window(_window, _escape)
	_window.set_users(message.get("users", [{ }, { }, { }, { }]))


func _close() -> void:
	if is_instance_valid(_window):
		_window.queue_free()
	if is_instance_valid(_sold_window):
		_sold_window.queue_free()
	_window = null
	_sold_window = null


## Esc: an owner not yet open closes (with the question); everyone else leaves.
func _escape() -> void:
	if _window.own_seat == 0:
		_on_button("storeclose")
	else:
		_on_button("leave")


func _on_button(button_name: String) -> void:
	match button_name:
		"claim":
			report_wanted.emit(chat_records)
		"storeopen":
			if _window.listings.is_empty():
				hud.show_notice(NEED_LISTING)
				return
			hud.ask_yes_no(
				ASK_OPEN,
				func() -> void:
					send(Packet.player_shop(Packet.PLAYER_SHOP_OPEN)),
			)
		"storeclose":
			hud.ask_yes_no(
				ASK_CLOSE,
				func() -> void:
					send(Packet.player_shop(Packet.PLAYER_SHOP_CLOSE))
					_close(),
			)
		"leave":
			send(Packet.player_shop(Packet.PLAYER_SHOP_LEAVE))
			_close()
		"buy":
			if _window.selected >= 0:
				_buy(_window.selected)
		"sold":
			_toggle_sold()
		"ban1", "ban2", "ban3":
			var seat: int = int(button_name.right(1))
			var user: Dictionary = _window.users[seat]
			if not user.is_empty():
				hud.ask_yes_no(
					ASK_BAN % user["name"],
					func() -> void:
						send(Packet.player_shop(Packet.PLAYER_SHOP_BAN, { "slot": seat })),
				)


func _toggle_sold() -> void:
	if is_instance_valid(_sold_window):
		_sold_window.queue_free()
		_sold_window = null
		return
	_sold_window = PlayerShopSoldWindow.create()
	_sold_window.set_sold(_sold_log)
	_sold_window.close_requested.connect(_toggle_sold)
	_window.get_parent().add_child(_sold_window)
	_sold_window.position = _window.position + Vector2(_window.size.x + SOLD_GAP, 0)


## Buys from listing [param index]: one item asks Yes / No; a stack asks how many (whole bundles) and the total.
func _buy(index: int) -> void:
	if _window.state != PlayerShops.OPEN or index >= _window.listings.size():
		return
	var listing: Dictionary = _window.listings[index]
	var per_bundle: int = int(listing["item"][1])
	var bundles: int = int(listing["bundles"])
	var price: int = int(listing["price"])
	if bundles <= 0:
		hud.show_notice(RESULTS[Packet.PLAYER_SHOP_RESULT_SOLD_OUT])
		return
	var send_buy: Callable = func(count: int) -> void:
		if count * price > field.player_stats.meso:
			hud.show_notice(NOT_ENOUGH_MESOS)
			return
		send(Packet.player_shop(Packet.PLAYER_SHOP_BUY, { "index": index, "bundles": count }))
	if bundles * per_bundle == 1:
		hud.ask_yes_no(
			ASK_BUY_ONE,
			func() -> void:
				send_buy.call(1),
		)
		return
	hud.ask_number(
		ASK_HOW_MANY,
		per_bundle,
		1,
		bundles * per_bundle,
		func(quantity: int) -> void:
			if quantity % per_bundle != 0:
				hud.show_notice(NOT_A_BUNDLE)
				return
			@warning_ignore("integer_division")
			var count: int = quantity / per_bundle
			hud.ask_yes_no(
				ASK_TOTAL % TextFormat.group_digits(count * price),
				func() -> void:
					send_buy.call(count),
			),
	)


## Sends a room chat line through the throttle (a refusal shows its notice, a line in the lockout is dropped).
func _send_chat(text: String) -> void:
	match _throttle.check(text, Time.get_ticks_msec()):
		ChatThrottle.Verdict.REFUSED:
			hud.show_notice(ChatThrottle.TOO_MUCH_CHATTING)
		ChatThrottle.Verdict.SEND:
			send(Packet.player_shop(Packet.PLAYER_SHOP_CHAT, { "text": text }))
