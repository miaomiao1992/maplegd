## The client's half of the Cash Shop (decomp/spec/login-and-channels.md "Cash Shop", "The Cash Shop window"): the
## status bar's Cash Shop button asks to enter (refused while dead, with AP left, or on a map that forbids migration);
## the server's stage hides the field and the HUD and shows the [CashShopStage]; the balance and the locker follow.
## Buy (an entry's price button or the Cart's) opens the [CashShopCheckout]; its units go out one at a time, each after
## the last reply's balance (the spec: the batch stops without it), and the batch ends with SP 590 / 581 / 580. A total
## over the balance is refused at once (SP 601). The exit button (or Esc, asked first) leaves: the server sends the
## character back to its map.
## Mystery Fashion Crates open in the field (items.md 6): a double-click asks with the [CrateUseDialog], the
## [CrateResultWindow] shows what came out (the BGM muted while it's open, back over 500 ms) and opens more.
class_name CashShopClient
extends FieldClient

## SP 3081: buying something with a Period.
const LEAVE_WAIT_MS: int = 30000
const BALANCE_GAP_MS: int = 60000
const PERIOD_QUESTION: String = (
	"One of the items will disappear\r\nafter its effective date.\r\n" + "Would you like to purchase it?"
)
## SP 2043 (in the field, chat type 11) / 1982 (in the shop, a notice): an item expired.
const EXPIRED_FIELD: String = "The item [%s] has expired, and therefore, was deleted from your inventory."
const EXPIRED_SHOP: String = (
	"[%s]\r\nhas passed its expiration date\r\nand will be removed\r\n" + "from your inventory."
)
## The coupon dialog's speaker and texts: SP 748 (eye), 745 (hair color), 746 (the random hair color 5151000),
## 750 (skin).
const COUPON_NPC: int = 9010000
const COUPON_TEXTS: Dictionary = {
	"eyecolor": "You can change the eye color to any of the following:",
	"haircolor": "Use %s to change to a color of your choice from the following.",
	5151000: "Use %s to change your hair color to a random color from among the following.",
	"skin": (
		"You can change your skin to one of the following. Upon using the item, the current character's skin "
		+ "will be excluded from the selection list."
	),
}
## SP 590 / 581 / 580 / 601.
const ALL_BOUGHT: String = "You have successfully made the purchase."
const SOME_BOUGHT: String = "You have purchased the following items.\r\n(Some items weren't purchased)"
const NONE_BOUGHT: String = "The purchase has failed."
## The live "You don't have enough cash." with the clone's only currency.
const NOT_ENOUGH: String = "You don't have enough Maple Points."
## SP 3085: a cooldown commodity bought too recently.
const ONCE_A_MONTH: String = "This item can only be purchased once a month."
## Leaving with Esc (spec "Cash Shop" 5).
const LEAVE_QUESTION: String = "Are you sure you want to leave the Cash Shop?"
const CANNOT_ON_MAP: String = "You cannot do that on this map."
## TODO_DIALOG: CW's refusal text for unspent AP isn't pinned yet.
const AP_LEFT: String = "You cannot enter the Cash Shop while you have AP left to distribute."
## SP 660 / 6257 / 6258: the Aurora Stamp exchange (items.md 10).
const USE_TAB_FULL: String = "You need at least one empty slot in your %s tab."
const NOT_EXCHANGEABLE: String = "This item can't be exchanged with stamps."
const EXCHANGE_QUESTION: String = "Would you like to exchange %s for Aurora Stamps?"
const STAMP_GATE_MS: int = 500
## The palettes (items.md 10): SP 6184 (already dyed), SP 6180 (after "[part] name" and a blank line), SP 6185 in
## chat, SP 1155 after the Cleanser, SP 3429 on a failure.
const PALETTE_REDYE: String = (
	"The color of this item was previously changed with a Palette item. Do you want to "
	+ "change to a different color?"
)
## SP 6180 names the Mystery Palette; the Premium Palette dyes at random the same way, so its name goes in the same
## question (TODO_DIALOG: CW's own wording for it isn't pinned).
const PALETTE_QUESTION: String = (
	"Would you like to use the %s on this item?\r\nOnce used, the item's "
	+ "color will be changed randomly upon use and cannnot be reverted."
)
const PALETTE_CHANGED: String = "[%s] %s color was changed."
const CLEANSED: String = "The color was changed. Equip the item to view it."
const PALETTE_FAILED: String = "Failed to use. Please try again later."
## SP 1253: too few free Deco slots for the crates.
const DECO_FULL: String = "Please empty %d slot(s) in your Decoration tab slots and try again."
## The locker moves' refusals (notices; login-and-channels.md 7): SP 153, 1816, 1817.
const INVENTORY_FULL: String = "Your inventory is full."
const CANNOT_MOVE: String = "This item cannot be moved."
const PET_EQUIPPED: String = "This pet cannot be moved to the locker while equipped."
const BGM_BACK_MS: int = 500
## The Cash Shop's music (Sound/BgmUI.img/ShopBgm). Leaving fades it out; the map plays its own.
const SHOP_BGM: String = "BgmUI/ShopBgm"

