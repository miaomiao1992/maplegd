## The client's side of trade (social.md "Trade" 1-10): the request (the user menu's Trade, Character Info), the
## invite notice and its answer, the window, putting items (dragged onto your grid, or double-clicked in the
## inventory) and mesos, chat, the Trade press with its question, and the results.
class_name TradeClient
extends RefCounted

## Invite results (chat lines, type 11).
## The room's claim: the Report window on [param records], the room's chat (social.md "Report" 5).
signal report_wanted(records: Array[Dictionary])

const CHAT_GAP_MS: int = 200
const NOT_FOUND: String = "Unable to find the character."
const BUSY: String = "'%s' is doing something else right now."
const DENIED: String = "'%s' has denied the invitation."
## SP 457.
const NOT_ACCEPTING: String = "'%s' is currently not accepting any invitation."
const LATER: String = "Please invite later."
const TRY_LATER: String = "Please try later."
## The invite notice (SP 1083, then the inviter's name and a period).
const INVITE_FROM: String = "Trade request from"
const INVITE_NAME: String = "%s."
const INVITE_ICON: String = "FadeYesNo/icon2"
const HOW_MANY: String = "How many will you trade?"
const HOW_MUCH: String = "How much money will you put up?"
const NOT_ENOUGH_MESOS: String = "You don't have enough Mesos."
const ARE_YOU_SURE: String = "Are you sure you want to trade?"
## The results (modal notices).
const SUCCESS: String = "Trade successful.\r\nPlease check the results."
const SUCCESS_AFTER_FEES: String = "Trade successful.\r\nReceived %d mesos after fees.\r\nPlease check the results."
const CANCELLED: String = "Trade cancelled."
const PARTNER_CANCELLED: String = "Trade cancelled.\r\nby the other character."
const DIFFERENT_MAP: String = "You cannot make the trade because\r\nthe other person's on a different map."
const UNSUCCESSFUL: String = "Trade unsuccessful."
const ONE_OF_A_KIND: String = "You cannot make the trade because\r\nthere are some items which\r\nyou cannot carry more than one."
const MESO_LIMIT: String = "You have exceeded the Meso limit and cannot trade."
const QUANTITY_DIGITS: int = 10
const MESO_DIGITS: int = 12
const REQUEST_GAP_MS: int = 500

## Whether a name is on the blacklist (its invites are declined without a notice, its lines dropped).
## The room's chat lines for a report ({"sender", "text", "kind"}), oldest first; a new room starts empty.
var chat_records: Array[Dictionary] = []
var is_blacklisted: Callable = func(_name_text: String) -> bool:
	return false
var _hud: Hud
## The room chat's throttle (ChatThrottle; social.md Trade 8, MapleChat 5c): refused lines show its notice.
var _throttle := ChatThrottle.new()
## The invite's busy gate is held until its answer.
var _invite_pending: bool = false
## When the last trade chat line went out (the 200 ms gap; social.md Trade 8).
var _last_chat_ms: int = -CHAT_GAP_MS
var _send: Callable
## The local character's name, look, inventory and mesos.
var _get_self: Callable
var _window: TradeWindow
var _last_put_ms: int = -REQUEST_GAP_MS


## [param hud] shows the window and notices; [param send] sends to the server; [param get_self] returns
## {"name", "look", "inventory", "mesos"} for the local character.
func _init(hud: Hud, send: Callable, get_self: Callable) -> void:
	_hud = hud
	_send = send
	_get_self = get_self


func is_open() -> bool:
	return is_instance_valid(_window)


## Asks [param character_id] to trade (refused while a window is already open), through the client's busy gate
## (500 ms exclusive request; social.md Trade 1): its answer, the window opening or a refusal, ends it.
func request(character_id: int) -> void:
	if is_open() or _hud.is_modal_open():
		_hud.chat_log.add_line(TRY_LATER, ChatType.SYSTEM)
		return
	if not _hud.exclusive_gate.begin(true):
		return
	_invite_pending = true
	_send.call(Packet.trade(Packet.TRADE_INVITE, { "character_id": character_id }))


