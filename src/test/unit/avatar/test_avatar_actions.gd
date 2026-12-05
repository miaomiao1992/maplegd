## Avatar actions a worn skin does not animate: the action table's body (Character/00002000.img) times them and
## resolves their pieces (animation-and-effects.md 1, 3), the parts stay anchored to the body, and a one-time
## action always ends, so the character stays controllable (animation-and-effects.md 5).
extends "res://test/fixtures/cw_test.gd"

## Skin 1 (dark): its body has the swings and stabs but none of the 2nd-job pieced actions.
const PLAIN_SKIN: Array = [["", 2001], ["", 12001], ["Face", 20000], ["Hair", 30000]]
## Savage Blow's action (attack action 47), pieced from stabO1, swingOF, proneStab, swingO1-3, stabOF and alert.
const SAVAGE: StringName = &"savage"
const PIECED_FRAMES: int = 8
const PIECED_DURATION_MS: int = 960
## Every booster's action, pieced from three alert frames. Like savage, only skins 0, 5 and 6 animate it.
const BOOSTER: StringName = &"alert2"
const BOOSTER_FRAMES: int = 3
const BOOSTER_DURATION_MS: int = 600


func test_the_action_table_times_an_action_the_skin_lacks() -> void:
	var avatar: Avatar = add_child_autofree(Avatar.new())
	avatar.wear(PLAIN_SKIN)
	assert_true(avatar.parts[0].get_frames(SAVAGE).is_empty(), "skin 1 has no savage of its own")
	assert_eq(avatar.get_action_duration(SAVAGE), PIECED_DURATION_MS)
	assert_eq((avatar.call(&"_action_frames", SAVAGE) as Array).size(), PIECED_FRAMES)


## The first savage piece redirects to stabO1, which every skin has, so the character draws that frame whole
## instead of coming apart.
func test_a_pieced_action_draws_through_the_skins_own_frames() -> void:
	var avatar: Avatar = add_child_autofree(Avatar.new())
	avatar.wear(PLAIN_SKIN)
	avatar.play_once(SAVAGE, true)
	var drawn: Array = _drawn_parts(avatar)
	assert_has(drawn, 2001, "the body is drawn, so the other parts have their anchors")
	assert_eq(drawn, _drawn_parts_of(&"stabO1"), "the same parts as the piece's own action")
	assert_gt(avatar.get_height(), 0)


## An action no body animates: the stance action is drawn, so every part keeps its anchors.
func test_an_unknown_action_draws_the_stance() -> void:
	var avatar: Avatar = add_child_autofree(Avatar.new())
	avatar.wear(PLAIN_SKIN)
	avatar.play_once(&"noSuchAction", true)
	assert_eq(_drawn_parts(avatar), _drawn_parts_of(&"stand1"))
	assert_gt(avatar.get_height(), 0)


## A one-time action without frames ends on the next tick instead of holding the character (the attack lock reads
## [method Avatar.is_playing_once]).
func test_an_unknown_one_time_action_ends() -> void:
	var avatar: Avatar = add_child_autofree(Avatar.new())
	avatar.wear(PLAIN_SKIN)
	avatar.play_once(&"noSuchAction", true)
	assert_true(avatar.is_playing_once())
	avatar.advance(GameClock.TICK_MS)
	assert_false(avatar.is_playing_once())
	avatar.show_move_action(MoveAction.make(MoveAction.WALK, true))
	assert_eq(avatar.action, &"walk1")


## A pieced action the skin lacks still runs its own length and then ends.
func test_a_pieced_action_the_skin_lacks_runs_its_length() -> void:
	var avatar: Avatar = add_child_autofree(Avatar.new())
	avatar.wear(PLAIN_SKIN)
	avatar.play_once(SAVAGE, true)
	avatar.advance(PIECED_DURATION_MS - 1)
	assert_true(avatar.is_playing_once(), "still playing just before its last frame ends")
	avatar.advance(1)
	assert_false(avatar.is_playing_once())


## The ten boosters all cast alert2, which no skin but 0, 5 and 6 animates: it goes the same way as savage,
## through the table's redirect to the skin's own alert frames, and it ends on time.
func test_the_boosters_action_plays_on_a_skin_that_lacks_it() -> void:
	var avatar: Avatar = add_child_autofree(Avatar.new())
	avatar.wear(PLAIN_SKIN)
	assert_true(avatar.parts[0].get_frames(BOOSTER).is_empty(), "skin 1 has no alert2 of its own")
	assert_eq(avatar.get_action_duration(BOOSTER), BOOSTER_DURATION_MS)
	assert_eq((avatar.call(&"_action_frames", BOOSTER) as Array).size(), BOOSTER_FRAMES)
	avatar.play_once(BOOSTER, true)
	assert_has(_drawn_parts(avatar), 2001, "the body is drawn, so the other parts have their anchors")
	assert_eq(_drawn_parts(avatar), _drawn_parts_of(&"alert"), "the same parts as the piece's own action")
	avatar.advance(BOOSTER_DURATION_MS - 1)
	assert_true(avatar.is_playing_once(), "still playing just before its last frame ends")
	avatar.advance(1)
	assert_false(avatar.is_playing_once())


## The part ids of [param avatar]'s draw list, in draw order.
func _drawn_parts(avatar: Avatar) -> Array:
	return (
		avatar.get(&"_draw_list") as Array
	).map(
		func(entry: Array) -> int:
			return (entry[4] as AvatarPartData).id if entry[4] != null else 0,
	)


## The part ids a fresh avatar in [param of_action] draws.
func _drawn_parts_of(of_action: StringName) -> Array:
	var avatar: Avatar = add_child_autofree(Avatar.new())
	avatar.wear(PLAIN_SKIN)
	avatar.show_action(of_action, true)
	return _drawn_parts(avatar)