var stage: CashShopStage
var locker: Array = []
var points: int = 0
## The purchase batch: the SNs still to send, and how many were bought / failed.
var _queue: Array[int] = []
var _bought: int = 0
var _failed: int = 0
var _waiting: bool = false
var _crate_window: CrateResultWindow
var _crate_pending: bool = false
## The locker moves and deletes still to send ({"kind": Action, "serial" / "tab" + "slot"}), one at a time.
var _locker_queue: Array[Dictionary] = []
## Limited commodities' account counts (SN → bought), and the SNs asked but not answered.
var _bought_counts: Dictionary[int, int] = { }
var _asked_counts: Dictionary[int, bool] = { }
var _locker_pending: bool = false
## A leave waits for the pending request (or [constant LEAVE_WAIT_MS]).
var _leave_queued: bool = false
## When "Check Cash" last asked the server.
var _last_balance_ms: int = -BALANCE_GAP_MS
## The Cash slot the last crates were opened from.
var _open_slot: int = 0
## The crates of the last purchase batch (one crate commodity bought: "use it now?").
var _bought_crate: int = 0


func is_open() -> bool:
	return stage != null


## The status bar's Cash Shop button.
func enter() -> void:
	if is_open() or field.player == null:
		return
	if field.player_stats.hp <= 0:
		return
	if field.is_battle_locked():
		return
	# Another window open, or crafting, refuses it silently (login-and-channels.md "Cash Shop" 2).
	if (
		hud.is_modal_open() or hud.is_npc_dialog_open() or hud.is_item_dialog_open()
		or (field.crafting_client != null and field.crafting_client.is_crafting())
	):
		return
	if field.player_stats.ap > 0:
		hud.show_notice(AP_LEFT)
		return
	var info: MapInfoData = field.data.info if field.data != null else null
	if info != null and info.field_limit & MapInfoData.FieldLimit.NO_MIGRATE:
		hud.chat_log.add_line(CANNOT_ON_MAP, ChatType.SYSTEM)
		return
	if not hud.exclusive_gate.can_send(true, 500):
		return
	hud.exclusive_gate.begin(true, 500)
	send(CashShopPackets.cash_shop(CashShopRules.Action.ENTER))


## The Cash Shop button, key and Escape, and the inventory window's crates, stamps and palettes.
func bind_hud() -> void:
	hud.cash_shop_leave_requested.connect(ask_leave)
	field.stats_changed.connect(
		func(keys: Array) -> void:
			if stage != null and is_instance_valid(stage) and "meso" in keys:
				stage.set_mesos(field.player_stats.meso),
	)
	hud.status_bar.button_clicked.connect(
		func(button_name: String) -> void:
			if button_name == "CashShop":
				enter(),
	)
	hud.cash_shop_wanted.connect(
		func() -> void:
			enter(),
	)
	hud.item_window.crate_used.connect(use_crate)
	hud.item_window.stamp_exchange_wanted.connect(exchange_for_stamp)
	hud.item_window.palette_target_chosen.connect(use_palette)


## SET_FIELD goes to the shop before the field's own handler (which moves the character).
func register(router: MessageRouter) -> void:
	router.on(Packet.SET_FIELD, _on_set_field)
	router.on(Packet.CASH_SHOP_EVENT, _on_cash_shop_event)


## Leaving: the server's set-field takes the client back to its map. The stage stays up while the field fades the
## frame out and closes as the map is swapped ([method on_map_left]; live 2026-10-27).
func _on_set_field(_message: Dictionary) -> void:
	pass


func on_map_left() -> void:
	if is_open():
		_close()


