## The map's NPCs on the client (npcs.md "Talking"): their idle and citizen lines in balloons, the NPC under the cursor,
## talking by click or by the NPC Chat key (with their reaches and throttles), the server's script dialogs (the
## salon's style choices and the citizenship contract included), and NPC shops and storage.
class_name NpcClient
extends FieldClient

## Chat balloon style NPCs speak in (0x6D271F).
const NPC_BALLOON_STYLE: String = "npc"
## How near the local character must be to hear an NPC's citizen lines (npcs.md 5).
const CITIZEN_LINE_RANGE: float = 200.0
## Talking (npcs.md "Talking" 1-2; a single click talks in CW, live): the click reach (√(1166² + 966²)), the NPC
## Chat key's reach, and the throttles.
const NPC_CLICK_RANGE: int = 1514
const NPC_KEY_RANGE: float = 200.0
## A click talks at most this often; the NPC Chat key at most every [constant NPC_KEY_GAP_MS].
const NPC_CLICK_GAP_MS: int = 200
const NPC_KEY_GAP_MS: int = 500
const PORTABLE_STORAGE_CLOSE: String = (
	"Once closed, Portable Storage cannot be\nused again until the cooldown has\n"
	+ "passed.\nAre you sure you want to close it?"
)

## When a click / the NPC Chat key last talked to an NPC (field ms).
var _npc_click_ms: int = -NPC_CLICK_GAP_MS
var _npc_key_ms: int = -NPC_KEY_GAP_MS
## The open citizenship contract, if any.
var _contract: CitizenshipContractWindow


func register(router: MessageRouter) -> void:
	router.on(Packet.NPC_DIALOG, _show_npc_dialog)
	router.on(Packet.SHOP_OPEN, _open_shop)
	router.on(Packet.SHOP_RESULT, _on_shop_result)
	router.on(Packet.STORAGE_RESULT, _on_storage_result)


## The cursor's NPC hover and the NPC Chat key.
func bind_hud() -> void:
	GameCursor.world_hover = _is_npc_under
	hud.key_router.npc_chat_handler = _talk_to_nearest_npc


## Shows [param text] in a balloon over [param npc]'s current frame, unless its last balloon is still up (the
## client's balloon ignores new text while it shows, 0x48A935).
func on_npc_spoke(text: String, npc: Npc) -> void:
	# An NPC with a quest icon over it doesn't speak its idle lines (live).
	if is_instance_valid(npc.chat_balloon) or npc.has_node(^"QuestIcon"):
		return
	npc.chat_balloon = ChatBalloon.show_over(
		field.chat_balloon_layer,
		Assets.chat_balloon(NPC_BALLOON_STYLE),
		text,
		npc,
		Vector2i(0, -npc.get_frame_top()),
	)


## A random line of [param npc]'s citizen set for the local character's town and grade, when they are within
## [constant CITIZEN_LINE_RANGE] px (npcs.md 5; the distance from the feet, assumed); "" otherwise. "/name", "/town"
## and "/grade" become the character's name, town and grade.
func get_citizen_line(npc: Npc) -> String:
	if field.player == null or npc.global_position.distance_to(field.player.global_position) > CITIZEN_LINE_RANGE:
		return ""
	var npc_data: NpcData = Assets.npc(npc.template_id)
	var text: String = field.quests.records.ex.get(Citizenship.RECORD, "")
	var town: int = Citizenship.get_active_town(text)
	var grade: int = Citizenship.get_active_grade(text)
	if npc_data == null or town == 0:
		return ""
	for speech_set: Dictionary in npc_data.citizen_speeches:
		var lines: PackedStringArray = speech_set.get("lines", PackedStringArray())
		if int(speech_set.get("town", 0)) == town and int(speech_set.get("grade", 0)) == grade and not lines.is_empty():
			return lines[randi() % lines.size()] \
					.replace("/name", field.player.stats.character_name) \
					.replace("/town", Citizenship.TOWN_NAMES[town]) \
					.replace("/grade", Citizenship.get_grade_name(grade))
	return ""


## Whether an NPC is under the window pixel [param at] (the world view stretches over the whole window).
func _is_npc_under(at: Vector2) -> bool:
	return _npc_under(at) != null


## The NPC under the window pixel [param at], or null (the first placed wins).
func _npc_under(at: Vector2) -> Npc:
	var window_size: Vector2 = field.get_tree().root.get_visible_rect().size
	var view_size: Vector2 = field.get_viewport().get_visible_rect().size
	return npc_at(field.get_viewport().get_canvas_transform().affine_inverse() * (at * view_size / window_size))


## The NPC covering world point [param point], or null (the first placed wins).
func npc_at(point: Vector2) -> Npc:
	for npc: Npc in field.npcs:
		if is_instance_valid(npc) and npc.covers(point):
			return npc
	return null


