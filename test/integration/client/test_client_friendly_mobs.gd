## Friendly mobs on the client (life/friendly_mobs.gd, life/mob.gd; mobs.md 16c-16j) on Primrose
## Hill with the Moon Bunny: the character's attacks skip it, the mobs the client controls chase
## it until a player provokes them, a mob touching it is reported by its controller, and the
## server's damage shows on its red gauge. The server-driven reactors (the moonflower's growth,
## the full moon's steps) play as ordinary state changes.
extends "res://test/fixtures/cw_test.gd"

const ClientFixture := preload("res://test/integration/client/client_helpers.gd")
const World := preload("res://test/integration/client/world_helpers.gd")

## Primrose Hill of CW's Moon Bunny event (left out of the clone; its map, reactors and friendly mob are data).
const PRIMROSE_HILL: int = 80003000
const MOON: int = 1000000
const FIRST_FLOWER: int = 1000007
const MOON_FULL_STATE: int = 6
const MOON_BUNNY: int = 800019

var client: ClientFixture


func before_each() -> void:
	client = ClientFixture.new(self)


func after_each() -> void:
	client.free_field()


## Spawns the Moon Bunny below the full moon and returns the client's copy.
func _spawn_bunny() -> Mob:
	var server: ServerField = World.server_field(client)
	var moon: Dictionary = server.find_reactor(MOON)
	var below: Array = server.space.find_foothold_below(int(moon["x"]), int(moon["y"]))
	var placed: ServerMob = server.spawn_mob(MOON_BUNNY, int(moon["x"]), int(below[1]), below[0], false, -1)
	client.step(2)
	return World.find_mob(client.field, placed.id)


## The client's stage mobs (every mob but the bunny).
func _stage_mobs() -> Array[Mob]:
	var found: Array[Mob] = []
	for mob: Mob in client.field.mobs:
		if not mob.is_friendly():
			found.append(mob)
	return found


func test_attacks_skip_the_friendly_mob() -> void:
	await client.start("Hero", PRIMROSE_HILL)
	var bunny: Mob = _spawn_bunny()
	assert_not_null(bunny)
	assert_true(bunny.is_friendly())
	assert_false(bunny.can_be_hit(), "no target search takes it")
	var body: Rect2i = bunny.get_body_area()
	assert_true(body.has_area())
	var only_bunny: Array[Mob] = [bunny]
	var center: Vector2i = body.get_center()
	assert_null(
		CharacterAttack.find_in_bands(only_bunny, body.position.x - 100, body.position.x - 100, body.end.x, center.y),
		"a shot passes through it",
	)
	var stage_mob: Mob = _stage_mobs()[0]
	assert_true(stage_mob.can_be_hit(), "the other mobs are targets as usual")
	# Swinging on top of it sends an attack without targets.
	client.field.player.controller.place(center.x, body.end.y, 0.0, 0.0, 0, bunny.playback.foothold)
	client.sent.clear()
	client.field.player.try_attack(client.field.time_ms, client.field.mobs)
	client.step(40)
	for attack: Dictionary in client.sent_with_op(Packet.MELEE_ATTACK):
		assert_eq(attack["targets"], [], "nothing is sent for the bunny")


func test_controlled_mobs_chase_the_friendly_mob_until_provoked() -> void:
	await client.start("Hero", PRIMROSE_HILL)
	var mobs: Array[Mob] = _stage_mobs()
	assert_eq(mobs.size(), 8)
	for mob: Mob in mobs:
		assert_true(mob.controlled)
		assert_null(mob.controller.target, "nothing to chase before the bunny comes")
	var bunny: Mob = _spawn_bunny()
	client.step(2)
	for mob: Mob in mobs:
		assert_eq(mob.controller.target, bunny.playback, "mob %d chases the bunny" % mob.object_id)
		assert_true(mob.is_chasing_friendly())
	assert_null(bunny.controller.target, "the bunny chases nothing")
	# A player's aggro wins, and is kept over the bunny.
	var provoked: Mob = mobs[0]
	provoked.provoke(client.field.player)
	assert_eq(provoked.controller.target, client.field.player.controller)
	client.step(5)
	assert_eq(provoked.controller.target, client.field.player.controller)
	assert_false(provoked.is_chasing_friendly())
	# A mob that gave its chase up takes the bunny again on the next update.
	provoked.controller.set_target(null)
	client.step(1)
	assert_eq(provoked.controller.target, bunny.playback)