## An inventory item handed to the trade: a double-click ([param at] infinite → the first free cell) or a drop at
## global position [param at] on your grid.
func put_item(tab: int, slot: int, at: Vector2) -> void:
	if not is_open() or not _window.can_offer():
		return
	var cell: int = _window.get_free_cell(TradeWindow.SIDE_OWN)
	if at.is_finite():
		cell = _window.get_own_cell_at(_window.get_global_transform().affine_inverse() * at)
		if cell < 0 or _window.get_item(TradeWindow.SIDE_OWN, cell) != 0:
			return
	if cell < 0:
		return
	var entry: Array = (_get_self.call()["inventory"] as Dictionary).get(tab, { }).get(slot, [])
	if entry.is_empty():
		return
	var item_id: int = int(entry[0])
	var count: int = int(entry[1])
	var send_put: Callable = func(quantity: int) -> void:
		var now: int = Time.get_ticks_msec()
		if quantity <= 0 or now - _last_put_ms < REQUEST_GAP_MS or not is_open():
			return
		_last_put_ms = now
		_send.call(
			Packet.trade(
				Packet.TRADE_PUT_ITEM,
				{ "tab": tab, "slot": slot, "item_id": item_id, "quantity": quantity, "cell": cell },
			)
		)
	if count > 1 and not ItemData.is_rechargeable(item_id):
		_hud.ask_number(HOW_MANY, 1, 1, count, send_put, QUANTITY_DIGITS)
	else:
		send_put.call(count)


## A trade event from the server; false for other messages.
func handle(message: Dictionary) -> bool:
	if int(message.get("op", -1)) != Packet.TRADE_EVENT:
		return false
	var action: int = int(message.get("action", -1))
	if _invite_pending and action in [Packet.TRADE_EVENT_OPENED, Packet.TRADE_EVENT_REFUSED]:
		_invite_pending = false
		_hud.exclusive_gate.clear()
	match action:
		Packet.TRADE_EVENT_OPENED:
			_open(message.get("partner", { }))
		Packet.TRADE_EVENT_JOINED:
			if is_open():
				var partner: Dictionary = message.get("partner", { })
				_window.set_character(TradeWindow.SIDE_OTHER, str(partner.get("name", "")), partner.get("look", []))
		Packet.TRADE_EVENT_INVITED:
			_show_invite(int(message["trade_id"]), str(message.get("name", "")))
		Packet.TRADE_EVENT_ITEM:
			if is_open():
				var entry: Array = message.get("item", [])
				_window.set_item(
					TradeWindow.SIDE_OWN if bool(message.get("own")) else TradeWindow.SIDE_OTHER,
					int(message["cell"]),
					int(entry[0]) if not entry.is_empty() else 0,
					int(entry[1]) if not entry.is_empty() else 0,
				)
		Packet.TRADE_EVENT_MESOS:
			if is_open():
				_window.set_mesos(
					TradeWindow.SIDE_OWN if bool(message.get("own")) else TradeWindow.SIDE_OTHER,
					int(message.get("amount", 0)),
				)
		Packet.TRADE_EVENT_CHAT:
			var sender: String = str(message.get("name", ""))
			if is_open() and not is_blacklisted.call(sender):
				chat_records.append({ "sender": sender, "text": str(message.get("text", "")), "kind": 0 })
				_window.add_chat_line(sender, str(message.get("text", "")), bool(message.get("own")))
		Packet.TRADE_EVENT_PARTNER_CONFIRMED:
			if is_open():
				_window.set_locked(TradeWindow.SIDE_OTHER)
		Packet.TRADE_EVENT_REFUSED:
			_hud.chat_log.add_line(
				_get_refusal_text(int(message.get("reason", 0)), str(message.get("name", ""))),
				ChatType.SYSTEM,
			)
		Packet.TRADE_EVENT_RESULT:
			_show_result(message)
	return true


func _get_refusal_text(reason: int, name_text: String) -> String:
	match reason:
		Packet.TRADE_REFUSED_NOT_FOUND:
			return NOT_FOUND
		Packet.TRADE_REFUSED_BUSY:
			return BUSY % name_text
		Packet.TRADE_REFUSED_DECLINED:
			return DENIED % name_text
		Packet.TRADE_REFUSED_NOT_ACCEPTING:
			return NOT_ACCEPTING % name_text
	return LATER


func _open(partner: Dictionary) -> void:
	if is_open():
		_window.queue_free()
	var own: Dictionary = _get_self.call()
	_window = TradeWindow.create()
	chat_records = []
	_window.report_requested.connect(
		func() -> void:
			report_wanted.emit(chat_records),
	)
	_hud.show_trade_room(_window, _leave)
	_window.set_character(TradeWindow.SIDE_OWN, str(own.get("name", "")), own.get("look", []))
	if not partner.is_empty():
		_window.set_character(TradeWindow.SIDE_OTHER, str(partner.get("name", "")), partner.get("look", []))
	_window.trade_pressed.connect(_ask_trade)
	_window.cancel_pressed.connect(_leave)
	_window.mesos_wanted.connect(_ask_mesos)
	_window.chat_requested.connect(_send_chat)


func _ask_trade() -> void:
	if not is_open() or not _window.can_offer():
		return
	_hud.ask_yes_no(
		ARE_YOU_SURE,
		func() -> void:
			if is_open() and _window.can_offer():
				_window.set_locked(TradeWindow.SIDE_OWN)
				_send.call(Packet.trade(Packet.TRADE_CONFIRM)),
	)


