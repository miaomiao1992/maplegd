## The Selective 5-slot Coupon (5680001; server/script_item_script.gd, the user's live screenshots 2026-10-28): a menu
## of the four tabs and a way out, a Yes / No naming the tab, then the new size; the coupon is used up only on Yes.
extends "res://test/fixtures/cw_test.gd"

const Social = preload("res://test/integration/social/social_helpers.gd")
const Harness = preload("res://test/fixtures/server_harness.gd")
const COUPON: int = 5680001
const USE_INDEX: int = 1

var harness: Harness
var user: ClientSession


func before_each() -> void:
	harness = Harness.new()
	user = Social.join_all(harness, ["Coupon"])[0]


func _use_coupon(slot: int) -> Dictionary:
	harness.send(user, InventoryPackets.script_item(ItemData.Tab.CASH, slot, COUPON))
	return Harness.first_op(harness.step(user), Packet.NPC_DIALOG)


func _answer(type: int, answer: Variant) -> Dictionary:
	harness.send(user, NpcPackets.npc_dialog_reply(type, answer))
	return Harness.first_op(harness.step(user), Packet.NPC_DIALOG)


func test_the_coupon_asks_confirms_and_expands() -> void:
	var before: int = user.character.inventory.get_slot_count(ItemData.Tab.USE)
	var menu: Dictionary = _use_coupon(Social.give(user, COUPON))
	assert_eq(int(menu["type"]), NpcDialogs.ASK_MENU)
	var text: String = str(menu["text"])
	assert_string_contains(text, "The Slot Coupon can add #e#b5 slots#k#n to the tab of your choice.")
	for item: String in ["Equip slots!", "Use slots!", "Set-up slots!", "Etc slots!", "Let me think about it"]:
		assert_string_contains(text, item)
	assert_false(text.contains(NpcScript.TODO_DIALOG), "CW's own text")
	var confirm: Dictionary = _answer(NpcDialogs.ASK_MENU, USE_INDEX)
	assert_eq(int(confirm["type"]), NpcDialogs.YES_NO)
	assert_string_contains(str(confirm["text"]), "expand your Use inventory by 5 slots")
	var done: Dictionary = _answer(NpcDialogs.YES_NO, NpcDialogs.YES)
	assert_eq(user.character.inventory.get_slot_count(ItemData.Tab.USE), before + 5)
	assert_eq(str(done["text"]), "Your Use inventory has been expanded to %d slots." % (before + 5))
	assert_true(bool(done.get("next", false)), "Next, as live")
	assert_false(user.character.inventory.has(COUPON), "used up")


func test_thinking_it_over_or_no_keeps_the_coupon() -> void:
	var before: int = user.character.inventory.get_slot_count(ItemData.Tab.USE)
	var slot: int = Social.give(user, COUPON)
	_use_coupon(slot)
	assert_true(_answer(NpcDialogs.ASK_MENU, 4).is_empty(), "the way out ends it")
	assert_null(user.character.conversation)
	_use_coupon(slot)
	_answer(NpcDialogs.ASK_MENU, USE_INDEX)
	assert_true(_answer(NpcDialogs.YES_NO, NpcDialogs.NO).is_empty(), "No ends it")
	assert_eq(user.character.inventory.get_slot_count(ItemData.Tab.USE), before)
	assert_true(user.character.inventory.has(COUPON), "kept")