## A click on [param npc] (npcs.md "Talking" 1-2): within reach ((int) distance < [constant NPC_CLICK_RANGE]),
## not during an attack or skill, at most every [constant NPC_CLICK_GAP_MS] (counted from the last click that
## talked). Out of reach nothing shows.
func click_npc(npc: Npc) -> void:
	if (
		field.player == null or field.player.avatar.is_playing_once()
		or field.time_ms - _npc_click_ms < NPC_CLICK_GAP_MS
	):
		return
	var at := Vector2(field.player.controller.x, field.player.controller.y)
	if int(at.distance_to(npc.position)) >= NPC_CLICK_RANGE:
		return
	if _talk_to(npc):
		_npc_click_ms = field.time_ms


## The NPC Chat key (npcs.md "Talking" 1): the nearest NPC within [constant NPC_KEY_RANGE], not while an attack or
## skill animation plays (climbing is fine), at most every [constant NPC_KEY_GAP_MS], and not while an exclusive
## request is pending.
func _talk_to_nearest_npc() -> void:
	if (
		field.player == null or field.player.avatar.is_playing_once()
		or field.time_ms - _npc_key_ms < NPC_KEY_GAP_MS or hud.exclusive_gate.pending
	):
		return
	if hud.status_bar != null and hud.status_bar.is_capturing_keys():
		return
	var at := Vector2(field.player.controller.x, field.player.controller.y)
	var nearest: Npc = null
	for npc: Npc in field.npcs:
		if not is_instance_valid(npc) or not npc.visible or npc.spawn_hidden:
			continue
		if nearest == null or at.distance_to(npc.position) < at.distance_to(nearest.position):
			nearest = npc
	if (
		nearest != null
		and Vector2(field.player.controller.x, field.player.controller.y).distance_to(nearest.position) <= NPC_KEY_RANGE
		and _talk_to(nearest)
	):
		_npc_key_ms = field.time_ms


## Asks the server to talk to [param npc] (no dialog open); false when it wasn't asked. No dead check: the click path
## has none in CW, and the server refuses a dead character (npcs.md "Talking" 1).
func _talk_to(npc: Npc) -> bool:
	if field.player == null or field.connection == null or hud.is_npc_dialog_open():
		return false
	# A crafting tool opens the Crafting Journal on its tab; no NPC talk is sent (ui-windows.md 84).
	if field.crafting_client != null and field.crafting_client.open_tool(npc.template_id):
		return true
	# An NPC with quests opens its quest menu first (quests.md "Dialog flow").
	field.quest_client.refresh_context()
	if not field.quest_dialogs.talk(npc.template_id):
		# A shop waits for the general battle lock (login-and-channels.md "Channel change"; audit P56-09).
		if ShopTableData.is_shop(npc.template_id) and field.is_battle_locked():
			return true
		field.connection.send(
			NpcPackets.npc_talk(npc.template_id, int(field.player.controller.x), int(field.player.controller.y))
		)
	return true


## Shows the server's script dialog; the answer goes back to the script. Types 67-71 are the citizenship contract,
## 72 its result.
func _show_npc_dialog(message: Dictionary) -> void:
	var type: int = int(message["type"])
	# While a signed contract shows its stamp, the clerk's next dialog waits for the window to close (the user, live
	# 2026-10-28).
	if is_contract_closing() and type != NpcDialogs.CONTRACT_RESULT:
		await _contract.tree_exited
	_show_npc_dialog_now(message, type)


## Whether a signed citizenship contract still shows (its stamp plays, it closes 2 s later).
func is_contract_closing() -> bool:
	return is_instance_valid(_contract) and _contract.signed


## Waits until a signed contract has closed (at once without one).
func wait_for_contract() -> void:
	if is_contract_closing():
		await _contract.tree_exited


func _show_npc_dialog_now(message: Dictionary, type: int) -> void:
	if type >= Citizenship.CONTRACT_OATH and type <= Citizenship.CONTRACT_GRADE_UPDATE:
		_show_contract(message)
		return
	if type == NpcDialogs.STYLE_CHOICE or type == NpcDialogs.STYLE_RESULT:
		_show_beauty_dialog(message)
		return
	if type == NpcDialogs.CONTRACT_RESULT:
		if is_instance_valid(_contract):
			_contract.show_result(bool(message.get("success", false)))
		return
	var dialog := NpcDialog.create(
		int(message["npc_id"]),
		int(message["type"]),
		String(message["text"]),
		message,
		field.quest_client.get_dialog_context(),
	)
	hud.show_npc_dialog(
		dialog,
		func(answered_type: int, answer: Variant) -> void:
			send(NpcPackets.npc_dialog_reply(answered_type, answer)),
	)


