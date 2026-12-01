## Rush's control hand-over on the server (server_field.gd _hand_rushed_mob; mobs.md 11b, combat.md 18): a mob the
## Rusher hits but doesn't control goes to the Rusher; other attacks leave control where it is.
extends "res://test/fixtures/cw_test.gd"

const Helpers = preload("res://test/integration/field/field_helpers.gd")
const Harness = preload("res://test/fixtures/server_harness.gd")

## The fighter's Rush.
const RUSH: int = 1101005
const FIGHTER: int = 110

var harness: Harness
## The first character in the map controls its mobs.
var controller: ClientSession
var attacker: ClientSession
var mob: ServerMob


func before_each() -> void:
	harness = Harness.new()
	controller = harness.join("Controller", Helpers.EMPTY_HOUSE)
	var stats: CharacterStats = Helpers.make_stats("Rusher", 30, FIGHTER)
	stats.skills[RUSH] = 1
	stats.mp = 500
	attacker = harness.join("Rusher", Helpers.EMPTY_HOUSE, stats)
	harness.tick()
	Harness.take(controller)
	Harness.take(attacker)
	mob = Helpers.first_mob(controller)


func _controls(session: ClientSession) -> Array[Dictionary]:
	return Harness.with_op(Harness.take(session), Packet.MOB_CHANGE_CONTROLLER)


func test_a_rushed_mob_goes_to_the_rusher() -> void:
	assert_eq(mob.controller, controller)
	harness.send(attacker, CombatPackets.attack(Packet.MELEE_ATTACK, RUSH, 1, [Helpers.target(mob.id, [5])]))
	harness.tick()
	assert_eq(mob.controller, attacker)
	assert_eq(
		_controls(controller),
		[MobPackets.mob_change_controller(mob.id, MobPackets.CONTROL_RELEASE)] as Array[Dictionary],
	)
	assert_eq(_controls(attacker), [MobPackets.mob_change_controller(mob.id, MobPackets.CONTROL)] as Array[Dictionary])


func test_a_missed_rush_or_a_plain_hit_keeps_the_controller() -> void:
	harness.send(attacker, CombatPackets.attack(Packet.MELEE_ATTACK, RUSH, 1, [Helpers.target(mob.id, [0])]))
	harness.tick()
	harness.send(attacker, Helpers.melee([Helpers.target(mob.id, [5])]))
	harness.tick()
	assert_eq(mob.controller, controller)
	assert_eq(_controls(controller), [] as Array[Dictionary])
	assert_eq(_controls(attacker), [] as Array[Dictionary])


## Under an admin's mob vacuum the Rusher keeps nothing: its client, which took the mob over, gets a release.
func test_a_rush_under_the_vacuum_releases_the_rusher() -> void:
	harness.send(controller, DevPackets.dev(DevPackets.VACUUM, { "on": true }))
	harness.tick()
	Harness.take(controller)
	Harness.take(attacker)
	harness.send(attacker, CombatPackets.attack(Packet.MELEE_ATTACK, RUSH, 1, [Helpers.target(mob.id, [5])]))
	harness.tick()
	assert_eq(mob.controller, controller)
	assert_eq(
		_controls(attacker),
		[MobPackets.mob_change_controller(mob.id, MobPackets.CONTROL_RELEASE)] as Array[Dictionary],
	)