func _on_cash_shop_event(message: Dictionary) -> void:
	match int(message.get("action", -1)):
		CashShopRules.Event.STAGE:
			# The field fades out, the stage opens at black with its music, and it fades in (live 2026-10-27).
			field.fade_through(
				func() -> void:
					_open()
					if stage != null:
						stage.set_crates(message.get("crates", { }))
						stage.style_pools = message.get("style_pools", { })
						field.bgm.play(SHOP_BGM),
			)
		CashShopRules.Event.REFUSED:
			hud.exclusive_gate.clear()
			hud.chat_log.add_line(CANNOT_ON_MAP, ChatType.SYSTEM)
		CashShopRules.Event.BALANCE:
			points = int(message.get("points", 0))
			if stage != null:
				stage.set_points(points)
			_send_next()
		CashShopRules.Event.LOCKER:
			locker = message.get("records", [])
			if stage != null:
				stage.set_locker(locker)
		CashShopRules.Event.BOUGHT:
			_bought += 1
			var bought_item: int = int(
				(
					CashShopData.get_catalog().commodities.get(int(message.get("sn", 0)), { }) as Dictionary
				).get("ItemId", 0)
			)
			_bought_crate = (bought_item if Crates.is_crate(bought_item) and _bought_crate in [0, bought_item] else -1)
			# A limited commodity's count is asked again after a purchase.
			_bought_counts.erase(int(message.get("sn", 0)))
			locker.append_array(message.get("records", []))
			if stage != null:
				stage.set_locker(locker)
		CashShopRules.Event.BUY_FAILED:
			_failed += 1
		CashShopRules.Event.BOUGHT_COUNT:
			_bought_counts[int(message.get("sn", 0))] = int(message.get("bought", 0))
			_asked_counts.erase(int(message.get("sn", 0)))
			if stage != null:
				stage.refresh()
		CashShopRules.Event.MOVE_FAILED:
			_locker_pending = false
			_locker_queue.clear()
		CashShopRules.Event.TO_INVENTORY:
			_locker_pending = false
			_next_locker.call_deferred()
			var serial: int = int(message.get("serial", 0))
			locker = locker.filter(
				func(record: Dictionary) -> bool:
					return int(record.get("serial", 0)) != serial,
			)
			if stage != null:
				stage.set_locker(locker)
		CashShopRules.Event.TO_LOCKER:
			_locker_pending = false
			_next_locker.call_deferred()
			locker.append(message.get("record", { }))
			if stage != null:
				stage.set_locker(locker)
		CashShopRules.Event.EXPIRED:
			var expired: ItemData = Assets.item(int(message.get("item_id", 0)))
			var expired_name: String = expired.item_name if expired != null else ""
			if message.has("serial"):
				var gone_serial: int = int(message["serial"])
				locker = locker.filter(
					func(record: Dictionary) -> bool:
						return int(record.get("serial", 0)) != gone_serial,
				)
				if stage != null:
					stage.set_locker(locker)
			if bool(message.get("in_shop", false)):
				hud.show_notice(EXPIRED_SHOP % expired_name)
			else:
				hud.chat_log.add_line(EXPIRED_FIELD % expired_name, ChatType.SYSTEM)
		CashShopRules.Event.PALETTE_RESULT:
			_show_palette_result(message)
		CashShopRules.Event.PALETTE_FAILED:
			hud.show_notice(PALETTE_FAILED)
		CashShopRules.Event.CRATE_RESULT:
			_show_crate_result(int(message.get("crate_id", 0)), message.get("items", []), int(message.get("left", 0)))
		CashShopRules.Event.CRATE_FAILED:
			_crate_pending = false
			if int(message.get("reason", 0)) == Crates.NO_ROOM:
				hud.show_notice(DECO_FULL % int(message.get("count", 1)))
		CashShopRules.Event.DELETED:
			_locker_pending = false
			_next_locker.call_deferred()
			var gone: int = int(message.get("serial", 0))
			locker = locker.filter(
				func(record: Dictionary) -> bool:
					return int(record.get("serial", 0)) != gone,
			)
			if stage != null:
				stage.set_locker(locker)
	# A leave asked while a request was pending goes out once it is answered.
	if _leave_queued and not _is_request_pending():
		_leave_queued_now()


