## The client-side Field talking to NPCs on the in-memory server: the NPC
## Chat key next to an NPC sends its talk request, the server's script dialog
## opens in the HUD's NPC dialog, and the dialog's buttons send the answers
## (npcs.md "Talking", "Script dialogs"): the Henesys cab, a String-talk NPC,
## Raymond's shop (buying) and Mr. Lee's storage (deposit and withdraw).
extends "res://test/fixtures/cw_test.gd"

const ClientFixture := preload("res://test/integration/client/client_helpers.gd")
const Helpers := preload("res://test/integration/client/hud_helpers.gd")
const RED_POTION: int = 2000000

var client: ClientFixture
var _saved_dialog_position: Variant


func before_each() -> void:
	_saved_dialog_position = NpcDialog.saved_position
	NpcDialog.saved_position = null
	client = ClientFixture.new(self)


func after_each() -> void:
	client.free_field()
	NpcDialog.saved_position = _saved_dialog_position


func _start(map_id: int, meso: int = 0, level: int = 10) -> void:
	var stats: CharacterStats = ServerHarness.make_stats("Hero", level)
	stats.meso = meso
	await client.start("Hero", map_id, stats)


## The open dialog as [type, buttons, text].
func _dialog() -> Array:
	if not client.field.hud.is_npc_dialog_open():
		return []
	return [
		client.field.hud.npc_dialog.type,
		Array(Helpers.dialog_buttons(client)),
		Helpers.dialog_text(client),
	]


func test_cab_greeting_opens_from_the_npc_chat_key() -> void:
	await _start(Helpers.HENESYS, 1000)
	assert_true(Helpers.chat_with(client, Helpers.CAB), "a dialog opened")
	var talks: Array[Dictionary] = client.sent_with_op(Packet.NPC_TALK)
	assert_eq(talks.size(), 1)
	assert_eq(int(talks[0]["npc_id"]), Helpers.CAB)
	var dialog: NpcDialog = client.field.hud.npc_dialog
	assert_eq(dialog.type, NpcDialogs.SAY)
	assert_eq(Helpers.dialog_buttons(client), PackedStringArray(["Next", "Close"]))
	assert_snapshot("client/hud/cab_greeting", Helpers.dialog_text(client))


## Next, the menu's first destination and Yes: the fare (a tenth for a
## Beginner) is paid and the character rides to Lith Harbor.
func test_cab_ride_answers_each_dialog_and_travels() -> void:
	await _start(Helpers.HENESYS, 1000)
	Helpers.chat_with(client, Helpers.CAB)
	var from: int = client.sent.size()
	var shown: Array = [_dialog()]
	Helpers.press(client, "Next")
	shown.append(_dialog())
	assert_eq(client.field.hud.npc_dialog.type, NpcDialogs.ASK_MENU)
	Helpers.choose(client, 0)
	shown.append(_dialog())
	assert_eq(client.field.hud.npc_dialog.type, NpcDialogs.YES_NO)
	assert_eq(Helpers.dialog_buttons(client), PackedStringArray(["Close", "Yes", "No"]))
	Helpers.press(client, "Yes")
	assert_snapshot("client/hud/cab_ride_dialogs", shown)
	assert_eq(
		Helpers.dialog_replies(client, from),
		[
			[NpcDialogs.SAY, NpcDialogs.NEXT],
			[NpcDialogs.ASK_MENU, 0],
			[NpcDialogs.YES_NO, NpcDialogs.YES],
		],
	)
	var arrived: bool = false
	for attempt: int in 60:
		client.step(5)
		await wait_process_frames(2)
		if client.field.map_id == Helpers.LITH_HARBOR:
			arrived = true
			break
	assert_true(arrived, "the cab took the character to Lith Harbor")
	assert_eq(client.field.player_stats.meso, 920, "800 / 10 paid")
	assert_false(client.field.hud.is_npc_dialog_open())


