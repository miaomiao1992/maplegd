## Aurora Stamps and palettes (server/server_aurora.gd,
## server/server_palettes.gd; items.md "Aurora Stamps", "Palettes"): trading
## an exchangeable crate item for a stamp, the stamp coupons, and dyeing /
## cleansing Deco items with their refusals.
extends "res://test/fixtures/cw_test.gd"

const Social = preload("res://test/integration/social/social_helpers.gd")
const Harness = preload("res://test/fixtures/server_harness.gd")
## A dyeable cash hat (cash, colorvar 1).
const HAT: int = 1007002
## A cash item without colorvar.
const PLAIN_HAT: int = 1007039
const DECO: int = ItemData.Tab.DECO
const USE: int = ItemData.Tab.USE
const CASH: int = ItemData.Tab.CASH

var harness: Harness
var ann: ClientSession


func before_each() -> void:
	harness = Harness.new()
	ann = Social.join_all(harness, ["Ann"])[0]


func after_each() -> void:
	# Dye.random uses the global generator.
	randomize()


func act(action: int, extra: Dictionary) -> Array[Dictionary]:
	harness.send(ann, CashShopPackets.cash_shop(action, extra))
	return harness.step(ann)


func put_deco(item_id: int, data: Dictionary, slot: int = 1) -> int:
	ann.character.inventory.tabs[DECO][slot] = [item_id, 1, data]
	return slot


func test_an_exchangeable_crate_item_trades_for_one_stamp() -> void:
	var slot: int = put_deco(HAT, { Crates.EXCHANGEABLE_KEY: true })
	var replies: Array[Dictionary] = act(CashShopRules.Action.EXCHANGE_STAMP, { "slot": slot })
	assert_false(ann.character.inventory.tabs[DECO].has(slot))
	assert_eq(ann.character.inventory.count_item(Aurora.STAMP), 1)
	assert_eq(
		Harness.with_op(replies, Packet.INVENTORY_OPERATION),
		[
			InventoryPackets.inventory_operation(DECO, { slot: [HAT, 0] }),
			InventoryPackets.inventory_operation(USE, { 1: [Aurora.STAMP, 1] }, true),
		],
	)


func test_a_bound_item_or_a_full_use_tab_keeps_it() -> void:
	var bound: int = put_deco(HAT, { })
	var refused: Array[Dictionary] = [CharacterPackets.stat_changed({ }, true)]
	assert_eq(act(CashShopRules.Action.EXCHANGE_STAMP, { "slot": bound }), refused)
	var crate_item: int = put_deco(HAT, { Crates.EXCHANGEABLE_KEY: true }, 2)
	Social.fill_tab(ann, USE, Social.RED_POTION)
	assert_eq(act(CashShopRules.Action.EXCHANGE_STAMP, { "slot": crate_item }), refused)
	assert_true(ann.character.inventory.tabs[DECO].has(crate_item))
	assert_false(Aurora.is_exchangeable([HAT, 1]))
	assert_true(Aurora.is_exchangeable([HAT, 1, { Crates.EXCHANGEABLE_KEY: true }]))


func test_stamps_cannot_be_exchanged_inside_the_cash_shop() -> void:
	var slot: int = put_deco(HAT, { Crates.EXCHANGEABLE_KEY: true })
	ann.in_cash_shop = true
	assert_eq(act(CashShopRules.Action.EXCHANGE_STAMP, { "slot": slot }), [] as Array[Dictionary])


func test_a_palette_coupon_gives_a_30_day_mystery_palette() -> void:
	var slot: int = Social.give(ann, Aurora.PALETTE_COUPON)
	var before: int = int(Time.get_unix_time_from_system() * 1000.0)
	act(CashShopRules.Action.USE_STAMP_ITEM, { "slot": slot })
	assert_false(ann.character.inventory.has(Aurora.PALETTE_COUPON))
	var entry: Array = ann.character.inventory.tabs[CASH][1]
	assert_eq(int(entry[0]), ServerAurora.MYSTERY_PALETTE)
	var lasts: int = int(entry[2][CashShopRules.EXPIRE_KEY]) - before
	assert_between(lasts, 30 * ServerCashShop.DAY_MS - 5000, 30 * ServerCashShop.DAY_MS + 5000)


func test_a_cleanser_coupon_with_a_full_cash_tab_says_so() -> void:
	var slot: int = Social.give(ann, Aurora.CLEANSER_COUPON)
	Social.fill_tab(ann, CASH, 5120001)
	var replies: Array[Dictionary] = act(CashShopRules.Action.USE_STAMP_ITEM, { "slot": slot })
	assert_eq(Harness.with_op(replies, Packet.NOTICE_LINE).size(), 1)
	assert_true(ann.character.inventory.has(Aurora.CLEANSER_COUPON))


func test_the_stamps_open_the_stamp_shop() -> void:
	var slot: int = Social.give(ann, Aurora.STAMP)
	var replies: Array[Dictionary] = act(CashShopRules.Action.USE_STAMP_ITEM, { "slot": slot })
	assert_eq(Harness.with_op(replies, Packet.NPC_DIALOG).size(), 1)


func test_other_use_items_only_free_the_client() -> void:
	var slot: int = Social.give(ann, Social.RED_POTION)
	assert_eq(
		act(CashShopRules.Action.USE_STAMP_ITEM, { "slot": slot }),
		[CharacterPackets.stat_changed({ }, true)],
	)