## A Deco item right-clicked (items.md 10): a cash item (else nothing), a free Use slot (SP 660), exchangeable (SP
## 6257), then Yes / No (SP 6258); the 500 ms gate.
func exchange_for_stamp(slot: int) -> void:
	var entry: Array = (field.inventory.get(ItemData.Tab.DECO, { }) as Dictionary).get(slot, [])
	var item: ItemData = Assets.item(int(entry[0])) if not entry.is_empty() else null
	if item == null or int(item.info.get("cash", 0)) == 0 or not hud.exclusive_gate.can_send(true, STAMP_GATE_MS):
		return
	var use_tab: Dictionary = field.inventory.get(ItemData.Tab.USE, { })
	var free: bool = range(1, ItemWindow.get_slot_count(ItemData.Tab.USE) + 1).any(
		func(index: int) -> bool:
			return not use_tab.has(index),
	)
	if not free:
		hud.show_notice(USE_TAB_FULL % "Use")
		return
	if not Aurora.is_exchangeable(entry):
		hud.show_notice(NOT_EXCHANGEABLE)
		return
	hud.ask_yes_no(
		EXCHANGE_QUESTION % item.item_name,
		func() -> void:
			hud.exclusive_gate.begin(true, STAMP_GATE_MS)
			send(CashShopPackets.cash_shop(CashShopRules.Action.EXCHANGE_STAMP, { "slot": slot })),
	)


## The palette in Cash slot [param palette_slot] picked for Deco slot [param deco_slot] (items.md 10): refused
## with the palette's own message; the Mystery Palette asks (SP 6194 first for a dyed item, then "[part] name" +
## SP 6190); the Cleanser shows its window, whose OK sends; the three that let the player choose the color open
## the picker ([method _open_picker]).
func use_palette(palette_slot: int, palette_id: int, deco_slot: int) -> void:
	var entry: Array = (field.inventory.get(ItemData.Tab.DECO, { }) as Dictionary).get(deco_slot, [])
	var refusal: String = Palettes.get_refusal(palette_id, entry)
	if not refusal.is_empty():
		hud.show_notice(refusal)
		return
	var item_id: int = int(entry[0])
	var item: ItemData = Assets.item(item_id)
	var data: Dictionary = entry[2] if entry.size() > 2 and entry[2] is Dictionary else { }
	var old_dye: Dictionary = Dye.of(data)
	if Palettes.picks_color(palette_id):
		_open_picker(palette_slot, palette_id, deco_slot, item_id, data)
		return
	var send_use: Callable = func() -> void:
		if not hud.exclusive_gate.begin(field.player_stats.hp > 0, STAMP_GATE_MS):
			return
		send(
			CashShopPackets.cash_shop(
				CashShopRules.Action.USE_PALETTE,
				{ "palette_slot": palette_slot, "deco_slot": deco_slot },
			)
		)
	if palette_id == Palettes.PALETTE_CLEANSER:
		var window: PaletteWindow = PaletteWindow.create(true)
		window.show_change(item_id, field.player.look if field.player != null else [], old_dye, { })
		window.confirmed.connect(send_use)
		hud.show_modal(window)
		return
	var palette: ItemData = Assets.item(palette_id)
	var question: String = PaletteWindow.ITEM_NAME % [
		PaletteWindow.get_part_name(item_id),
		item.item_name if item != null else "",
	] + "\r\n\r\n" + PALETTE_QUESTION % (palette.item_name if palette != null else "")
	var ask: Callable = func() -> void:
		hud.ask_yes_no(question, send_use)
	if old_dye.is_empty():
		ask.call()
	else:
		hud.ask_yes_no(PALETTE_REDYE, ask)


## The picker window for a palette whose color the player chooses: its Yes sends the color and the mode, which
## say which of the item's two dyes it replaces.
func _open_picker(palette_slot: int, palette_id: int, deco_slot: int, item_id: int, data: Dictionary) -> void:
	var window: PalettePickerWindow = PalettePickerWindow.create()
	window.ask_handler = func(question: String, yes: Callable) -> void: hud.ask_yes_no(question, yes)
	window.notice_handler = func(text: String) -> void: hud.show_notice(text)
	window.modal_handler = func(dialog: Control) -> void: hud.show_modal(dialog)
	window.picked.connect(
		func(dye: Dictionary, mode: int) -> void:
			if not hud.exclusive_gate.begin(field.player_stats.hp > 0, STAMP_GATE_MS):
				return
			send(
				CashShopPackets.cash_shop(
					CashShopRules.Action.PICK_PALETTE_COLOR,
					{ "palette_slot": palette_slot, "deco_slot": deco_slot, "mode": mode, "dye": dye },
				)
			),
	)
	hud.show_modal(window)
	window.open(
		palette_id,
		item_id,
		data,
		field.player.look if field.player != null else [],
		func(question: String, yes: Callable, no: Callable) -> void: hud.ask_yes_no(question, yes, no),
	)


