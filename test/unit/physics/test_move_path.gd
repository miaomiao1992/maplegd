## MovePath (v83 CMovePath): recording and merging elements, the send rules,
## handing elements to a playback path, Hermite playback and rebasing; plus
## MovementController.play_path over a real Henesys path.
extends "res://test/fixtures/cw_test.gd"

const Helpers: GDScript = preload("res://test/unit/physics/physics_helpers.gd")

var _henesys: PhysicalSpace


func before_all() -> void:
	super()
	_henesys = Helpers.space_of(Helpers.HENESYS)


func _arrays(path: MovePath) -> Array:
	var result: Array = []
	for element: MovePath.Element in path.elements:
		result.append(element.to_array())
	return result


func test_element_round_trips_through_arrays() -> void:
	var values: Array = [MovePath.KIND_JUMP, 10, 20, -30, 40, 5, 142, 7, 90]
	var element: MovePath.Element = MovePath.Element.from_array(values)
	assert_eq(element.to_array(), values)
	var copy: MovePath.Element = element.duplicate()
	copy.x = 99
	assert_eq(element.x, 10, "duplicate is independent")


func test_record_extends_while_only_the_position_changes() -> void:
	var path := MovePath.new()
	path.begin(0, 0, 0, 0)
	path.record(MovePath.KIND_NORMAL, 142, 0, 10, 274, 50, 0, 2, 30)
	path.record(MovePath.KIND_NORMAL, 142, 0, 12, 274, 60, 0, 2, 30)
	assert_eq(path.elements.size(), 1)
	assert_eq(path.elements[0].duration, 60)
	assert_eq(path.elements[0].x, 12, "the latest state")
	assert_eq(path.time_ms, 60)


func test_record_starts_a_new_element_on_any_other_change() -> void:
	var path := MovePath.new()
	path.begin(0, 0, 0, 0)
	path.record(MovePath.KIND_NORMAL, 142, 0, 10, 274, 50, 0, 2, 30)
	path.record(MovePath.KIND_NORMAL, 142, 0, 10, 274, -50, 0, 2, 30)
	path.record(MovePath.KIND_NORMAL, 149, 0, 10, 274, -50, 0, 2, 30)
	path.record(MovePath.KIND_NORMAL, 149, 0, 10, 274, -50, 0, 3, 30)
	path.record(MovePath.KIND_FALL_START, 149, 0, 10, 274, -50, 0, 3, 30)
	assert_eq(path.elements.size(), 5)
	assert_snapshot("physics/move_path_record_splits", _arrays(path))


func test_events_take_no_time_and_reuse_an_empty_normal_element() -> void:
	var path := MovePath.new()
	path.begin(0, 0, 0, 0)
	path.add(MovePath.KIND_NORMAL, 142, 0, 1, 2, 3, 4, 5)
	path.record(MovePath.KIND_JUMP, 0, 0, 1, 2, 3, -555, 6, 0)
	assert_eq(path.elements.size(), 1, "the zero-length normal element became the jump")
	assert_eq(path.elements[0].kind, MovePath.KIND_JUMP)
	path.record(MovePath.KIND_IMPACT, 0, 0, 1, 2, 3, -555, 6, 0)
	assert_eq(path.elements.size(), 2)
	path.record(MovePath.KIND_NORMAL, 0, 0, 1, 2, 3, -555, 6, 30)
	assert_eq(path.elements.size(), 3)


func test_is_ready_to_send_needs_time_and_ground() -> void:
	var path := MovePath.new()
	path.begin(0, 0, 0, 0)
	assert_false(path.is_ready_to_send(true), "empty")
	path.record(MovePath.KIND_NORMAL, 0, 0, 0, 0, 0, 100, 6, 990)
	assert_false(path.is_ready_to_send(true), "under 1000 ms")
	path.record(MovePath.KIND_NORMAL, 0, 0, 0, 10, 0, 100, 6, 30)
	assert_false(path.is_ready_to_send(false), "never on a foothold")
	assert_true(path.is_ready_to_send(true), "flyers send anyway")
	path.record(MovePath.KIND_NORMAL, 142, 0, 0, 10, 0, 0, 4, 30)
	assert_true(path.is_ready_to_send(false))


func test_short_flush_sends_after_500_ms() -> void:
	var path := MovePath.new()
	path.short_flush = true
	path.begin(0, 0, 0, 0)
	path.record(MovePath.KIND_NORMAL, 0, 0, 0, 0, 0, 100, 6, 510)
	assert_true(path.is_ready_to_send(false))


func test_send_to_keeps_the_airborne_tail() -> void:
	var path := MovePath.new()
	path.begin(0, 0, 0, 0)
	path.record(MovePath.KIND_NORMAL, 142, 0, 10, 274, 50, 0, 2, 600)
	path.record(MovePath.KIND_JUMP, 0, 0, 12, 273, 50, -555, 6, 0)
	path.record(MovePath.KIND_NORMAL, 0, 0, 20, 250, 50, -400, 6, 450)
	var playback := MovePath.new()
	path.send_to(playback, false)
	assert_eq(playback.elements.size(), 1, "up to the last grounded element")
	assert_eq(playback.left_ms, 600)
	assert_eq(path.elements.size(), 2, "the jump stays for the next send")
	assert_eq(path.time_ms, 450)
	var everything := MovePath.new()
	path.send_to(everything, true)
	assert_eq(everything.elements.size(), 2)
	assert_eq(path.elements.size(), 0)


