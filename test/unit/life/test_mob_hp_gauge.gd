## MobHpGauge (life/mob_hp_gauge.gd): every HP indicator shows on the next update, so the gauge follows each HP
## change (the user, 2026-10-28).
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