## The palette's result: SP 6185 in chat; the Mystery Palette's window with the old and new dye, the Cleanser's
## notice.
func _show_palette_result(message: Dictionary) -> void:
	var item_id: int = int(message.get("item_id", 0))
	var item: ItemData = Assets.item(item_id)
	var part: String = PaletteWindow.get_part_name(item_id)
	var item_name: String = item.item_name if item != null else ""
	hud.chat_log.add_line(PALETTE_CHANGED % [part, item_name], ChatType.SYSTEM)
	var palette_id: int = int(message.get("palette_id", 0))
	if palette_id == Palettes.PALETTE_CLEANSER:
		hud.show_notice(PaletteWindow.ITEM_NAME % [part, item_name] + "\r\n" + CLEANSED)
		return
	# A picked color was already shown in the picker confirm dialog, so only the chat line follows it.
	if Palettes.picks_color(palette_id):
		return
	var window: PaletteWindow = PaletteWindow.create(false)
	window.show_change(
		item_id,
		field.player.look if field.player != null else [],
		message.get("old", { }),
		message.get("new", { }),
	)
	hud.show_modal(window)


## A crate double-clicked in Cash slot [param slot]: the use dialog.
func use_crate(slot: int, item_id: int) -> void:
	if _crate_pending or is_instance_valid(_crate_window):
		return
	var dialog: CrateUseDialog = CrateUseDialog.create()
	dialog.show_crate(item_id, _count_owned(item_id))
	dialog.draw_requested.connect(
		func(count: int) -> void:
			_open_crates(slot, item_id, count),
	)
	hud.show_modal(dialog)


func _count_owned(item_id: int) -> int:
	var owned: int = 0
	for entry: Variant in (field.inventory.get(ItemData.Tab.CASH, { }) as Dictionary).values():
		if int((entry as Array)[0]) == item_id:
			owned += int(entry[1])
	return owned


## Asks the server to open [param count] crates of [param item_id] (the stack in [param slot] first; another
## stack when it's gone); each needs a free Deco slot (SP 1253).
func _open_crates(slot: int, item_id: int, count: int) -> void:
	if _crate_pending:
		return
	var cash: Dictionary = field.inventory.get(ItemData.Tab.CASH, { })
	if int((cash.get(slot, [0]) as Array)[0]) != item_id:
		slot = 0
		var slots: Array = cash.keys().filter(
			func(other: Variant) -> bool:
				return int(other) > 0 and int((cash[other] as Array)[0]) == item_id,
		)
		slots.sort()
		if slots.is_empty():
			return
		slot = int(slots[0])
	var deco: Dictionary = field.inventory.get(ItemData.Tab.DECO, { })
	var free: int = 0
	for deco_slot: int in range(1, ItemWindow.get_slot_count(ItemData.Tab.DECO) + 1):
		if not deco.has(deco_slot):
			free += 1
	if free < count:
		hud.show_notice(DECO_FULL % count)
		return
	_crate_pending = true
	send(CashShopPackets.cash_shop(CashShopRules.Action.OPEN_CRATE, { "slot": slot, "count": count }))
	_open_slot = slot


## "Successfully purchased %s. Would you like to use it now?": the crates open from the locker.
func _ask_use_bought(crate_id: int) -> void:
	var dialog: CrateUseDialog = CrateUseDialog.create()
	dialog.show_crate(crate_id, _count_in_locker(crate_id), true)
	dialog.draw_requested.connect(
		func(count: int) -> void:
			_open_in_locker(crate_id, count),
	)
	hud.show_modal(dialog)


func _count_in_locker(crate_id: int) -> int:
	var owned: int = 0
	for record: Variant in locker:
		if int((record as Dictionary).get("item_id", 0)) == crate_id:
			owned += int(record.get("count", 1))
	return owned


## Opens [param count] crates of [param crate_id] from the locker (in the shop).
func _open_in_locker(crate_id: int, count: int) -> void:
	if _crate_pending:
		return
	for record: Variant in locker:
		if int((record as Dictionary).get("item_id", 0)) == crate_id:
			_crate_pending = true
			send(
				CashShopPackets.cash_shop(
					CashShopRules.Action.OPEN_CRATE,
					{ "serial": int(record["serial"]), "count": count },
				)
			)
			return


## The opened crates' items: the result window (opened once, the BGM muted until it closes).
func _show_crate_result(crate_id: int, items: Array, left: int) -> void:
	_crate_pending = false
	if not is_instance_valid(_crate_window):
		_crate_window = CrateResultWindow.create()
		_crate_window.draw_requested.connect(
			func(count: int) -> void:
				if is_open():
					_open_in_locker(crate_id, count)
				else:
					_open_crates(_open_slot, crate_id, count),
		)
		_crate_window.tree_exiting.connect(
			func() -> void:
				field.bgm.set_muted(false, BGM_BACK_MS),
		)
		field.bgm.set_muted(true)
		hud.show_modal(_crate_window)
	_crate_window.show_result(crate_id, items, left)


