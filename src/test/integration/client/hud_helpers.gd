## Helpers for the client-side NPC, quest and HUD tests (test_client_npcs.gd,
## test_client_quests.gd, test_client_hud.gd): the client's own server
## session, walking up to an NPC and pressing the NPC Chat key (the key
## router's handler, the path the real key takes), answering the HUD's NPC
## dialog through its buttons, and the GM / dev requests the client sends.
extends RefCounted

const ClientFixture := preload("res://test/integration/client/client_helpers.gd")
const UiHelpers := preload("res://test/ui/ui_helpers.gd")

## Maps (CW ids) and NPCs the tests use.
const HENESYS: int = 10001000
## Henesys Town Hall: Raymond's shop (NPC 232).
const TOWN_HALL: int = 10001007
## Henesys Park: Mr. Lee's storage (NPC 220).
const PARK: int = 10001050
## Mushroom Town's east entrance: Peter (6, a String talk; Todd's quest end)
## and Todd (7, How to Hunt), with tutorial mobs (1).
const MUSHROOM_EAST: int = 30
const LITH_HARBOR: int = 10000000
const CAB: int = 200
const RAYMOND: int = 232
const MR_LEE: int = 220
const PETER: int = 6
const TODD: int = 7


## The server session of [param client]'s own character.
static func own_session(client: ClientFixture) -> ClientSession:
	for session: ClientSession in client.harness.server.sessions:
		if session.character != null and session.character.id == client.connection.character_id:
			return session
	return null


## The client's NPC of template [param npc_id], or null.
static func find_npc(client: ClientFixture, npc_id: int) -> Npc:
	for npc: Npc in client.field.npcs:
		if is_instance_valid(npc) and npc.template_id == npc_id:
			return npc
	return null


## Moves the character just above NPC [param npc_id] and lets it land there.
static func stand_at(client: ClientFixture, npc_id: int) -> void:
	var npc: Npc = find_npc(client, npc_id)
	if npc == null:
		return
	var player: Player = client.field.player
	player.controller.move_to(int(npc.position.x), int(npc.position.y) - 20)
	client.step_until(
		func() -> bool:
			return player.controller.is_on_foothold(),
		100,
	)
	client.step(5)


## Presses the NPC Chat key next to NPC [param npc_id] (the nearest-NPC talk)
## and steps until the server answered with a dialog or a shop / storage
## window; returns whether one opened.
static func chat_with(client: ClientFixture, npc_id: int) -> bool:
	stand_at(client, npc_id)
	# The key repeats at most every 500 ms.
	client.step(20)
	var hud: Hud = client.field.hud
	hud.key_router.npc_chat_handler.call()
	return client.step_until(
		func() -> bool:
			return hud.is_npc_dialog_open() or hud.is_trade_window_open(),
		100,
	)


## The open NPC dialog's text as shown (the text view's pieces joined).
static func dialog_text(client: ClientFixture) -> String:
	var dialog: NpcDialog = client.field.hud.npc_dialog
	if not client.field.hud.is_npc_dialog_open():
		return ""
	var view: DialogTextView = dialog.get_node(NpcDialog.TEXT)
	var parts: PackedStringArray = []
	for piece: DialogText.Piece in view.pieces:
		parts.append(piece.text)
	return "".join(parts)


## The open NPC dialog's visible buttons by node name, in the dialog's order.
static func dialog_buttons(client: ClientFixture) -> PackedStringArray:
	var names: PackedStringArray = []
	if not client.field.hud.is_npc_dialog_open():
		return names
	for button_name: String in NpcDialog.BUTTONS:
		var button := client.field.hud.npc_dialog.get_node(button_name) as TextureButton
		if button != null and button.visible:
			names.append(button_name)
	return names


## Presses the open NPC dialog's [param button_name] button (Next, OK, Yes...)
## and steps [param ticks] so the server's answer arrives.
static func press(client: ClientFixture, button_name: String, ticks: int = 3) -> void:
	var dialog: NpcDialog = client.field.hud.npc_dialog
	(dialog.get_node(button_name) as TextureButton).pressed.emit()
	client.step(ticks)


## Picks menu item [param item] in the open NPC dialog.
static func choose(client: ClientFixture, item: int, ticks: int = 3) -> void:
	var dialog: NpcDialog = client.field.hud.npc_dialog
	(dialog.get_node(NpcDialog.TEXT) as DialogTextView).menu_chosen.emit(item)
	client.step(ticks)


## Sends GM command [param line] ("/mesos Hero 100") and steps.
static func command(client: ClientFixture, line: String, ticks: int = 3) -> void:
	client.connection.send(ChatPackets.command(line))
	client.step(ticks)


## Sends the dev tools' base-stat change [param values] (an admin request).
static func set_stats(client: ClientFixture, values: Dictionary, ticks: int = 3) -> void:
	client.connection.send(DevPackets.dev(DevPackets.STATS, { "values": values }))
	client.step(ticks)


## Makes [param count] of [param item_id] in the inventory (the dev tools).
static func make_item(client: ClientFixture, item_id: int, count: int, ticks: int = 3) -> void:
	client.connection.send(DevPackets.dev(DevPackets.ITEM, { "item_id": item_id, "count": count }))
	client.step(ticks)


## How many of [param item_id] the client's inventory holds.
static func count_item(client: ClientFixture, item_id: int) -> int:
	var total: int = 0
	for tab: int in client.field.inventory:
		var slots: Dictionary = client.field.inventory[tab]
		for slot: Variant in slots:
			var entry: Variant = slots[slot]
			if int(slot) > 0 and entry is Array and int(entry[0]) == item_id:
				total += int(entry[1])
	return total


## The chat log's texts since index [param from].
static func chat_texts(client: ClientFixture, from: int = 0) -> PackedStringArray:
	var texts: PackedStringArray = []
	var lines: Array[Array] = client.field.hud.chat_log.lines
	for index: int in range(from, lines.size()):
		texts.append(str(lines[index][1]))
	return texts


## The chat log's [type, text] pairs since index [param from].
static func chat_entries(client: ClientFixture, from: int = 0) -> Array:
	var entries: Array = []
	var lines: Array[Array] = client.field.hud.chat_log.lines
	for index: int in range(from, lines.size()):
		entries.append([int(lines[index][0]), str(lines[index][1])])
	return entries


## The replies the client sent to NPC dialogs since index [param from] of
## its sent log, as [type, answer] pairs.
static func dialog_replies(client: ClientFixture, from: int = 0) -> Array:
	var replies: Array = []
	for index: int in range(from, client.sent.size()):
		var message: Dictionary = client.sent[index]
		if int(message.get("op", -1)) == Packet.NPC_DIALOG_REPLY:
			replies.append([int(message["type"]), message["answer"]])
	return replies


## The nodes of script class [param type_name] under the HUD that aren't
## being freed.
static func hud_nodes(client: ClientFixture, type_name: String) -> Array[Node]:
	var found: Array[Node] = []
	for node: Node in client.field.hud.find_children("*", type_name, true, false):
		if not node.is_queued_for_deletion():
			found.append(node)
	return found


## Every visible text of [param window], or none when it is null or hidden.
static func texts_of(window: CanvasItem) -> PackedStringArray:
	if window == null or not window.is_visible_in_tree():
		return PackedStringArray()
	return UiHelpers.visible_texts(window)
