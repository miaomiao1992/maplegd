## The client Field's mobs on a CW mob map (the Empty House, 4 of mob 9): what the server spawns
## shows in field.mobs, the client controls the mobs the server gives it and sends their moves,
## its attack's HP indicator reaches the mob's gauge, a kill keeps the mob listed for its death
## animation and then removes it, the respawn comes back, and a killed mob still dies while new
## hits keep arriving.
extends "res://test/fixtures/cw_test.gd"

const ClientFixture := preload("res://test/integration/client/client_helpers.gd")
const World := preload("res://test/integration/client/world_helpers.gd")

var client: ClientFixture


func before_each() -> void:
	client = ClientFixture.new(self)


func after_each() -> void:
	client.free_field()


## Another character entered first and controls every mob; it sends no moves, so the
## client (arriving through Henesys' portal in03) shows them where the server has them.
func test_entering_a_mob_map_shows_the_servers_mobs() -> void:
	await client.start("Hero", World.HENESYS)
	var bob: ClientSession = client.join_other("Bob", World.EMPTY_HOUSE)
	assert_true(await World.use_portal(client, "in03"), "the client moved in")
	client.step(5)
	var field: Field = client.field
	var server: ServerField = World.server_field(client)
	var pairs: Array = World.mob_pairs(field)
	assert_eq(pairs.size(), 6, "the Empty House fills its 6 points")
	assert_eq(pairs, World.server_mob_pairs(server))
	for mob: Mob in field.mobs:
		var placed: ServerMob = server.mobs[mob.object_id]
		assert_eq(mob.template_id, World.MOB_EMPTY_HOUSE)
		assert_eq(placed.controller, bob, "the first character controls it")
		assert_false(mob.controlled, "mob %d is not the client's" % mob.object_id)
		assert_eq(
			Vector2i(roundi(mob.playback.x), roundi(mob.playback.y)),
			Vector2i(placed.x, placed.y),
			"mob %d stands where the server has it" % mob.object_id,
		)
	client.step(60)
	assert_eq(client.sent_with_op(Packet.MOB_MOVE), [] as Array[Dictionary])


## Alone on the map the client controls every mob: their moves go to the server, which
## keeps where each one says it is.
func test_the_client_controls_its_mobs_and_sends_their_moves() -> void:
	await client.start("Hero", World.EMPTY_HOUSE)
	var field: Field = client.field
	var server: ServerField = World.server_field(client)
	var own: ClientSession = World.own_session(client)
	assert_eq(World.mob_pairs(field), [[1, 9], [2, 9], [3, 9], [4, 9], [5, 9], [6, 9]])
	for mob: Mob in field.mobs:
		assert_true(mob.controlled, "mob %d is the client's" % mob.object_id)
		assert_eq(server.mobs[mob.object_id].controller, own)
	client.step(100)
	var moves: Array[Dictionary] = client.sent_with_op(Packet.MOB_MOVE)
	var moved: Dictionary[int, Dictionary] = { }
	for move: Dictionary in moves:
		moved[int(move["id"])] = move
	var keys: Array = moves[0].keys()
	keys.sort()
	assert_eq(
		keys,
		["action", "foothold_id", "id", "op", "path", "skill_id", "wants_attack", "x", "y"],
	)
	var ids: Array = moved.keys()
	ids.sort()
	assert_eq(ids, [1, 2, 3, 4, 5, 6], "every mob sent moves within 3 s")
	for id: int in moved:
		var last: Dictionary = moved[id]
		assert_eq(
			Vector2i(server.mobs[id].x, server.mobs[id].y),
			Vector2i(int(last["x"]), int(last["y"])),
			"the server keeps mob %d's last reported position" % id,
		)


## The HP indicator goes to the attacker only (server_field.gd): the client's own hit fills
## its gauge; another character's hit leaves the client's gauge unset.
func test_the_hp_indicator_reaches_the_attackers_mob_gauge() -> void:
	await client.start("Hero", World.EMPTY_HOUSE)
	var field: Field = client.field
	var server: ServerField = World.server_field(client)
	var bob: ClientSession = client.join_other("Bob", World.EMPTY_HOUSE)
	client.step(2)
	var bobs_target: Mob = World.find_mob(field, 2)
	client.harness.send(bob, World.melee(2, 50))
	client.step(3)
	assert_eq(server.mobs[2].hp, server.mobs[2].max_hp - 50, "Bob's hit lowers the HP")
	assert_eq(World.hp_gauge(bobs_target).percent, -1, "no indicator for someone else's hit")
	var target: Mob = World.find_mob(field, 1)
	var gauge: MobHpGauge = World.hp_gauge(target)
	assert_not_null(gauge, "a spawned mob has its gauge")
	assert_false(gauge.visible, "hidden before any indicator")
	client.connection.send(World.melee(1, 10))
	client.step(3)
	var hit: ServerMob = server.mobs[1]
	assert_eq(hit.hp, hit.max_hp - 10)
	assert_eq(gauge.percent, hit.get_hp_percent())
	assert_eq(gauge.percent, 92, "142 HP - 10")
	assert_true(gauge.visible, "the indicator shows the gauge")