func test_a_mob_someone_else_controls_is_left_alone() -> void:
	await client.start("Hero", World.HENESYS)
	var bob: ClientSession = client.join_other("Bob", PRIMROSE_HILL)
	client.harness.server.set_field(World.own_session(client), PRIMROSE_HILL)
	assert_true(await World.wait_for_map(client, PRIMROSE_HILL))
	var bunny: Mob = _spawn_bunny()
	client.step(3)
	assert_eq(World.server_field(client).mobs[bunny.object_id].controller, bob)
	for mob: Mob in _stage_mobs():
		assert_false(mob.controlled)
		assert_null(mob.controller.target, "only its controller sets a chase target")
	client.step(30)
	assert_eq(client.sent_with_op(Packet.MOB_HIT_BY_MOB), [] as Array[Dictionary])


func test_a_touching_mob_is_reported_and_the_red_gauge_shows() -> void:
	await client.start("Hero", PRIMROSE_HILL)
	var bunny: Mob = _spawn_bunny()
	var server: ServerField = World.server_field(client)
	var placed: ServerMob = server.mobs[bunny.object_id]
	var gauge: MobHpGauge = World.hp_gauge(bunny)
	assert_false(gauge.visible)
	# The flyers reach the bunny on their own (frames run in between: the body rects follow the drawn positions).
	var touched: bool = false
	for round_index: int in 2000:
		client.step(3)
		await wait_process_frames(1)
		if not client.sent_with_op(Packet.MOB_HIT_BY_MOB).is_empty():
			touched = true
			break
	assert_true(touched, "a chasing mob touched the bunny")
	var request: Dictionary = client.sent_with_op(Packet.MOB_HIT_BY_MOB)[0]
	assert_eq(int(request["victim_id"]), bunny.object_id)
	assert_eq(int(request["character_id"]), client.connection.character_id)
	assert_false(World.find_mob(client.field, int(request["attacker_id"])).is_friendly())
	assert_true(MobData.is_hit_action(bunny.action), "its controller starts hit1 at once")
	client.step(3)
	@warning_ignore("integer_division")
	assert_eq(gauge.percent, placed.hp * 100 / placed.max_hp)
	assert_eq(gauge.get_fill_color(), MobHpGauge.FRIENDLY_FILL_COLOR)
	assert_true(gauge.visible)
	# At most one request per 1500 ms, however many mobs touch it.
	client.sent.clear()
	@warning_ignore("integer_division")
	client.step(FriendlyMobs.CONTACT_INTERVAL_MS / GameClock.TICK_MS - 5)
	assert_lte(client.sent_with_op(Packet.MOB_HIT_BY_MOB).size(), 1)


func test_the_bunnys_death_frees_its_chasers() -> void:
	await client.start("Hero", PRIMROSE_HILL)
	var bunny: Mob = _spawn_bunny()
	client.step(2)
	var server: ServerField = World.server_field(client)
	server.kill_friendly_mob(server.mobs[bunny.object_id])
	client.step(3)
	assert_true(bunny.is_dead(), "the normal death (die1)")
	for mob: Mob in _stage_mobs():
		assert_null(mob.controller.target, "mob %d lost its target" % mob.object_id)
		assert_false(mob.is_chasing_friendly())


func test_server_driven_reactors_play_their_state_changes() -> void:
	await client.start("Hero", PRIMROSE_HILL)
	var server: ServerField = World.server_field(client)
	var flower: Dictionary = server.find_reactor(FIRST_FLOWER)
	var moon: Dictionary = server.find_reactor(MOON)
	var flower_view: ReactorView = client.field.reactors[int(flower["object_id"])]
	var moon_view: ReactorView = client.field.reactors[int(moon["object_id"])]
	assert_false(flower_view.can_be_hit(client.field.time_ms + 1000), "a blank state has no hit event")
	assert_false(moon_view.can_be_hit(client.field.time_ms + 1000), "the moon has no events")
	server.set_reactor_state(flower, 1, 0)
	client.step(2)
	assert_eq(flower_view.state, 0, "the old state's hit animation plays first")
	assert_true(flower_view.busy or flower_view.get_box().has_area(), "the flower grows")
	# 12 frames of 130 ms.
	@warning_ignore("integer_division")
	client.step(12 * 130 / GameClock.TICK_MS + 3)
	assert_eq(flower_view.state, 1, "then it holds the grown flower")
	assert_eq(flower_view.get_box().size, Vector2i(39, 43))
	for state: int in range(1, MOON_FULL_STATE + 1):
		server.set_reactor_state(moon, state)
		@warning_ignore("integer_division")
		client.step((1350 if state == MOON_FULL_STATE else 150) / GameClock.TICK_MS + 3)
		assert_eq(moon_view.state, state)
	assert_eq(moon_view.get_box().size, Vector2i(321, 324), "the full moon stays")
