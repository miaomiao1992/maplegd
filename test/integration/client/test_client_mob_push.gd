## Mob pushes through the controller on the client (life/mob.gd, field/field_mobs.gd; mobs.md 11b, combat.md 18)
## in the Empty House: an attacker that doesn't control the mob sends a push request for types 2 / 4 / 5 and
## simulates nothing; the mob's controller runs the relayed push and sends the move; an attacker that controls the
## mob pushes it itself as before.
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


func test_a_non_controller_asks_for_a_rush_push_and_moves_nothing() -> void:
	var bob: ClientSession = await _enter_as_non_controller()
	var mob: Mob = World.find_mob(client.field, 1)
	assert_false(mob.controlled)
	var at := Vector2(mob.playback.x, mob.playback.y)
	var shown_y: int = mob.shown_position.y
	var to_x: int = int(at.x) + PUSH_BY
	client.sent.clear()
	_queue_hit(mob, RUSH_TYPE, to_x)
	client.step(3)
	var request: Dictionary = MobPackets.mob_push(1, RUSH_TYPE, MobPackets.PUSH_RIGHT, 0, to_x, shown_y, 10)
	assert_eq(client.sent_with_op(Packet.MOB_PUSH), [request] as Array[Dictionary])
	assert_eq(client.sent_with_op(Packet.MOB_MOVE), [] as Array[Dictionary], "no move of its own")
	assert_eq(Vector2(mob.playback.x, mob.playback.y), at, "the mob stays where its controller has it")
	assert_lt(mob.action, 0, "no hit action before the controller's move")
	assert_eq(
		ServerHarness.with_op(ServerHarness.take(bob), Packet.MOB_PUSHED),
		[MobPackets.mob_pushed(1, request)] as Array[Dictionary],
		"the server relays it to the controller",
	)


func test_a_non_controller_asks_for_the_strong_weapon_push_too() -> void:
	await _enter_as_non_controller()
	var mob: Mob = World.find_mob(client.field, 1)
	client.sent.clear()
	_queue_hit(mob, STRONG_TYPE)
	client.step(3)
	var requests: Array[Dictionary] = client.sent_with_op(Packet.MOB_PUSH)
	assert_eq(requests.size(), 1)
	assert_eq(int(requests[0]["type"]), STRONG_TYPE)
	assert_eq(int(requests[0]["x"]), mob.shown_position.x, "no slide target: where the mob is")
	assert_eq(client.sent_with_op(Packet.MOB_MOVE), [] as Array[Dictionary])


## A second line landing while the first one's reaction would still play asks nothing more.
func test_one_request_per_hit_reaction() -> void:
	await _enter_as_non_controller()
	var mob: Mob = World.find_mob(client.field, 1)
	client.sent.clear()
	_queue_hit(mob, RUSH_TYPE, int(mob.playback.x) + PUSH_BY)
	_queue_hit(mob, RUSH_TYPE, int(mob.playback.x) + PUSH_BY)
	client.step(3)
	assert_eq(client.sent_with_op(Packet.MOB_PUSH).size(), 1)


## A type-1 push isn't asked for (combat.md 18: the attacker still simulates it).
func test_a_plain_push_sends_no_request() -> void:
	await _enter_as_non_controller()
	var mob: Mob = World.find_mob(client.field, 1)
	client.sent.clear()
	_queue_hit(mob, 1)
	client.step(3)
	assert_eq(client.sent_with_op(Packet.MOB_PUSH), [] as Array[Dictionary])
	assert_true(MobData.is_hit_action(mob.action), "it reacts at once, as before")


func test_the_controller_runs_a_relayed_push_and_sends_the_move() -> void:
	await client.start("Hero", World.EMPTY_HOUSE)
	var bob: ClientSession = client.join_other("Bob", World.EMPTY_HOUSE)
	client.step(2)
	ServerHarness.take(bob)
	var mob: Mob = World.find_mob(client.field, 1)
	assert_true(mob.controlled)
	assert_true(_wait_until_grounded(mob), "the mob stands on a foothold")
	var start_x: float = mob.playback.x
	var to_x: int = int(start_x) + PUSH_BY
	client.sent.clear()
	client.harness.send(bob, MobPackets.mob_push(1, RUSH_TYPE, MobPackets.PUSH_RIGHT, 0, to_x, int(mob.playback.y), 10))
	client.step(2)
	assert_true(MobData.is_hit_action(mob.action), "the hit action plays")
	var moves: Array[Dictionary] = _moves_of(1)
	assert_eq(moves.size(), 1, "one move carries the push")
	assert_true(MobData.is_hit_action(int(moves[0]["action"])))
	assert_eq(client.sent_with_op(Packet.MOB_PUSH), [] as Array[Dictionary])
	var relayed: Array[Dictionary] = []
	for move: Dictionary in ServerHarness.with_op(ServerHarness.take(bob), Packet.MOB_MOVED):
		if int(move["id"]) == 1:
			relayed.append(move)
	assert_eq(relayed.size(), 1, "and reaches the attacker")
	assert_true(MobData.is_hit_action(int(relayed[0]["action"])))
	client.step(3)
	assert_gt(mob.playback.x, start_x + STEP_REACH, "the mob slides toward the target")


## The receiver's gates (combat.md 18): not its mob, a dying mob, a type outside 2 / 4 / 5.
func test_a_relayed_push_is_ignored_when_its_gates_fail() -> void:
	var bob: ClientSession = await _enter_as_non_controller()
	var mob: Mob = World.find_mob(client.field, 1)
	client.sent.clear()
	mob.receive_push(RUSH_TYPE, MobPackets.PUSH_RIGHT, int(mob.playback.x) + PUSH_BY, client.field.player)
	assert_lt(mob.action, 0, "not the controller")
	World.kill(client, bob, World.server_field(client).mobs[2])
	client.step(3)
	var dying: Mob = client.field.field_mobs.dying.get(2)
	assert_not_null(dying)
	dying.set_controlled(true)
	dying.receive_push(RUSH_TYPE, MobPackets.PUSH_RIGHT, int(dying.playback.x) + PUSH_BY, client.field.player)
	var owned: Mob = World.find_mob(client.field, 3)
	owned.set_controlled(true)
	owned.receive_push(1, MobPackets.PUSH_RIGHT, int(owned.playback.x) + PUSH_BY, client.field.player)
	assert_lt(owned.action, 0, "type 1 is never relayed")
	assert_eq(client.sent_with_op(Packet.MOB_MOVE), [] as Array[Dictionary])


func test_a_controlling_attacker_pushes_the_mob_itself() -> void:
	await client.start("Hero", World.EMPTY_HOUSE)
	var mob: Mob = World.find_mob(client.field, 1)
	assert_true(mob.controlled)
	assert_true(_wait_until_grounded(mob), "the mob stands on a foothold")
	var start_x: float = mob.playback.x
	client.sent.clear()
	_queue_hit(mob, RUSH_TYPE, int(start_x) + PUSH_BY)
	client.step(2)
	assert_eq(client.sent_with_op(Packet.MOB_PUSH), [] as Array[Dictionary], "no request for its own mob")
	var moves: Array[Dictionary] = _moves_of(1)
	assert_eq(moves.size(), 1)
	assert_true(MobData.is_hit_action(int(moves[0]["action"])))
	client.step(3)
	assert_gt(mob.playback.x, start_x + STEP_REACH, "it slides")
