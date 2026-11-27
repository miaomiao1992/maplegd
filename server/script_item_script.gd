## A script item's server script ([ScriptItemTable], decomp/spec/items.md "Special consumables" 5), run with the
## item's own NPC as the speaker. Gifts go in all or nothing, expiring ones with their end; the item is used up after
## (but a readable one). The lines aren't CW's (TODO_DIALOG), except the Selective 5-slot Coupon's (live 2026-10-28).
class_name ScriptItemScript
extends NpcScript

const INVENTORY_FULL: String = "Please check if your inventory is full."
const STORAGE_FULL: String = "Your Storage Room slots have already been expanded."
const STORAGE_DONE: String = "You've increased your Storage Room slots."
const TAB_FULL: String = "That tab can't be expanded any further."
## The Selective 5-slot Coupon's dialogs (live screenshots, 2026-10-28): a menu of the tabs and a way out, a Yes / No
## for the tab, then the new size (Next only).
const TAB_PICK: String = (
	"The Slot Coupon can add #e#b5 slots#k#n to the tab of your choice. Which tab do you want to expand?\r\n\r\n#e"
)
const TAB_ITEM: String = "#b#L%d#%s slots!#l\r\n"
const TAB_CANCEL: String = "\r\n#k#L%d#Let me think about it some more.#l"
const TAB_CONFIRM: String = (
	"You can expand your %s inventory by 5 slots if you use the Selective 5-slot Coupon. Are you ready for more space?"
)
const TAB_DONE: String = "Your %s inventory has been expanded to %d slots."
const PICK: String = "Please choose an item."
const PICK_MORE: String = "Please choose another item. (%d left)"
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
			_give([pick_weighted(pool, server.random)] if not pool.is_empty() else [null])
		"choose":
			await _choose()
		"points":
			if _use_up():
				ServerCashShop.set_points(server, session, ServerCashShop.get_points(session) + int(entry["amount"]))
				await say(todo(POINTS_DONE % str(int(entry["amount"]))))
		"storage":
			var storage: Dictionary = get_character().storage
			if int(storage["slots"]) >= STORAGE_MAX:
				session.send_to_client(CharacterPackets.notice(STORAGE_FULL))
				return
			if _use_up():
				storage["slots"] = mini(int(storage["slots"]) + SLOT_STEP, STORAGE_MAX)
				session.send_to_client(ChatPackets.chat_line(STORAGE_DONE, ChatType.GRAY))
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
	if AdventurerJournal.PAGES.has(item_id):
		await _read_journal_page(quest)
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


## A page of the Adventurer's Journal read in the player's own words ([AdventurerJournal], live 2026-10-29): Next on
## its last page starts its mark's quest and, when no NPC ends it, completes it (its yellow portal opens); a page
## read again changes nothing.
func _read_journal_page(quest: QuestData) -> void:
	# The player speaks on the right (live).
	param = NpcDialogs.PARAM_PLAYER_RIGHT
	if await say_pages((AdventurerJournal.PAGES[item_id] as Array)[1]) != NEXT:
		return
	if get_quest_state(quest.id) == QuestRecords.State.NOT_STARTED:
		if not ServerQuests.start(session, quest, { }, false, true):
			return
	if get_quest_state(quest.id) == QuestRecords.State.STARTED and not quest.complete_check.has("npc"):
		ServerQuests.complete(server, session, quest, { }, false, true)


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


## The Selective 5-slot Coupon: a tab by menu (or the way out), a Yes / No for it, then 5 more slots there, up to
## [constant Inventory.MAX_SLOTS], and the new size. A full tab's line is still a stand-in (TODO_DIALOG).
func _expand_tab() -> void:
	var text: String = TAB_PICK
	for index: int in EXPANDABLE_TABS.size():
		text += TAB_ITEM % [index, TAB_NAMES[EXPANDABLE_TABS[index]]]
	text += TAB_CANCEL % EXPANDABLE_TABS.size()
	var picked: int = await ask_menu(text)
	if picked < 0 or picked >= EXPANDABLE_TABS.size():
		return
	var expanded: int = EXPANDABLE_TABS[picked]
	var tab_name: String = TAB_NAMES[expanded]
	if await ask_yes_no(TAB_CONFIRM % tab_name) != YES:
		return
	var inventory: Inventory = get_character().inventory
	if inventory.get_slot_count(expanded) >= Inventory.MAX_SLOTS:
		await say(todo(TAB_FULL))
		return
	if not _use_up():
		return
	inventory.slot_counts[expanded] = mini(inventory.get_slot_count(expanded) + SLOT_STEP, Inventory.MAX_SLOTS)
	session.send_to_client(InventoryPackets.inventory_slots(inventory.slot_counts))
	await say(TAB_DONE % [tab_name, inventory.get_slot_count(expanded)], false, true)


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
					.add(item.id, int(gift[1]), item.get_slot_max(), Inventory.make_item_stats(item)) \
					.is_empty()
		)
		if not fits:
			session.send_to_client(CharacterPackets.notice(INVENTORY_FULL))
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
			GameServer.give_item(session, item.id, int(gift[1]))
		lines.append([item.id, int(gift[1])])
	session.send_to_client(UserEffectPackets.quest_items_effect(lines))
	server.save_character(session)


## Puts [param count] of [param item] lasting [param days] in its tab's first free slot (an equip with its stats).
func _give_expiring(item: ItemData, count: int, days: int) -> void:
	var item_tab: int = ItemData.get_tab(item.id)
	var inventory: Inventory = get_character().inventory
	var free: int = inventory.get_free_slot(item_tab)
	var data: Dictionary = Inventory.make_item_stats(item)
	data[CashShopRules.EXPIRE_KEY] = int(Time.get_unix_time_from_system() * 1000.0) + days * ServerCashShop.DAY_MS
	inventory.tabs[item_tab][free] = [item.id, count, data]
	session.send_to_client(InventoryPackets.inventory_operation(item_tab, { free: inventory.tabs[item_tab][free] }))


## Takes one script item from its slot (false when it's gone) and sends the change.
func _use_up() -> bool:
	var slots: Dictionary = get_character().inventory.tabs[tab]
	if not slots.has(slot) or int(slots[slot][0]) != item_id:
		return false
	GameServer.consume(session, tab, slot)
	return true


## One entry of [param pool] by its weight (an entry's fourth value, 1 when it has none).
static func pick_weighted(pool: Array, random: RandomNumberGenerator) -> Array:
	var total: int = 0
	for pool_entry: Array in pool:
		total += int(pool_entry[3]) if pool_entry.size() > 3 else 1
	var roll: int = random.randi_range(0, total - 1)
	for pool_entry: Array in pool:
		roll -= int(pool_entry[3]) if pool_entry.size() > 3 else 1
		if roll < 0:
			return pool_entry
	return pool[-1]