## The salon's style choice or its result (items.md "Beauty" 3): the answer goes back to the script.
func _show_beauty_dialog(message: Dictionary) -> void:
	var type: int = int(message["type"])
	var reply: Callable = func(value: Variant) -> void:
		send(NpcPackets.npc_dialog_reply(type, value))
	if type == NpcDialogs.STYLE_CHOICE:
		var dialog := BeautyChoiceDialog.create(
			int(message["npc_id"]),
			str(message["text"]),
			str(message.get("kind", "")),
			message.get("styles", []),
			field.player.look if field.player != null else [],
		)
		dialog.answered.connect(reply)
		hud.show_dialog(dialog)
	else:
		var result := BeautyResultDialog.create(
			int(message["npc_id"]),
			str(message["text"]),
			message.get("before", []),
			message.get("after", []),
		)
		result.answered.connect(
			func(_confirmed: bool) -> void:
				reply.call(1),
		)
		hud.show_dialog(result)


func _show_contract(message: Dictionary) -> void:
	var type: int = int(message["type"])
	_contract = CitizenshipContractWindow.create(type)
	_contract.town = int(message.get("town", 0))
	_contract.old_town = int(message.get("old_town", 0))
	_contract.grade = int(message.get("grade", 0))
	_contract.fee = int(message.get("fee", 0))
	var clerk: NpcData = Assets.npc(int(message["npc_id"]))
	_contract.clerk_name = clerk.npc_name if clerk != null else ""
	_contract.answered.connect(
		func(accepted: bool) -> void:
			send(NpcPackets.npc_dialog_reply(type, 1 if accepted else 0)),
	)
	hud.show_dialog(_contract)


## Opens an NPC's shop (SHOP_OPEN): its window's requests go to the server, Exit closes it there too.
func _open_shop(message: Dictionary) -> void:
	var open := hud.trade_window as ShopWindow
	if open != null and open.npc_id == int(message["npc_id"]):
		open.set_lists(message["goods"], message.get("buy_back", []))
		return
	var shop: ShopWindow = ShopWindow.create()
	shop.npc_id = int(message["npc_id"])
	shop.goods = message["goods"]
	shop.buy_back = message.get("buy_back", [])
	shop.town_background = int(message.get("town_background", 0))
	shop.inventory = field.inventory
	shop.stats = field.player_stats
	shop.avatar_parts = field.player.avatar.parts if field.player != null else []
	shop.buy_requested.connect(
		func(index: int, item_id: int, quantity: int) -> void:
			field.connection.send(ShopPackets.shop_buy(index, item_id, quantity)),
	)
	shop.sell_requested.connect(
		func(tab: int, slot: int, item_id: int, quantity: int) -> void:
			field.connection.send(ShopPackets.shop_sell(tab, slot, item_id, quantity)),
	)
	shop.recharge_requested.connect(
		func(slot: int) -> void:
			field.connection.send(ShopPackets.shop_recharge(slot)),
	)
	shop.buy_back_requested.connect(
		func(index: int) -> void:
			field.connection.send(ShopPackets.shop_buy_back(index)),
	)
	shop.close_requested.connect(
		func() -> void:
			field.connection.send(ShopPackets.shop_close())
			hud.close_trade_window(),
	)
	hud.show_trade_window(shop)


## Opens storage (STORAGE_RESULT "open"): its window's requests go to the server, Exit closes it there too.
func _open_storage(message: Dictionary) -> void:
	var storage: StorageWindow = StorageWindow.create()
	storage.citizenship = field.quests.records.ex.get(Citizenship.RECORD, "")
	storage.inventory = field.inventory
	storage.stats = field.player_stats
	storage.avatar_parts = field.player.avatar.parts if field.player != null else []
	storage.set_contents(message)
	storage.get_requested.connect(
		func(tab: int, index: int, quantity: int) -> void:
			field.connection.send(StoragePackets.storage_get(tab, index, quantity)),
	)
	storage.put_requested.connect(
		func(tab: int, slot: int, item_id: int, quantity: int) -> void:
			field.connection.send(StoragePackets.storage_put(tab, slot, item_id, quantity)),
	)
	storage.sort_requested.connect(
		func() -> void:
			field.connection.send(StoragePackets.storage_sort()),
	)
	storage.mesos_requested.connect(
		func(amount: int) -> void:
			field.connection.send(StoragePackets.storage_mesos(amount)),
	)
	var close: Callable = func() -> void:
		field.connection.send(StoragePackets.storage_close())
		hud.close_trade_window()
	# Portable Storage asks first (SP 6263; Cancel keeps it open).
	storage.close_requested.connect(
		func() -> void:
			if storage.npc_id == StorageRules.PORTABLE_STORAGE_NPC:
				hud.ask_yes_no(PORTABLE_STORAGE_CLOSE, close)
			else:
				close.call(),
	)
	hud.show_trade_window(storage)


func _on_shop_result(message: Dictionary) -> void:
	var shop := hud.trade_window as ShopWindow
	if shop != null:
		shop.show_result(int(message["code"]), int(message.get("level", 0)))


func _on_storage_result(message: Dictionary) -> void:
	if int(message["code"]) == StoragePackets.OPENED:
		_open_storage(message)
	elif hud.trade_window is StorageWindow:
		(hud.trade_window as StorageWindow).show_result(message)


func refresh_trade_window() -> void:
	if hud.is_trade_window_open():
		hud.trade_window.call(&"refresh")