## A kill: the mob stays listed while it plays its death, then leaves field.mobs and is freed;
## the spawn point brings a new mob (a new object id) back.
func test_a_kill_removes_the_mob_and_the_respawn_comes_back() -> void:
	await client.start("Hero", World.EMPTY_HOUSE)
	var field: Field = client.field
	var server: ServerField = World.server_field(client)
	var bob: ClientSession = client.join_other("Bob", World.EMPTY_HOUSE)
	client.step(2)
	var victim: Mob = World.find_mob(field, 1)
	World.kill(client, bob, server.mobs[1])
	client.step(3)
	assert_false(server.mobs.has(1), "the server removed it")
	assert_true(field.mobs.has(victim), "still listed while it dies")
	assert_true(victim.is_dead())
	var gone: bool = client.step_until(
		func() -> bool:
			return not field.mobs.has(victim),
		100,
	)
	assert_true(gone, "the death animation ends")
	await wait_process_frames(2)
	assert_false(is_instance_valid(victim), "and the mob is freed")
	assert_eq(World.mob_pairs(field), [[2, 9], [3, 9], [4, 9], [5, 9], [6, 9]])
	var back: bool = client.step_until(
		func() -> bool:
			return field.mobs.size() == 6,
		2000,
	)
	# Within a minute: the point also waits while another mob stands within 100 px of it.
	assert_true(back, "the spawn point respawns")
	assert_eq(World.mob_pairs(field), World.server_mob_pairs(server))
	assert_eq(World.mob_pairs(field).back(), [8, 9], "a new object id (7 was its drop)")
	assert_true(World.find_mob(field, 8).controlled, "the client controls the new mob")


static func name_tags(mob: Mob) -> Array[Node]:
	return mob.find_children("*", "MobNameTag", true, false)


## ui-drawing.md "Mobs": a mob's name tag is built with its gauge on the first
## HP indicator, which only the attacker gets (live-confirmed CW behavior). So
## no mob shows a name before an indicator, and a mob only someone else hit
## shows neither name nor gauge to the client.
func test_name_tag_appears_only_with_the_first_indicator() -> void:
	await client.start("Hero", World.EMPTY_HOUSE)
	var field: Field = client.field
	for mob: Mob in field.mobs:
		assert_eq(name_tags(mob), [] as Array[Node], "no name before an indicator")
	var bob: ClientSession = client.join_other("Bob", World.EMPTY_HOUSE)
	client.step(2)
	client.harness.send(bob, World.melee(2, 50))
	client.step(3)
	var bobs_target: Mob = World.find_mob(field, 2)
	assert_eq(name_tags(bobs_target), [] as Array[Node], "someone else's hit builds no name")
	assert_false(World.hp_gauge(bobs_target).visible)
	var target: Mob = World.find_mob(field, 1)
	client.connection.send(World.melee(1, 10))
	client.step(3)
	var tags: Array[Node] = name_tags(target)
	assert_eq(tags.size(), 1, "the first indicator builds the tag")
	var tag := tags[0] as MobNameTag
	assert_true(tag.visible, "shown with the gauge")
	assert_true(World.hp_gauge(target).visible)
	var texts: PackedStringArray = []
	for text: Node in tag.find_children("*", "UiText", true, false):
		texts.append((text as UiText).text)
	assert_has(texts, Assets.mob(target.template_id).mob_name)
	client.connection.send(World.melee(1, 10))
	client.step(3)
	assert_eq(name_tags(target).size(), 1, "built once")


## A hit waiting to land, due at [param due_ms].
static func queued_hit(due_ms: int, damage: int) -> Mob.QueuedHit:
	var hit := Mob.QueuedHit.new()
	hit.due_ms = due_ms
	hit.damage = damage
	return hit


## mobs.md 27: the death waits for the hits that were in flight when the kill arrived, and no longer.
## Hits queued after the kill are wasted (the server ignores damage on a dead mob), so an attacker fast
## enough to queue a new hit before the queue drains cannot hold a killed mob up.
func test_a_killed_mob_dies_while_new_hits_keep_arriving() -> void:
	await client.start("Hero", World.EMPTY_HOUSE)
	var field: Field = client.field
	var server: ServerField = World.server_field(client)
	var bob: ClientSession = client.join_other("Bob", World.EMPTY_HOUSE)
	client.step(2)
	var victim: Mob = World.find_mob(field, 1)
	victim.queue(queued_hit(field.time_ms + 300, 10))
	World.kill(client, bob, server.mobs[1])
	client.step()
	assert_false(victim.is_dead(), "the hit in flight still has to land")
	var died: bool = false
	for tick: int in 40:
		# Each tick queues another hit due later than the last: the queue never empties on its own.
		victim.queue(queued_hit(field.time_ms + 300, 10))
		client.step()
		if victim.is_dead():
			died = true
			break
	assert_true(died, "the mob dies with the hit that was in flight")