## Esc in the shop: asks before leaving.
func ask_leave() -> void:
	hud.ask_yes_no(LEAVE_QUESTION, leave)


## Leaves at once, or, while a shop request is pending, when it is answered or 30 s later (login-and-channels.md
## "Cash Shop" 5; the 30 s count from the leave rather than from the request, M).
func leave() -> void:
	if not is_open() or _leave_queued:
		return
	if not _is_request_pending():
		_send_leave()
		return
	_leave_queued = true
	field.get_tree().create_timer(LEAVE_WAIT_MS / 1000.0).timeout.connect(_leave_queued_now)


## Whether a Cash Shop request waits for its answer (a purchase, a crate, a locker move).
func _is_request_pending() -> bool:
	return _waiting or _crate_pending or _locker_pending


func _leave_queued_now() -> void:
	if _leave_queued and is_open():
		_leave_queued = false
		_send_leave()


## Asks to leave; the shop's music fades out with the screen (live), and the map's starts on arrival.
func _send_leave() -> void:
	field.bgm.play("", int(Field.FADE_OUT_MS))
	send(CashShopPackets.cash_shop(CashShopRules.Action.LEAVE))


func _open() -> void:
	var presence: DiscordPresenceNode = DiscordPresenceNode.of(field)
	if presence != null:
		presence.set_cash_shop(true)
	hud.exclusive_gate.clear()
	stage = CashShopStage.create()
	if stage == null:
		return
	stage.leave_requested.connect(leave)
	stage.balance_requested.connect(
		func() -> void:
			# "Check Cash" asks at most once per 60 s (login-and-channels.md 7, Cash Shop 2; audit CASH-13).
			var now: int = Time.get_ticks_msec()
			if now - _last_balance_ms >= BALANCE_GAP_MS:
				_last_balance_ms = now
				send(CashShopPackets.cash_shop(CashShopRules.Action.BALANCE)),
	)
	stage.buy_requested.connect(
		func(sn: int) -> void:
			_check_out([sn]),
	)
	stage.guide_requested.connect(
		func() -> void:
			hud.show_cash_shop_dialog(CashShopGuide.create()),
	)
	stage.detail_requested.connect(_show_detail)
	stage.cart_buy_requested.connect(_check_out)
	stage.to_inventory_requested.connect(
		func(serials: Array[int]) -> void:
			_queue_locker(
				serials.map(
					func(serial: int) -> Dictionary:
						return { "kind": CashShopRules.Action.TO_INVENTORY, "serial": serial },
				)
			),
	)
	stage.to_locker_requested.connect(
		func(slots: Array[Vector2i]) -> void:
			_queue_locker(
				slots.map(
					func(at: Vector2i) -> Dictionary:
						return { "kind": CashShopRules.Action.TO_LOCKER, "tab": at.x, "slot": at.y },
				)
			),
	)
	stage.delete_requested.connect(
		func(serials: Array[int]) -> void:
			_queue_locker(
				serials.map(
					func(serial: int) -> Dictionary:
						return { "kind": CashShopRules.Action.DELETE, "serial": serial },
				)
			),
	)
	stage.get_inventory = func() -> Dictionary:
		return field.inventory
	stage.get_buy_left = _get_buy_left
	stage.get_available_at = func(sn: int) -> int:
		var catalog: CashShopData = CashShopData.get_catalog()
		var commodity: Dictionary = catalog.commodities.get(sn, { }) if catalog != null else { }
		var at: int = CashShopRules.get_available_at(field.quests.records.ex, commodity)
		return at if at > int(Time.get_unix_time_from_system()) else 0
	stage.get_look = func() -> Array:
		return field.player.look if field.player != null else []
	stage.get_stats = func() -> CharacterStats:
		return field.player_stats
	stage.get_tag_style = func() -> int:
		return field.player.get_ring_value("nameTag") if field.player != null else 0
	stage.get_balloon_style = func() -> int:
		return field.player.get_ring_value("chatBalloon") if field.player != null else 0
	stage.get_pet = func() -> int:
		return field.pet_client.local_view.pet_id if field.pet_client != null and field.pet_client.has_pet() else 0
	field.set_world_hidden(true)
	hud.show_cash_shop(stage)
	stage.set_points(points)
	stage.set_mesos(field.player_stats.meso)
	stage.set_locker(locker)


