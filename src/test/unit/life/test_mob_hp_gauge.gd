## MobHpGauge (life/mob_hp_gauge.gd): every HP indicator shows on the next update, so the gauge follows each HP change.
extends "res://test/fixtures/cw_test.gd"


func test_every_indicator_shows_at_once() -> void:
	var gauge: MobHpGauge = autofree(MobHpGauge.new())
	gauge.add_indicator(90, 0)
	gauge.update(0)
	assert_eq(gauge.percent, 90, "the first")
	gauge.add_indicator(80, 30)
	gauge.update(30)
	assert_eq(gauge.percent, 80, "the next one 30 ms later, no waiting")
	gauge.add_indicator(70, 60)
	gauge.add_indicator(60, 60)
	gauge.update(60)
	assert_eq(gauge.percent, 60, "two in one tick: the newest")


## A friendly mob's gauge (mobs.md 16h): red, set at once, no lost-HP trail, gone 50 s after the last damage.
func test_a_friendly_mobs_gauge_is_red_without_a_trail() -> void:
	var gauge: MobHpGauge = autofree(MobHpGauge.new())
	assert_eq(gauge.get_fill_color(), MobHpGauge.FILL_COLOR)
	gauge.show_friendly(98, 0)
	gauge.show_friendly(40, 30)
	gauge.update(30)
	assert_eq(gauge.percent, 40)
	assert_eq(gauge.get_fill_color(), MobHpGauge.FRIENDLY_FILL_COLOR)
	assert_eq(gauge.get_fill_color(), Color8(0xFF, 0x00, 0x00))
	assert_false((gauge.get_node(^"Trail") as Node2D).visible, "no lost-HP trail")
	gauge.update(30 + MobHpGauge.SHOWN_MS - 1)
	assert_true(gauge.is_alive())
	gauge.update(30 + MobHpGauge.SHOWN_MS)
	assert_false(gauge.is_alive())


func test_friendly_mob_rules() -> void:
	var bunny := MobData.new()
	bunny.info = { "damagedByMob": 1 }
	assert_true(bunny.is_friendly())
	assert_false(MobData.new().is_friendly())
	assert_true(FriendlyMobs.rects_overlap(Rect2i(0, 0, 10, 10), Rect2i(9, 9, 10, 10)))
	assert_false(FriendlyMobs.rects_overlap(Rect2i(0, 0, 10, 10), Rect2i(10, 0, 10, 10)), "touching edges don't count")
	assert_false(FriendlyMobs.rects_overlap(Rect2i(0, 0, 10, 10), Rect2i()), "a frame without bounds")