## No: the driver's parting line (a last Say with Next, as live), which Next closes.
func test_cab_no_says_goodbye_and_next_closes() -> void:
	await _start(Helpers.HENESYS, 1000)
	Helpers.chat_with(client, Helpers.CAB)
	Helpers.press(client, "Next")
	Helpers.choose(client, 0)
	var from: int = client.sent.size()
	Helpers.press(client, "No")
	var parting: Array = _dialog()
	assert_eq(parting[0], NpcDialogs.SAY)
	assert_eq(parting[1], ["Next", "Close"])
	assert_string_contains(str(parting[2]), "There's a lot to see in this town")
	Helpers.press(client, "Next")
	assert_eq(
		Helpers.dialog_replies(client, from),
		[[NpcDialogs.YES_NO, NpcDialogs.NO], [NpcDialogs.SAY, NpcDialogs.NEXT]],
	)
	assert_false(client.field.hud.is_npc_dialog_open())
	assert_eq(client.field.player_stats.meso, 1000)
	assert_eq(client.field.map_id, Helpers.HENESYS)
	assert_null(Helpers.own_session(client).character.conversation)


## The close button answers with no value: the dialog closes and the server
## ends the conversation; the next NPC Chat key talks again.
func test_closing_the_dialog_ends_the_conversation() -> void:
	await _start(Helpers.HENESYS, 1000)
	Helpers.chat_with(client, Helpers.CAB)
	var from: int = client.sent.size()
	Helpers.press(client, "Close")
	assert_eq(Helpers.dialog_replies(client, from), [[NpcDialogs.SAY, null]])
	assert_false(client.field.hud.is_npc_dialog_open())
	assert_null(Helpers.own_session(client).character.conversation)
	assert_true(Helpers.chat_with(client, Helpers.CAB), "talks again")
	assert_eq(client.sent_with_op(Packet.NPC_TALK).size(), 2)


## Peter's String talk: his one line in a Say with OK; OK ends it.
func test_string_talk_npc_shows_its_line() -> void:
	await _start(Helpers.MUSHROOM_EAST, 0, 1)
	assert_true(Helpers.chat_with(client, Helpers.PETER))
	var shown: Array = _dialog()
	assert_eq(shown[0], NpcDialogs.SAY)
	assert_true(str(shown[2]).begins_with("[TODO_DIALOG] "), str(shown[2]))
	assert_snapshot("client/hud/peter_line", shown)
	var from: int = client.sent.size()
	Helpers.press(client, str((shown[1] as Array)[0]))
	assert_eq(Helpers.dialog_replies(client, from), [[NpcDialogs.SAY, NpcDialogs.NEXT]])
	assert_false(client.field.hud.is_npc_dialog_open())
	assert_null(Helpers.own_session(client).character.conversation)


## A second dialog arriving while one is open is ignored (npcs.md "Script
## dialogs" 1).
func test_second_dialog_while_one_is_open_is_ignored() -> void:
	await _start(Helpers.HENESYS, 1000)
	Helpers.chat_with(client, Helpers.CAB)
	var first: NpcDialog = client.field.hud.npc_dialog
	Helpers.own_session(client).send_to_client(
		NpcPackets.npc_dialog(Helpers.CAB, NpcDialogs.SAY, "Another line", { })
	)
	client.step(3)
	assert_same(client.field.hud.npc_dialog, first)
	assert_eq(Helpers.hud_nodes(client, "NpcDialog").size(), 1)


func test_shop_opens_with_its_goods() -> void:
	await _start(Helpers.TOWN_HALL, 5000)
	assert_true(Helpers.chat_with(client, Helpers.RAYMOND))
	assert_eq(int(client.sent_with_op(Packet.NPC_TALK)[0]["npc_id"]), Helpers.RAYMOND)
	var shop := client.field.hud.trade_window as ShopWindow
	assert_not_null(shop, "the shop window")
	assert_eq(shop.npc_id, Helpers.RAYMOND)
	assert_true(shop.is_visible_in_tree())
	assert_snapshot("client/hud/raymond_goods", shop.goods)
	# The window repaints on the next frame.
	await wait_process_frames(2)
	assert_true(
		Helpers.texts_of(shop).has(TextFormat.group_digits(5000)),
		"the shop shows the mesos: %s" % Helpers.texts_of(shop),
	)
	assert_false(client.field.hud.is_npc_dialog_open())