func _close() -> void:
	var presence: DiscordPresenceNode = DiscordPresenceNode.of(field)
	if presence != null:
		presence.set_cash_shop(false)
	hud.close_cash_shop()
	stage = null
	_leave_queued = false
	_queue.clear()
	field.set_world_hidden(false)


## An entry's details button: a package's contents ([CashShopPackageDialog]), or a color coupon's choices in the
## NPC style dialog ([BeautyChoiceDialog] in its shop mode, NPC 9010000; SP 748 / 745 / 746 / 750; your look
## without the weapon, the pool for your gender minus your current one, a preview only).
func _show_detail(sn: int) -> void:
	var catalog: CashShopData = CashShopData.get_catalog()
	var item_id: int = int((catalog.commodities.get(sn, { }) as Dictionary).get("ItemId", 0))
	var kind: String = Beauty.get_kind(item_id)
	if kind in [Beauty.HAIR_COLOR, Beauty.EYE_COLOR, Beauty.SKIN] and field.player != null:
		var look: Array = field.player.look.filter(
			func(entry: Array) -> bool:
				return entry[0] != "Weapon",
		)
		var appearance: Dictionary = { }
		for entry: Array in field.player.look:
			if entry[0] == "Hair":
				appearance["hair"] = int(entry[1])
			elif entry[0] == "Face":
				appearance["face"] = int(entry[1])
			elif int(entry[1]) >= AvatarLook.BODY_ID and int(entry[1]) < AvatarLook.BODY_ID + 100:
				appearance["skin"] = int(entry[1]) - AvatarLook.BODY_ID
		var choices: Array[int] = Beauty.get_choices(item_id, appearance, field.player_stats.gender)
		var item: ItemData = Assets.item(item_id)
		var text: String = COUPON_TEXTS.get(item_id, COUPON_TEXTS.get(kind, ""))
		if text.contains("%s"):
			text = text % (item.item_name if item != null else "")
		var dialog: BeautyChoiceDialog = BeautyChoiceDialog.create(COUPON_NPC, text, kind, choices, look)
		dialog.shop = true
		hud.show_cash_shop_dialog(dialog)
		return
	if catalog.is_package(item_id):
		var dialog: CashShopPackageDialog = CashShopPackageDialog.create()
		dialog.show_package(item_id, catalog)
		hud.show_cash_shop_dialog(dialog)


## A notice over the Cash Shop, drawn in its view like its other dialogs.
func _show_shop_notice(text: String) -> void:
	if stage == null:
		hud.show_notice(text)
		return
	var notice: NoticeDialog = NoticeDialog.show_text(text)
	hud.show_cash_shop_dialog(notice)
	# The notice sound, as the HUD's own notices play (audio.md 11).
	Sfx.play(notice, "UI/DlgNotice")


## The check-out for [param sns]; its Buy sends the units.
func _check_out(sns: Array[int]) -> void:
	if sns.is_empty():
		return
	# Too few points for one of each refuses at once, before the check-out (live 2026-10-29).
	var shop_catalog: CashShopData = CashShopData.get_catalog()
	var least: int = 0
	for sn: int in sns:
		var commodity: Dictionary = shop_catalog.commodities.get(sn, { }) if shop_catalog != null else { }
		least += int(commodity.get("Price", 0))
	if least > points:
		_show_shop_notice(NOT_ENOUGH)
		return
	var dialog: CashShopCheckout = CashShopCheckout.create()
	dialog.show_items(sns)
	dialog.bought.connect(
		func(counts: Dictionary) -> void:
			var catalog: CashShopData = CashShopData.get_catalog()
			var total: int = 0
			for sn: Variant in counts:
				total += int((catalog.commodities.get(sn, { }) as Dictionary).get("Price", 0)) * int(counts[sn])
			if total > points:
				_show_shop_notice(NOT_ENOUGH)
				return
			for sn: Variant in counts:
				if CashShopRules.is_cooling_down(
					field.quests.records.ex,
					catalog.commodities.get(sn, { }),
					int(Time.get_unix_time_from_system()),
				):
					hud.show_notice(ONCE_A_MONTH)
					return
			var send_batch: Callable = func() -> void:
				_queue.clear()
				for sn: Variant in counts:
					for unit: int in int(counts[sn]):
						_queue.append(int(sn))
				_bought = 0
				_failed = 0
				_waiting = false
				_send_next()
			var expiring: bool = counts.keys().any(
				func(sn: Variant) -> bool:
					return int((catalog.commodities.get(sn, { }) as Dictionary).get("Period", 0)) > 0,
			)
			if expiring:
				hud.ask_yes_no(PERIOD_QUESTION, send_batch)
			else:
				send_batch.call(),
	)
	hud.show_cash_shop_dialog(dialog)