func test_a_mystery_palette_dyes_a_bound_dyeable_item() -> void:
	seed(2024)
	var palette: int = Social.give(ann, Palettes.MYSTERY_PALETTE)
	var deco: int = put_deco(HAT, { })
	var replies: Array[Dictionary] = act(
		CashShopRules.Action.USE_PALETTE,
		{ "palette_slot": palette, "deco_slot": deco },
	)
	var result: Dictionary = Social.event(
		replies,
		Packet.CASH_SHOP_EVENT,
		CashShopRules.Event.PALETTE_RESULT,
	)
	assert_eq(int(result["item_id"]), HAT)
	assert_eq(result["old"], { })
	assert_false((result["new"] as Dictionary).is_empty())
	assert_eq(ann.character.inventory.tabs[DECO][deco][2][Dye.DATA_KEY], result["new"])
	assert_false(ann.character.inventory.has(Palettes.MYSTERY_PALETTE))


## The Premium Palette 5782003 dyes at random like the Mystery Palette (items.md 10; SP 6196 restricts it to the
## Starlight-badge items, the same bound `colorvar` equips).
func test_a_premium_palette_dyes_a_bound_dyeable_item() -> void:
	seed(2024)
	var palette: int = Social.give(ann, Palettes.PREMIUM_PALETTE)
	var deco: int = put_deco(HAT, { })
	var replies: Array[Dictionary] = act(
		CashShopRules.Action.USE_PALETTE,
		{ "palette_slot": palette, "deco_slot": deco },
	)
	var result: Dictionary = Social.event(replies, Packet.CASH_SHOP_EVENT, CashShopRules.Event.PALETTE_RESULT)
	assert_eq(int(result["palette_id"]), Palettes.PREMIUM_PALETTE)
	assert_false((result["new"] as Dictionary).is_empty())
	assert_eq(ann.character.inventory.tabs[DECO][deco][2][Dye.DATA_KEY], result["new"])
	assert_false(ann.character.inventory.has(Palettes.PREMIUM_PALETTE))


func test_a_premium_palette_refuses_an_item_without_the_badge() -> void:
	var palette: int = Social.give(ann, Palettes.PREMIUM_PALETTE)
	var deco: int = put_deco(PLAIN_HAT, { })
	var replies: Array[Dictionary] = act(
		CashShopRules.Action.USE_PALETTE,
		{ "palette_slot": palette, "deco_slot": deco },
	)
	assert_eq(
		replies,
		[
			CashShopPackets.cash_shop_event(CashShopRules.Event.PALETTE_FAILED, { }),
			CharacterPackets.stat_changed({ }, true),
		],
	)
	assert_true(ann.character.inventory.has(Palettes.PREMIUM_PALETTE))


func test_a_cleanser_takes_the_dye_off() -> void:
	seed(7)
	var dye: Dictionary = Dye.random()
	var cleanser: int = Social.give(ann, Palettes.PALETTE_CLEANSER)
	var deco: int = put_deco(HAT, { Dye.DATA_KEY: dye })
	var replies: Array[Dictionary] = act(
		CashShopRules.Action.USE_PALETTE,
		{ "palette_slot": cleanser, "deco_slot": deco },
	)
	var result: Dictionary = Social.event(
		replies,
		Packet.CASH_SHOP_EVENT,
		CashShopRules.Event.PALETTE_RESULT,
	)
	assert_eq(result["old"], dye)
	assert_eq(result["new"], { })
	assert_false((ann.character.inventory.tabs[DECO][deco][2] as Dictionary).has(Dye.DATA_KEY))


func test_palette_refusals() -> void:
	var label: String = Palettes.NOT_LABEL
	assert_eq(Palettes.get_refusal(Palettes.MYSTERY_PALETTE, []), label)
	assert_eq(Palettes.get_refusal(Palettes.MYSTERY_PALETTE, [HAT, 1, { }]), "")
	assert_eq(
		Palettes.get_refusal(Palettes.MYSTERY_PALETTE, [HAT, 1, { Crates.EXCHANGEABLE_KEY: true }]),
		label,
		"still exchangeable",
	)
	assert_eq(
		Palettes.get_refusal(Palettes.MYSTERY_PALETTE, [HAT, 1, { CashShopRules.EXPIRE_KEY: 5 }]),
		label,
		"time-limited",
	)
	assert_eq(
		Palettes.get_refusal(Palettes.MYSTERY_PALETTE, [PLAIN_HAT, 1, { }]),
		label,
		"not dyeable",
	)
	assert_eq(
		Palettes.get_refusal(Palettes.MYSTERY_PALETTE, [Social.SWORD, 1, { }]),
		label,
		"not cash",
	)
	assert_eq(Palettes.get_refusal(Palettes.PALETTE_CLEANSER, [HAT, 1, { }]), Palettes.NOT_DYED)
	assert_eq(Palettes.get_refusal(Palettes.PREMIUM_PALETTE, [HAT, 1, { }]), "")
	assert_eq(
		Palettes.get_refusal(Palettes.PREMIUM_PALETTE, [PLAIN_HAT, 1, { }]),
		Palettes.NOT_STARLIGHT,
		"no Starlight badge",
	)
	assert_true(Palettes.is_palette(Palettes.PREMIUM_PALETTE))
	assert_true(Palettes.dyes(Palettes.PREMIUM_PALETTE))
	assert_false(Palettes.dyes(Palettes.PALETTE_CLEANSER))


func test_a_refused_palette_is_kept() -> void:
	var palette: int = Social.give(ann, Palettes.MYSTERY_PALETTE)
	var deco: int = put_deco(PLAIN_HAT, { })
	var replies: Array[Dictionary] = act(
		CashShopRules.Action.USE_PALETTE,
		{ "palette_slot": palette, "deco_slot": deco },
	)
	assert_eq(
		replies,
		[
			CashShopPackets.cash_shop_event(CashShopRules.Event.PALETTE_FAILED, { }),
			CharacterPackets.stat_changed({ }, true),
		],
	)
	assert_true(ann.character.inventory.has(Palettes.MYSTERY_PALETTE))