## Buying the first good: the buy request goes out, the item reaches the
## inventory and the item window, the price leaves the mesos.
func test_buying_puts_the_item_in_the_item_window() -> void:
	await _start(Helpers.TOWN_HALL, 5000)
	Helpers.chat_with(client, Helpers.RAYMOND)
	var shop := client.field.hud.trade_window as ShopWindow
	# The first goods are for Henesys' citizens only.
	var index: int = _first_open_good(shop)
	var good: Dictionary = shop.goods[index]
	var item_id: int = int(good["item_id"])
	client.field.hud.toggle_item_window()
	shop.buy_requested.emit(index, item_id, 1)
	client.step(3)
	var buys: Array[Dictionary] = client.sent_with_op(Packet.SHOP_REQUEST)
	assert_eq(buys.size(), 1)
	assert_eq(int(buys[0]["type"]), ShopPackets.BUY)
	assert_eq(int(buys[0]["item_id"]), item_id)
	assert_eq(int(buys[0]["quantity"]), 1)
	assert_eq(Helpers.count_item(client, item_id), 1)
	var meso: int = client.field.player_stats.meso
	assert_eq(meso, 5000 - int(good["price"]))
	await wait_process_frames(2)
	var item_window: ItemWindow = client.field.hud.item_window
	item_window.select_tab(ItemData.get_tab(item_id))
	await wait_process_frames(2)
	assert_true(
		Helpers.texts_of(item_window).has(TextFormat.group_digits(meso)),
		"the item window's mesos %d: %s" % [meso, Helpers.texts_of(item_window)],
	)
	assert_true(
		Helpers.texts_of(shop).has(TextFormat.group_digits(meso)),
		"the shop's mesos follow",
	)


## The index of the shop's first good anyone may buy.
func _first_open_good(shop: ShopWindow) -> int:
	for index: int in shop.goods.size():
		if not (shop.goods[index] as Dictionary).has("locked_town"):
			return index
	return -1


func test_closing_the_shop_tells_the_server() -> void:
	await _start(Helpers.TOWN_HALL, 5000)
	Helpers.chat_with(client, Helpers.RAYMOND)
	var shop := client.field.hud.trade_window as ShopWindow
	shop.close_requested.emit()
	client.step(3)
	await wait_process_frames(1)
	var requests: Array[Dictionary] = client.sent_with_op(Packet.SHOP_REQUEST)
	assert_eq(requests.size(), 1)
	assert_eq(requests[0], ShopPackets.shop_close())
	assert_false(client.field.hud.is_trade_window_open())


func _slot_of(tab: int, item_id: int) -> int:
	var slots: Dictionary = client.field.inventory.get(tab, { })
	for slot: Variant in slots:
		if int(slot) > 0 and int(slots[slot][0]) == item_id:
			return int(slot)
	return 0


## Mr. Lee's storage: 4 potions in (the put fee paid), then 1 back out (the
## get fee); the window shows what is stored.
func test_storage_deposit_and_withdraw_round_trip() -> void:
	await _start(Helpers.PARK, 10000)
	Helpers.make_item(client, RED_POTION, 10)
	assert_eq(Helpers.count_item(client, RED_POTION), 10)
	assert_true(Helpers.chat_with(client, Helpers.MR_LEE))
	var storage := client.field.hud.trade_window as StorageWindow
	assert_not_null(storage, "the storage window")
	assert_eq(storage.npc_id, Helpers.MR_LEE)
	assert_eq(storage.stored_mesos, 0)
	var slot: int = _slot_of(ItemData.Tab.USE, RED_POTION)
	storage.put_requested.emit(ItemData.Tab.USE, slot, RED_POTION, 4)
	client.step(3)
	assert_eq(Helpers.count_item(client, RED_POTION), 6)
	var stored: Array = storage.stored.get(ItemData.Tab.USE, [])
	assert_eq(stored.size(), 1, "one stored stack")
	var after_put: int = client.field.player_stats.meso
	storage.get_requested.emit(ItemData.Tab.USE, 0, 1)
	client.step(3)
	var requests: Array[Dictionary] = client.sent_with_op(Packet.STORAGE_REQUEST)
	assert_eq(
		requests.map(
			func(message: Dictionary) -> int:
				return int(message["type"]),
		),
		[StoragePackets.PUT, StoragePackets.GET],
	)
	assert_eq(Helpers.count_item(client, RED_POTION), 7)
	assert_snapshot(
		"client/hud/storage_round_trip",
		{ "stored": storage.stored, "mesos": [10000, after_put, client.field.player_stats.meso] },
	)
	storage.close_requested.emit()
	client.step(3)
	assert_false(client.field.hud.is_trade_window_open())
	assert_eq(
		int(client.sent_with_op(Packet.STORAGE_REQUEST)[-1]["type"]),
		int(StoragePackets.storage_close()["type"]),
	)