func test_playback_blends_between_elements() -> void:
	var playback := MovePath.new()
	playback.begin(0, 0, 0, 0)
	playback.queue(
		[
			[MovePath.KIND_NORMAL, 90, 0, 150, 0, 2, 142, 0, 600],
			[MovePath.KIND_NORMAL, 150, 0, 0, 0, 4, 142, 0, 300],
		]
	)
	assert_true(playback.is_playing())
	assert_eq(playback.get_time_left(), 900)
	var states: Array = []
	var state: Dictionary = { "x": 0.0, "y": 0.0, "vx": 0.0, "vy": 0.0 }
	while playback.advance(state):
		states.append([state["x"], state["y"], state["vx"], state["action"]])
	assert_eq(states.size(), 30, "900 ms in 30 ms ticks")
	var last: Array = states[-1]
	assert_eq(last[0], 150.0, "ends on the last element")
	assert_false(playback.is_playing())
	assert_eq(playback.get_time_left(), 0)
	assert_snapshot("physics/move_path_playback", states)


func test_snap_elements_jump_straight_there() -> void:
	var playback := MovePath.new()
	playback.begin(0, 0, 0, 0)
	playback.queue([[MovePath.KIND_SNAP, 500, 100, 0, 0, 4, 142, 0, 90]])
	var state: Dictionary = { "x": 0.0, "y": 0.0, "vx": 0.0, "vy": 0.0 }
	playback.advance(state)
	assert_eq([state["x"], state["y"]], [500.0, 100.0])
	assert_eq(int(state["kinds"]) & (1 << MovePath.KIND_SNAP), 1 << MovePath.KIND_SNAP)


func test_advance_with_nothing_queued() -> void:
	var playback := MovePath.new()
	var state: Dictionary = { }
	assert_false(playback.advance(state))
	assert_true(state.is_empty())


func test_rebase_cuts_the_path_to_the_drawn_state() -> void:
	var playback := MovePath.new()
	playback.queue([[MovePath.KIND_NORMAL, 90, 0, 150, 0, 2, 142, 0, 600]])
	var start: MovePath.Element = playback.rebase(40.7, 274.2, 149.9, 0.0, 4, 142, false)
	assert_eq(start.to_array(), [MovePath.KIND_NORMAL, 40, 274, 149, 0, 4, 142, 0, 0])
	assert_eq(playback.elements.size(), 0)
	assert_eq(playback.start_x, 40)


func test_rebase_keeps_an_airborne_copy_falling() -> void:
	var playback := MovePath.new()
	playback.queue(
		[
			[MovePath.KIND_NORMAL, 10, 200, 0, 300, 6, 0, 0, 90],
			[MovePath.KIND_NORMAL, 10, 250, 0, 400, 6, 0, 0, 90],
			[MovePath.KIND_NORMAL, 10, 274, 0, 0, 4, 142, 0, 60],
			[MovePath.KIND_NORMAL, 40, 274, 100, 0, 2, 142, 0, 300],
		]
	)
	var landing: MovePath.Element = playback.rebase(10.0, 150.0, 0.0, 200.0, 4, 0, true)
	assert_eq(landing.to_array(), [MovePath.KIND_NORMAL, 10, 274, 0, 0, 4, 142, 0, 0])
	assert_eq(
		_arrays(playback),
		[
			[MovePath.KIND_NORMAL, 10, 200, 0, 300, 6, 0, 0, 90],
			[MovePath.KIND_NORMAL, 10, 274, 0, 0, 4, 142, 0, 0],
		],
	)
	assert_eq(playback.left_ms, 90)


func test_recorded_walk_plays_back_on_a_copy() -> void:
	var player: PlayerMovementController = Helpers.player_at(
		_henesys,
		112,
		_henesys.get_foothold(142),
	)
	player.path = MovePath.new()
	player.path.begin(112, 274, 0, 0)
	Helpers.run_player(player, 20, 1)
	player.press_jump()
	Helpers.run_player(player, 30, 1)
	var recorded: Array = _arrays(player.path)
	assert_snapshot("physics/move_path_player_recording", recorded)
	var copy := MovementController.new(_henesys)
	copy.place(112, 274, 0.0, 0.0, 4, _henesys.get_foothold(142))
	copy.path = MovePath.new()
	copy.path.begin(112, 274, 0, 0)
	copy.path.queue(recorded)
	var played: Array = []
	while copy.play_path():
		played.append(Helpers.state_of(copy))
	assert_eq(copy.get_path_foothold(), recorded[-1][6])
	assert_eq(copy.x, float(recorded[-1][1]))
	assert_eq(copy.y, float(recorded[-1][2]))
	assert_snapshot("physics/move_path_player_playback", played)


func test_play_path_sets_the_ladder_while_climbing() -> void:
	var copy := MovementController.new(_henesys)
	copy.place(3398, 300, 0.0, 0.0, 14)
	copy.path = MovePath.new()
	copy.path.queue([[MovePath.KIND_NORMAL, 3398, 280, 0, 0, 14, -2, 0, 60]])
	var ladder: LadderRopeData = _henesys.get_ladder_rope(2)
	copy.play_path()
	assert_eq(copy.ladder_rope, ladder)
	assert_null(copy.foothold)
	assert_eq(copy.group, 0)
	assert_eq(copy.layer, ladder.layer)
	assert_true(copy.play_path(), "the second tick finishes the 60 ms element")
	assert_eq(copy.y, 280.0)
	assert_false(copy.play_path(), "nothing left")
