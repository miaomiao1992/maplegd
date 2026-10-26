## A script item's server script ([ScriptItemTable], decomp/spec/items.md "Special consumables" 5), run with the
## item's own NPC as the speaker. Gifts go in all or nothing, expiring ones with their end; the item is used up after
## (but a readable one). The lines aren't CW's (TODO_DIALOG).
class_name ScriptItemScript
extends NpcScript

const INVENTORY_FULL: String = "Please check if your inventory is full."
const STORAGE_FULL: String = "Your Storage Room slots have already been expanded."
const STORAGE_DONE: String = "You've increased your Storage Room slots."
const TAB_FULL: String = "That tab can't be expanded any further."
const PICK: String = "Please choose an item."
const PICK_MORE: String = "Please choose another item. (%d left)"
const TAB_PICK: String = "Which tab would you like to expand by 5 slots?"
const POINTS_DONE: String = "You've received %s Maple Points."
const SLOT_STEP: int = 5
const STORAGE_MAX: int = 150
## The tabs the Selective 5-slot Coupon may expand (not Cash).
const EXPANDABLE_TABS: Array[int] = [ItemData.Tab.EQUIP, ItemData.Tab.USE, ItemData.Tab.SETUP, ItemData.Tab.ETC]
const TAB_NAMES: Dictionary[int, String] = {
	ItemData.Tab.EQUIP: "Equip",
	ItemData.Tab.USE: "Use",
	ItemData.Tab.SETUP: "Set-up",
	ItemData.Tab.ETC: "Etc",
}

var item_id: int = 0
var tab: int = 0
var slot: int = 0
var entry: Dictionary = { }


func talk() -> void:
	match str(entry.get("kind", "")):
		"give":
			_give(entry["items"])
		"random":
			var pool: Array = (
				entry.get("pool_female", entry["pool"])
				if get_character().stats.gender == 1
				else entry["pool"]
			)
			_give([pool.pick_random()])
		"choose":
			await _choose()
		"points":
			if _use_up():
				ServerCashShop.set_points(server, session, ServerCashShop.get_points(session) + int(entry["amount"]))
				await say(todo(POINTS_DONE % str(int(entry["amount"]))))
		"storage":
			var storage: Dictionary = get_character().storage
			if int(storage["slots"]) >= STORAGE_MAX:
				session.send_to_client(Packet.notice(STORAGE_FULL))
				return
			if _use_up():
				storage["slots"] = mini(int(storage["slots"]) + SLOT_STEP, STORAGE_MAX)
				session.send_to_client(Packet.chat_line(STORAGE_DONE, ChatLog.GRAY))
		"slots":
			await _expand_tab()
		"read":
			await say(todo(str(entry["text"])))
		"journal":
			await _read_journal()


## An Adventurer's Journal page: its quest starts when it can (anywhere, the page kept), and the page shows that
## quest's in-progress line; a finished trail shows the faded-ink line.
func _read_journal() -> void:
	var quest: QuestData = Assets.quest(int(entry["quest"]))
	if quest == null:
		return
	var state: QuestRecords.State = get_quest_state(quest.id)
	if state == QuestRecords.State.NOT_STARTED:
		if not ServerQuests.start(session, quest, { }, false, true):
			await say(todo(ScriptItemTable.JOURNAL_TEXT))
			return
	elif state == QuestRecords.State.COMPLETED:
		await say(todo(ScriptItemTable.JOURNAL_TEXT))
		return
	await say(todo(EventQuestScript.get_info_line(quest, "1")))


## Lets the character pick [code]entry.pick[/code] of the options (each once), then gives them.
func _choose() -> void:
	var options: Array = (entry["options"] as Array).duplicate()
	var chosen: Array = []
	for round_index: int in int(entry.get("pick", 1)):
		var text: String = todo(PICK if round_index == 0 else PICK_MORE % (int(entry["pick"]) - round_index))
		for index: int in options.size():
			text += "\r\n#L%d##v%d# #t%d##l" % [index, int(options[index][0]), int(options[index][0])]
		var picked: int = await ask_menu(text)
		if picked < 0 or picked >= options.size():
			return
		chosen.append(options[picked])
		options.remove_at(picked)
	_give(chosen + (entry.get("items", []) as Array))


