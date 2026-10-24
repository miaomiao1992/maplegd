## The Aurora Stamp Shop (decomp/spec/items.md 10: double-clicking the stamps runs the item's script "consume_2430044"
## with NPC 9010000; CW has no shop window, only the script's dialogs). The goods and prices are Nexon's Season 1
## list: the Aurora Mystery Fashion Crate (20 stamps, or 10 for 200; 7 days), the Mystery Palette Exchange Coupon (5)
## and the Palette Cleanser Exchange Coupon (10) (14 days each). The lines aren't CW's (TODO_DIALOG).
class_name AuroraStampShopScript
extends NpcScript

const NPC: int = 9010000
const AURORA_CRATE: int = 5222100
## [item id, count, stamps, days].
const GOODS: Array[Array] = [
	[AURORA_CRATE, 1, 20, 7],
	[AURORA_CRATE, 10, 200, 7],
	[ServerAurora.PALETTE_COUPON, 1, 5, 14],
	[ServerAurora.CLEANSER_COUPON, 1, 10, 14],
]
const CASH_FULL: String = "Please make room in your Cash tab and try again."


func talk() -> void:
	var inventory: Inventory = session.character.inventory
	var text: String = todo("Welcome to the Aurora Stamp Shop! You have #b%d#k Aurora Stamps. What would you like?") \
			% inventory.count_item(ServerAurora.STAMP)
	for index: int in GOODS.size():
		var good: Array = GOODS[index]
		var item: ItemData = Assets.item(int(good[0]))
		var good_name: String = item.item_name if item != null else str(good[0])
		text += "\r\n#L%d##i%d# %s%s: %d stamps#l" % [index, int(good[0]), good_name,
				" x%d" % int(good[1]) if int(good[1]) > 1 else "", int(good[2])]
	var picked: int = await ask_menu(text)
	if picked < 0 or picked >= GOODS.size():
		return
	var chosen: Array = GOODS[picked]
	var price: int = int(chosen[2])
	if inventory.count_item(ServerAurora.STAMP) < price:
		await say(todo("You don't have enough Aurora Stamps."))
		return
	var item_id: int = int(chosen[0])
	if inventory.get_free_slot(ItemData.get_tab(item_id)) == 0:
		await say(todo(CASH_FULL if ItemData.get_tab(item_id) == ItemData.Tab.CASH
				else "Please make room in your Use tab and try again."))
		return
	var taken: Dictionary = inventory.take_item(ServerAurora.STAMP, price)
	if taken.is_empty():
		return
	session.send_to_client(Packet.inventory_operation(ItemData.Tab.USE, taken))
	ServerAurora.give_expiring(session, item_id, int(chosen[1]), int(chosen[3]))
	server.save_character(session)
	await say(todo("Here you go! Thank you for your stamps."))
