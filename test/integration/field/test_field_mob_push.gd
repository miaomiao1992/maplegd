## The push relay on the server (server_field.gd handle_mob_push; mobs.md 11b, combat.md 18): a push request for
## a mob the sender doesn't control goes to the mob's controller with the same fields, and nowhere else.
extends "res://test/fixtures/cw_test.gd"

const Helpers = preload("res://test/integration/field/field_helpers.gd")
const Harness = preload("res://test/fixtures/server_harness.gd")

var harness: Harness
## The first character in the map controls its mobs.
var controller: ClientSession
var attacker: ClientSession
var mob: ServerMob


func before_each() -> void:
	harness = Harness.new()
	controller = harness.join("Controller", Helpers.EMPTY_HOUSE)
	attacker = harness.join("Attacker", Helpers.EMPTY_HOUSE)
	harness.tick()
	Harness.take(controller)
	Harness.take(attacker)
	mob = Helpers.first_mob(controller)


func _push(from: ClientSession, push_type: int, mob_id: int = -1) -> void:
	var id: int = mob.id if mob_id < 0 else mob_id
	harness.send(from, MobPackets.mob_push(id, push_type, MobPackets.PUSH_RIGHT, 0, 120, -35, 44))
	harness.tick()


func _relays(session: ClientSession) -> Array[Dictionary]:
	return Harness.with_op(Harness.take(session), Packet.MOB_PUSHED)


func test_a_request_goes_to_the_mobs_controller_only() -> void:
	assert_eq(mob.controller, controller)
	for push_type: int in MobPackets.PUSH_REQUEST_TYPES:
		_push(attacker, push_type)
		assert_eq(
			_relays(controller),
			[
				{
					"op": Packet.MOB_PUSHED,
					"id": mob.id,
					"type": push_type,
					"direction": MobPackets.PUSH_RIGHT,
					"hit": 0,
					"x": 120,
					"y": -35,
					"damage": 44,
				}
			]
			as Array[Dictionary],
			"type %d" % push_type,
		)
		assert_eq(_relays(attacker), [] as Array[Dictionary])
	assert_eq(MobPackets.PUSH_REQUEST_TYPES, [2, 4, 5] as Array[int])


func test_the_controllers_own_request_is_dropped() -> void:
	_push(controller, 5)
	assert_eq(_relays(controller), [] as Array[Dictionary])
	assert_eq(_relays(attacker), [] as Array[Dictionary])


func test_other_push_types_and_missing_mobs_are_dropped() -> void:
	_push(attacker, 1)
	_push(attacker, 3)
	_push(attacker, 5, 99999)
	assert_eq(_relays(controller), [] as Array[Dictionary])


func test_a_dead_mob_takes_no_push() -> void:
	mob.hp = 0
	_push(attacker, 5)
	assert_eq(_relays(controller), [] as Array[Dictionary])