## The Selective 5-slot Coupon: a tab by menu, then 5 more slots there, up to [constant Inventory.MAX_SLOTS].
func _expand_tab() -> void:
	var text: String = todo(TAB_PICK)
	for index: int in EXPANDABLE_TABS.size():
		text += "\r\n#L%d#%s#l" % [index, TAB_NAMES[EXPANDABLE_TABS[index]]]
	var picked: int = await ask_menu(text)
	if picked < 0 or picked >= EXPANDABLE_TABS.size():
		return
	var inventory: Inventory = get_character().inventory
	var expanded: int = EXPANDABLE_TABS[picked]
	if inventory.get_slot_count(expanded) >= Inventory.MAX_SLOTS:
		await say(todo(TAB_FULL))
		return
	if _use_up():
		inventory.slot_counts[expanded] = mini(inventory.get_slot_count(expanded) + SLOT_STEP, Inventory.MAX_SLOTS)
		session.send_to_client(Packet.inventory_slots(inventory.slot_counts))


## Gives [param gifts] ([item id, count, days] each) if they all fit and the item is still there, using it up.
func _give(gifts: Array) -> void:
	var inventory: Inventory = get_character().inventory
	var trial := Inventory.new()
	trial.tabs = inventory.tabs.duplicate(true)
	trial.slot_counts = inventory.slot_counts.duplicate()
	# The script item's own slot frees up first when it's the last one.
	var own: Array = trial.tabs[tab].get(slot, [])
	if not own.is_empty() and int(own[1]) <= 1:
		trial.tabs[tab].erase(slot)
	for gift: Array in gifts:
		var item: ItemData = Assets.item(int(gift[0]))
		if item == null:
			continue
		var fits: bool = (
			trial.get_free_slot(ItemData.get_tab(item.id)) != 0
			if int(gift[2]) > 0
			else not trial \
					.add(item.id, int(gift[1]), item.get_slot_max(), _make_stats(item)) \
					.is_empty()
		)
		if not fits:
			session.send_to_client(Packet.notice(INVENTORY_FULL))
			return
		if int(gift[2]) > 0:
			trial.tabs[ItemData.get_tab(item.id)][trial.get_free_slot(ItemData.get_tab(item.id))] = [item.id, 1]
	if not _use_up():
		return
	var lines: Array = []
	for gift: Array in gifts:
		var item: ItemData = Assets.item(int(gift[0]))
		if item == null:
			continue
		if int(gift[2]) > 0:
			_give_expiring(item, int(gift[1]), int(gift[2]))
		else:
			var changed: Dictionary = inventory.add(item.id, int(gift[1]), item.get_slot_max(), _make_stats(item))
			session.send_to_client(Packet.inventory_operation(ItemData.get_tab(item.id), changed))
		lines.append([item.id, int(gift[1])])
	session.send_to_client(Packet.quest_items_effect(lines))
	server.save_character(session)


## Puts [param count] of [param item] lasting [param days] in its tab's first free slot (an equip with its stats).
func _give_expiring(item: ItemData, count: int, days: int) -> void:
	var item_tab: int = ItemData.get_tab(item.id)
	var inventory: Inventory = get_character().inventory
	var free: int = inventory.get_free_slot(item_tab)
	var data: Dictionary = _make_stats(item)
	data[ServerCashShop.EXPIRE_KEY] = int(Time.get_unix_time_from_system() * 1000.0) + days * ServerCashShop.DAY_MS
	inventory.tabs[item_tab][free] = [item.id, count, data]
	session.send_to_client(Packet.inventory_operation(item_tab, { free: inventory.tabs[item_tab][free] }))


## Takes one script item from its slot (false when it's gone) and sends the change.
func _use_up() -> bool:
	var slots: Dictionary = get_character().inventory.tabs[tab]
	if not slots.has(slot) or int(slots[slot][0]) != item_id:
		return false
	get_character().inventory.take(tab, slot, 1)
	session.send_to_client(Packet.inventory_operation(tab, { slot: slots.get(slot, [item_id, 0]) }))
	return true


static func _make_stats(item: ItemData) -> Dictionary:
	return EquipSlots.make_stats(item.info) if EquipSlots.get_slot(item.id) != 0 else { }