## The next unit of the batch, or its end message.
func _send_next() -> void:
	if _waiting:
		_waiting = false
	if _queue.is_empty():
		if _bought + _failed > 0:
			# A crate bought on its own asks to be used now (items.md 6; the CashShop_USE_N dialog).
			if _failed == 0 and _bought_crate > 0 and stage != null:
				_ask_use_bought(_bought_crate)
			else:
				hud.show_notice(ALL_BOUGHT if _failed == 0 else (SOME_BOUGHT if _bought > 0 else NONE_BOUGHT))
			_bought = 0
			_failed = 0
		_bought_crate = 0
		return
	_waiting = true
	send(CashShopPackets.cash_shop(CashShopRules.Action.BUY, { "sn": _queue.pop_front() }))


## How many more of commodity [param sn] the account may buy (−1: no limit); a limited one counts 0 until the
## server answers, and is asked the first time (login-and-channels.md 7 "Purchase limits").
func _get_buy_left(sn: int) -> int:
	var catalog: CashShopData = CashShopData.get_catalog()
	var commodity: Dictionary = catalog.commodities.get(sn, { }) if catalog != null else { }
	var kind: CashShopRules.LimitKind = CashShopRules.get_limit_kind(commodity)
	# A record's count is always known (the character's QuestEx).
	if kind == CashShopRules.LimitKind.WORLD or kind == CashShopRules.LimitKind.CHARACTER:
		return CashShopRules.get_record_left(field.quests.records.ex, commodity)
	if kind != CashShopRules.LimitKind.ACCOUNT:
		return -1
	if not _bought_counts.has(sn):
		if not _asked_counts.has(sn):
			_asked_counts[sn] = true
			send(CashShopPackets.cash_shop(CashShopRules.Action.BOUGHT_COUNT, { "sn": sn }))
		return 0
	return maxi(int(commodity.get("LimitMax", 1)) - _bought_counts[sn], 0)


## Queues one press's locker [param requests] (none while another is pending) and sends the first.
func _queue_locker(requests: Array) -> void:
	# A press while a request is pending does nothing (login-and-channels.md 7, locker panels; audit CASH-12); one
	# press's selection goes out one request after another.
	if _locker_pending or not _locker_queue.is_empty():
		return
	for request: Variant in requests:
		_locker_queue.append(request)
	_next_locker()


## Sends the next queued locker request after its client checks; a refusal (a notice) drops the rest.
func _next_locker() -> void:
	if _locker_pending or _locker_queue.is_empty():
		return
	var request: Dictionary = _locker_queue.pop_front()
	var refusal: String = ""
	var fields: Dictionary = { }
	match int(request["kind"]):
		CashShopRules.Action.TO_INVENTORY:
			var slot: int = _free_slot_for(int(request["serial"]))
			if slot == 0:
				refusal = INVENTORY_FULL
			fields = { "serial": int(request["serial"]), "slot": slot }
		CashShopRules.Action.TO_LOCKER:
			var tab: int = int(request["tab"])
			var entry: Array = (field.inventory.get(tab, { }) as Dictionary).get(int(request["slot"]), [])
			var item: ItemData = Assets.item(int(entry[0])) if not entry.is_empty() else null
			if item == null:
				_next_locker()
				return
			if int(item.info.get("noMoveToLocker", 0)) != 0:
				refusal = CANNOT_MOVE
			elif (
				Pets.is_pet(item.id) and field.pet_client != null and field.pet_client.has_pet()
				and field.pet_client.slot == int(request["slot"])
			):
				refusal = PET_EQUIPPED
			fields = { "tab": tab, "slot": int(request["slot"]) }
		_:
			fields = { "serial": int(request["serial"]) }
	if not refusal.is_empty():
		_locker_queue.clear()
		hud.show_notice(refusal)
		return
	_locker_pending = true
	send(CashShopPackets.cash_shop(int(request["kind"]), fields))


## The first free slot of locker record [param serial]'s item tab (0 when full or the record is gone).
func _free_slot_for(serial: int) -> int:
	for record: Dictionary in locker:
		if int(record.get("serial", 0)) != serial:
			continue
		var tab: int = ItemData.get_tab(int(record["item_id"]))
		var slots: Dictionary = field.inventory.get(tab, { })
		for slot: int in range(1, ItemWindow.get_slot_count(tab) + 1):
			if not slots.has(slot):
				return slot
		return 0
	return 0
