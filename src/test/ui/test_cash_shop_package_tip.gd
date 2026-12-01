## CashShopPackageTip (ui/cash_shop_package_tip.gd; login-and-channels.md 7 "Package tooltip", RE 2026-10-29): the
## rows of a package, its height, the truncated discount and the "Available Again" time.
extends "res://test/fixtures/cw_test.gd"


func _package_sn(catalog: CashShopData, item_name: String) -> int:
	for sn: Variant in catalog.commodities:
		var item: ItemData = Assets.item(int(catalog.commodities[sn].get("ItemId", 0)))
		if item != null and item.item_name == item_name:
			return int(sn)
	return 0


func test_discount_is_truncated() -> void:
	# Live: 7,000 → 5,300 shows 24 %, 3,500 → 1,650 shows 52 %, 5,000 → 2,900 shows 42 %.
	assert_eq(CashShopPackageTip.get_discount(7000, 5300), 24)
	assert_eq(CashShopPackageTip.get_discount(3500, 1650), 52)
	assert_eq(CashShopPackageTip.get_discount(5000, 2900), 42)
	assert_eq(CashShopPackageTip.get_discount(1700, 1700), 0)


func test_monthly_essentials_rows_and_height() -> void:
	var catalog: CashShopData = CashShopData.get_catalog()
	var sn: int = _package_sn(catalog, "Monthly Essentials")
	assert_ne(sn, 0, "the package is in the catalog")
	var tip: CashShopPackageTip = autofree(CashShopPackageTip.show_package(catalog, sn, -1, 1793964420))
	var rows: int = (catalog.packages[int(catalog.commodities[sn]["ItemId"])] as Array).size()
	assert_eq(rows, 7, "live: 7 rows")
	# 67 + 16 × 3 notes (NX only, the trade line, Available Again) + 41 × 7 rows.
	assert_eq(tip.size, Vector2(239, 67 + 16 * 3 + 41 * 7))


func test_available_again_time() -> void:
	var commodity: Dictionary = { "cooldown": 24, "cooldownQuestID": 510005 }
	var ex: Dictionary = { 510005: "lastBuy=1000" }
	assert_eq(CashShopRules.get_available_at(ex, commodity), 1000 + 24 * 3600)
	assert_eq(CashShopRules.get_available_at({ }, commodity), 0, "never bought")
