## Mob pushes on the client (life/mob.gd; mobs.md 11b, combat.md 18) in the Empty House: the attacker simulates
## every push itself, also on a mob another client controls (CW v2.1.0), and a Rushed mob handed to it keeps
## sliding instead of snapping back.
extends "res://test/fixtures/cw_test.gd"

const ClientFixture := preload("res://test/integration/client/client_helpers.gd")
const World := preload("res://test/integration/client/world_helpers.gd")

const RUSH_TYPE: int = 5
const STRONG_TYPE: int = 2
const PUSH_BY: int = 60
## About how far a Rush push goes in one 30 ms step.
const STEP_REACH: float = 17.0
## A push needs 90 ms of its hit action left after the moves already queued (combat.md 18): the tests push once
## the queued path is this short.
const SHORT_PATH_MS: int = 60

var client: ClientFixture


func before_each() -> void:
	seed(43)
	ClientRandom.reseed(43)
	client = ClientFixture.new(self)


func after_each() -> void:
	client.free_field()


## The character's own hit of [param push_type] on [param mob], due now, pushing it right (Rush toward
## [param to_x]).
func _queue_hit(mob: Mob, push_type: int, to_x: int = CharacterAttack.NO_PUSH_TARGET) -> void:
	var hit := Mob.QueuedHit.new()
	hit.due_ms = client.field.time_ms
	hit.damage = 10
	hit.attacker_facing_left = false
	hit.knockback_type = push_type
	hit.push_to_x = to_x
	mob.queue(hit)


func _moves_of(mob_id: int) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for move: Dictionary in client.sent_with_op(Packet.MOB_MOVE):
		if int(move["id"]) == mob_id:
			found.append(move)
	return found


## Steps until [param mob] (a jumper) stands on a foothold with no action playing and little of its path left to
## play: in the air a push only sets its speed.
func _wait_until_grounded(mob: Mob) -> bool:
	return client.step_until(
		func() -> bool:
			return (
				mob.playback.foothold != null and mob.controller.foothold != null
				and mob.action < 0 and mob.playback.path.get_time_left() <= SHORT_PATH_MS
			),
		600,
	)


## Bob entered first and controls every mob; the client arrives through Henesys' portal.
func _enter_as_non_controller() -> ClientSession:
	await client.start("Hero", World.HENESYS)
	var bob: ClientSession = client.join_other("Bob", World.EMPTY_HOUSE)
	assert_true(await World.use_portal(client, "in03"), "the client moved in")
	client.step(5)
	ServerHarness.take(bob)
	return bob


## Rush on a mob another client controls: the Rusher takes it over as the hit lands, without waiting for the server,
## and its first move carries the hit action and the slide.
func test_a_non_controller_rushes_the_mob_itself() -> void:
	await _enter_as_non_controller()
	var mob: Mob = World.find_mob(client.field, 1)
	assert_false(mob.controlled)
	assert_true(_wait_until_grounded(mob), "the mob stands on a foothold")
	var start_x: float = mob.playback.x
	client.sent.clear()
	_queue_hit(mob, RUSH_TYPE, int(start_x) + PUSH_BY)
	client.step(1)
	assert_true(mob.controlled, "taken over at once")
	assert_true(MobData.is_hit_action(mob.action), "it reacts at once")
	var moves: Array[Dictionary] = _moves_of(1)
	assert_false(moves.is_empty(), "it sends the push as the controller")
	assert_true(MobData.is_hit_action(int(moves[0]["action"])))
	client.step(3)
	assert_gt(mob.playback.x, start_x + STEP_REACH, "it slides")


func test_a_non_controller_simulates_the_strong_weapon_push_too() -> void:
	await _enter_as_non_controller()
	var mob: Mob = World.find_mob(client.field, 1)
	assert_true(_wait_until_grounded(mob), "the mob stands on a foothold")
	var start_x: float = mob.playback.x
	_queue_hit(mob, STRONG_TYPE)
	client.step(4)
	assert_false(mob.controlled, "only Rush takes the mob over")
	assert_true(MobData.is_hit_action(mob.action))
	assert_gt(mob.playback.x, start_x, "it is pushed right")


## A Rushed mob the Rusher took over keeps its slide: it doesn't snap back to where the old controller had it.
func test_a_rushed_mob_taken_over_keeps_its_slide() -> void:
	await _enter_as_non_controller()
	var mob: Mob = World.find_mob(client.field, 1)
	assert_true(_wait_until_grounded(mob), "the mob stands on a foothold")
	var start_x: float = mob.playback.x
	_queue_hit(mob, RUSH_TYPE, int(start_x) + PUSH_BY)
	client.step(22)
	assert_gt(mob.playback.x, start_x + STEP_REACH, "still pushed")
	var moves: Array[Dictionary] = _moves_of(1)
	assert_false(moves.is_empty(), "the new controller sends its moves")
	assert_gt(float(moves[-1]["x"]), start_x + STEP_REACH, "from past the push")


func test_a_controlling_attacker_pushes_the_mob_itself() -> void:
	await client.start("Hero", World.EMPTY_HOUSE)
	var mob: Mob = World.find_mob(client.field, 1)
	assert_true(mob.controlled)
	assert_true(_wait_until_grounded(mob), "the mob stands on a foothold")
	var start_x: float = mob.playback.x
	client.sent.clear()
	_queue_hit(mob, RUSH_TYPE, int(start_x) + PUSH_BY)
	client.step(2)
	var moves: Array[Dictionary] = _moves_of(1)
	assert_eq(moves.size(), 1)
	assert_true(MobData.is_hit_action(int(moves[0]["action"])))
	client.step(3)
	assert_gt(mob.playback.x, start_x + STEP_REACH, "it slides")