func _ask_mesos() -> void:
	if not is_open() or not _window.can_offer():
		return
	_hud.ask_number(
		HOW_MUCH,
		0,
		0,
		ServerTrades.MESO_OFFER_CAP,
		func(amount: int) -> void:
			if amount > int(_get_self.call()["mesos"]):
				_hud.show_notice(NOT_ENOUGH_MESOS)
			elif amount > 0 and is_open():
				_send.call(Packet.trade(Packet.TRADE_PUT_MESOS, { "amount": amount })),
		MESO_DIGITS,
	)


## CANCEL, Esc or the close: leaves the room (no notice for yourself).
func _leave() -> void:
	if is_open():
		_send.call(Packet.trade(Packet.TRADE_CANCEL))
		_close()


func _close() -> void:
	if is_instance_valid(_window):
		_window.queue_free()
	_window = null


## The room closed: the partner's side empties and the notice for the reason shows over the window, which closes
## with it (live screenshots); without a notice (you left yourself) it closes at once.
func _show_result(message: Dictionary) -> void:
	var text: String = ""
	match int(message.get("result", 0)):
		Packet.TRADE_RESULT_SUCCESS:
			var offered: int = int(message.get("offered", 0))
			var received: int = int(message.get("received", 0))
			text = SUCCESS_AFTER_FEES % received if received < offered else SUCCESS
		Packet.TRADE_RESULT_CANCELLED:
			text = CANCELLED
		Packet.TRADE_RESULT_PARTNER_CANCELLED:
			text = PARTNER_CANCELLED
		Packet.TRADE_RESULT_MOVED:
			text = DIFFERENT_MAP
		Packet.TRADE_RESULT_FAILED:
			text = UNSUCCESSFUL
		Packet.TRADE_RESULT_ONE_OF_A_KIND:
			text = ONE_OF_A_KIND
		Packet.TRADE_RESULT_MESO_CAP:
			text = MESO_LIMIT
	if text.is_empty() or not is_open():
		_close()
		return
	var window: TradeWindow = _window
	window.set_character(TradeWindow.SIDE_OTHER, "", [])
	var dialog: NoticeDialog = NoticeDialog.show_text(text)
	dialog.tree_exited.connect(
		func() -> void:
			if is_instance_valid(window):
				window.queue_free(),
	)
	_window = null
	_hud.show_dialog(dialog)


## An invite from [param inviter]: a blacklisted inviter or an open trade declines at once; OK joins, Cancel
## declines, expiry sends nothing.
func _show_invite(trade_id: int, inviter: String) -> void:
	var decline: Dictionary = Packet.trade(Packet.TRADE_DECLINE, { "trade_id": trade_id })
	# Trade Requests off or a blacklisted inviter → not accepting (SP 457); already trading → busy (SP 455;
	# ui-windows.md 73b).
	if is_blacklisted.call(inviter) or not GameOptions.get_options().is_on("trade"):
		_send.call(
			Packet.trade(Packet.TRADE_DECLINE, { "trade_id": trade_id, "reason": Packet.TRADE_REFUSED_NOT_ACCEPTING })
		)
		return
	# Busy (SP 455) with any item dialog open: a trade or mini-game room, a shop, storage, a modal dialog.
	if is_open() or _hud.is_trade_window_open() or _hud.is_modal_open():
		_send.call(Packet.trade(Packet.TRADE_DECLINE, { "trade_id": trade_id, "reason": Packet.TRADE_REFUSED_BUSY }))
		return
	var notice: RequestNotice = _hud.show_request_notice(INVITE_FROM, INVITE_NAME % inviter, INVITE_ICON)
	notice.answered.connect(
		func(accepted: bool) -> void:
			if not accepted:
				_send.call(decline)
			elif not is_open():
				_send.call(Packet.trade(Packet.TRADE_ACCEPT, { "trade_id": trade_id })),
	)


## Sends a room chat line through the throttle (a refusal shows its notice, a line in the lockout is dropped).
## A line within 200 ms of the last goes back into the edit, as the chat input's does (social.md Trade 8).
func _send_chat(text: String) -> void:
	var now: int = Time.get_ticks_msec()
	match _throttle.check(text, now):
		ChatThrottle.Verdict.REFUSED:
			_hud.show_notice(ChatThrottle.TOO_MUCH_CHATTING)
		ChatThrottle.Verdict.SEND:
			if now - _last_chat_ms < CHAT_GAP_MS:
				if is_open():
					_window.restore_input(text)
				return
			_last_chat_ms = now
			_send.call(Packet.trade(Packet.TRADE_CHAT, { "text": text }))
