## Map backgrounds (field/map_background.gd): frame 0's motion keys move a back like an object.
extends "res://test/fixtures/cw_test.gd"


## The Florina Beach birds (back_sandBeach 7) bob 10 px up and down every 4 s (the user, live 2026-10-30).
func test_a_bird_back_bobs_up_and_down() -> void:
	var data := BackgroundData.new()
	data.background_set_name = "back_sandBeach"
	data.number = 7
	var back := MapBackground.new()
	back.data = data
	add_child_autofree(back)
	assert_eq(back._motion, MapObject.Motion.VERTICAL)
	assert_eq(back._move_size.y, 10)
	assert_eq(back._move_period_ms, 4000)
	data.number = 0
	back.data = data
	assert_eq(back._motion, MapObject.Motion.NONE, "the beach itself stays put")
