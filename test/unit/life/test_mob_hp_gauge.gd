## MobHpGauge (life/mob_hp_gauge.gd): HP indicators apply at most every 500 ms, the newest waiting one winning, so
## quick hits don't queue up behind each other (the user, 2026-10-28).
extends "res://test/fixtures/cw_test.gd"


func test_quick_indicators_skip_to_the_newest() -> void:
	var gauge: MobHpGauge = autofree(MobHpGauge.new())
	gauge.add_indicator(90, 0)
	gauge.update(0)
	assert_eq(gauge.percent, 90, "the first applies at once")
	gauge.add_indicator(80, 50)
	gauge.add_indicator(70, 100)
	gauge.add_indicator(60, 150)
	gauge.update(400)
	assert_eq(gauge.percent, 90, "within 500 ms of the last")
	gauge.update(500)
	assert_eq(gauge.percent, 60, "the newest, not the next in line")
	gauge.update(1000)
	assert_eq(gauge.percent, 60, "nothing left waiting")
