## The client Field's map: reactors (shown, hit until they break, their loot), map changes
## (a portal request, the /goto GM command, one while a drop is still flying), and the field's
## effects (the time-limit and server timers, item weather, server field effects).
extends "res://test/fixtures/cw_test.gd"

const ClientFixture := preload("res://test/integration/client/client_helpers.gd")
const World := preload("res://test/integration/client/world_helpers.gd")

## The weather item the probes use (it has a floating notice).
const WEATHER_ITEM: int = 5120000
## The dev tools' bindings are read and written here, never in the user's own file.
const TMP_DIR: String = "user://gut_tmp/client"
const DEV_TOOLS_PATH: String = "user://gut_tmp/client/dev_tools.cfg"

var client: ClientFixture
var _dev_tools_path: String


func before_each() -> void:
	_dev_tools_path = DevToolsClient.config_path
	DirAccess.make_dir_recursive_absolute(TMP_DIR)
	DirAccess.remove_absolute(DEV_TOOLS_PATH)
	DevToolsClient.config_path = DEV_TOOLS_PATH
	client = ClientFixture.new(self)


func after_each() -> void:
	client.free_field()
	DevToolsClient.config_path = _dev_tools_path


## The template ids of [param field]'s NPCs, sorted.
func _npc_ids(field: Field) -> Array:
	var ids: Array = []
	for npc: Npc in field.npcs:
		ids.append(npc.template_id)
	ids.sort()
	return ids


## How many one-shot effects play under [param node].
func _one_shots(node: Node) -> int:
	return node.find_children("*", "OneShotEffect", true, false).size()


## The server's 5 reactors show in field.reactors where it has them, in their state.
func test_reactors_show_in_the_field() -> void:
	await client.start("Hero", World.REACTOR_MAP)
	var field: Field = client.field
	var server: ServerField = World.server_field(client)
	var ids: Array = field.reactors.keys()
	ids.sort()
	assert_eq(ids, [1, 2, 3, 4, 5])
	var shown: Array = []
	for id: int in ids:
		var view: ReactorView = field.reactors[id]
		var placed: Dictionary = server.reactors[id]
		assert_eq(view.object_id, id)
		assert_eq(view.state, int(placed["state"]))
		assert_eq(Vector2i(view.position), Vector2i(int(placed["x"]), int(placed["y"])))
		assert_true(view.is_inside_tree())
		shown.append([id, view.template.id, view.state, Vector2i(view.position), view.flipped])
	assert_snapshot("client/world/reactor_map_reactors", shown)


## The client's hit requests move the reactor through its states; the breaking hit makes
## the server drop its loot and remove it: the view plays its last hit, frees itself and
## leaves field.reactors.
func test_hitting_a_reactor_changes_its_state_until_it_breaks() -> void:
	await client.start("Hero", World.REACTOR_MAP)
	var field: Field = client.field
	var server: ServerField = World.server_field(client)
	# Past the reactors' fade-in, when they can be hit.
	client.step(200)
	var view: ReactorView = field.reactors[1]
	var states: Array = []
	for hit: int in 3:
		client.connection.send(ReactorPackets.reactor_hit(1, 0, 0, 0))
		client.step(34)
		states.append([view.state, int(server.reactors[1]["state"])])
	assert_eq(states, [[1, 1], [2, 2], [3, 3]], "client and server states per hit")
	assert_true(field.drops.is_empty(), "no loot before it breaks")
	client.connection.send(ReactorPackets.reactor_hit(1, 0, 0, 0))
	client.step(3)
	assert_false(bool(server.reactors[1]["alive"]), "the fourth hit breaks it")
	assert_true(field.reactors.has(1), "listed while its last hit plays")
	var loot: Array = []
	for drop: DropView in field.drops.values():
		assert_eq(drop.source_id, 1, "dropped by the reactor")
		loot.append([drop.item_id, drop.meso])
	assert_eq(field.drops.keys(), server.drops.keys())
	# In drop order: the server shuffles with its seeded random (B23 fixed the
	# global generator it used to draw from).
	assert_snapshot("client/world/reactor_break_loot", loot)
	var freed: bool = false
	for tick: int in 100:
		client.step()
		await wait_process_frames(1)
		if not is_instance_valid(view):
			freed = true
			break
	assert_true(freed, "the broken reactor frees itself")
	assert_false(field.reactors.has(1), "and leaves field.reactors")
	assert_eq(field.reactors.size(), 4)


## Henesys' portal in03 (to the Empty House): the client stays on the old map while it fades
## out, then the new map's mobs come and the old map's NPCs are gone.
func test_a_portal_request_changes_the_map_after_the_fade() -> void:
	await client.start("Hero", World.HENESYS)
	var field: Field = client.field
	var old_npcs: Array[Npc] = field.npcs.duplicate()
	assert_false(old_npcs.is_empty(), "Henesys has NPCs")
	var old_map: MapScene = field.map
	var portal: PortalData = field.data.find_portal("in03")
	client.connection.send(TransferPackets.transfer_field("in03", portal.x, portal.y))
	client.step(3)
	assert_eq(field.map_id, World.HENESYS, "still fading out")
	assert_eq(field.map, old_map)
	assert_true(await World.wait_for_map(client, World.EMPTY_HOUSE), "the map changed")
	client.step(5)
	await wait_process_frames(2)
	assert_eq(field.data.portals.size(), Assets.map(World.EMPTY_HOUSE).portals.size())
	assert_not_null(field.player, "the character stands in the new map")
	# A same-channel change fades in over 150 ms (a live recording).
	assert_eq(field._fade_in_length_ms, Field.MAP_FADE_IN_MS, "the short fade-in")
	assert_ne(field.map, old_map)
	assert_false(is_instance_valid(old_map), "the old map is freed")
	for npc: Npc in old_npcs:
		assert_false(is_instance_valid(npc), "Henesys' NPCs are gone")
	assert_eq(_npc_ids(field), [], "the Empty House has no NPCs")
	assert_eq(World.mob_pairs(field), World.server_mob_pairs(World.server_field(client)))
	assert_eq(field.mobs.size(), 6)
	var entered: Array[Dictionary] = client.sent_with_op(Packet.ENTER_FIELD)
	assert_eq(int(entered.back()["map_id"]), World.EMPTY_HOUSE, "the client entered it")


## The local session is an admin: /goto kerning sends it to Kerning City.
func test_the_goto_command_changes_the_map() -> void:
	await client.start("Hero", World.EMPTY_HOUSE)
	var field: Field = client.field
	var old_mobs: Array[Mob] = field.mobs.duplicate()
	client.connection.send(ChatPackets.command("/goto kerning"))
	assert_true(await World.wait_for_map(client, World.KERNING), "the map changed")
	client.step(5)
	await wait_process_frames(2)
	for mob: Mob in old_mobs:
		assert_false(is_instance_valid(mob), "the old map's mobs are gone")
	assert_true(field.mobs.is_empty(), "Kerning City has no mobs")
	assert_snapshot("client/world/kerning_npcs", _npc_ids(field))
	assert_false(field.npcs.is_empty())


## A drop flying to the client when the map changes goes with the old map; the new map
## runs on without it.
func test_a_map_change_while_a_drop_is_leaving() -> void:
	await client.start("Hero", World.HENESYS)
	var field: Field = client.field
	var feet := Vector2i(int(field.player.controller.x), int(field.player.controller.y))
	var stats: CharacterStats = ServerHarness.make_stats("Bob")
	stats.meso = 1000
	var bob: ClientSession = client.harness.join("Bob", World.HENESYS, stats)
	client.harness.send(bob, InventoryPackets.meso_drop(40, feet.x, feet.y))
	client.step(4)
	var drop: DropView = field.drops.values()[0]
	assert_true(client.step_until(drop.is_pickable, 100))
	field.hud.key_router.action_handler.call(KeyMapData.ACTION_PICK_UP, false)
	client.step(2)
	assert_eq(drop.state, DropView.State.LEAVING, "flying to the client")
	assert_true(field.drops.is_empty())
	client.connection.send(ChatPackets.command("/goto kerning"))
	assert_true(await World.wait_for_map(client, World.KERNING))
	await wait_process_frames(2)
	assert_false(is_instance_valid(drop), "it went with the old map")
	client.step(40)
	assert_true(field.drops.is_empty())
	assert_eq(field.player_stats.meso, 40, "the pickup still counted")


## A time-limit map (the Subway Depot, 5940 s) shows the field timer; leaving ends it.
func test_a_time_limit_map_shows_the_field_timer() -> void:
	await client.start("Hero", World.SUBWAY_DEPOT)
	var field: Field = client.field
	var timer: FieldTimer = field.hud.field_timer
	assert_not_null(timer, "the HUD timer shows")
	assert_true(is_instance_valid(timer) and timer.is_inside_tree())
	var left_ms: int = timer.end_ms - field.time_ms
	assert_between(left_ms, 5939000, 5940000, "5940 s left")
	client.connection.send(ChatPackets.command("/goto kerning"))
	assert_true(await World.wait_for_map(client, World.KERNING))
	assert_null(field.hud.field_timer, "a map change ends it")


## The server's clock message (type 2) starts the timer; CLOCK_DESTROY removes it.
func test_a_server_clock_shows_the_timer_until_destroyed() -> void:
	await client.start("Hero", World.HENESYS)
	var field: Field = client.field
	assert_null(field.hud.field_timer, "Henesys has no timer")
	var session: ClientSession = World.own_session(client)
	session.send_to_client(ClockPackets.clock_timer(90))
	client.step(1)
	var timer: FieldTimer = field.hud.field_timer
	assert_not_null(timer)
	assert_eq(timer.end_ms - field.time_ms, 90000)
	client.step(10)
	assert_eq(timer.end_ms - field.time_ms, 89700, "it counts down on the field clock")
	session.send_to_client(ClockPackets.clock_destroy())
	client.step(1)
	assert_null(field.hud.field_timer)
	await wait_process_frames(2)
	assert_false(is_instance_valid(timer), "freed")


## Item weather: the particles start with the sender's line in chat (type WEATHER); item 0
## ends it, and a map change drops a running one.
func test_weather_shows_and_clears() -> void:
	await client.start("Hero", World.HENESYS)
	var field: Field = client.field
	var session: ClientSession = World.own_session(client)
	session.send_to_client(InventoryPackets.weather(WEATHER_ITEM, "Bob", "hello", 10))
	client.step(1)
	assert_eq(field.hud.weather_view.item_id, WEATHER_ITEM, "the weather runs")
	var line: Array = field.hud.chat_log.lines.back()
	assert_eq([line[0], line[1]], [ChatType.WEATHER, "Bob : hello"])
	session.send_to_client(InventoryPackets.weather(0))
	client.step(1)
	assert_eq(field.hud.weather_view.item_id, 0, "item 0 ends it")
	session.send_to_client(InventoryPackets.weather(WEATHER_ITEM, "Bob", "again", 10))
	client.step(1)
	assert_eq(field.hud.weather_view.item_id, WEATHER_ITEM)
	client.connection.send(ChatPackets.command("/goto kerning"))
	assert_true(await World.wait_for_map(client, World.KERNING))
	assert_eq(field.hud.weather_view.item_id, 0, "the map change cleared it")


## Field effects: a summon animation plays on the map's top layer; an effect screen
## (the KPQ clear screen) plays on the HUD.
func test_field_effects_play_their_animations() -> void:
	await client.start("Hero", World.HENESYS)
	var field: Field = client.field
	var session: ClientSession = World.own_session(client)
	var on_map: int = _one_shots(field.map)
	session.send_to_client(FieldEffectPackets.field_effect(FieldEffectPackets.SUMMON, { "n": 0, "x": 0, "y": 0 }))
	client.step(1)
	assert_eq(_one_shots(field.map), on_map + 1, "the summon animation plays")
	var on_hud: int = _one_shots(field.hud)
	session.send_to_client(FieldEffectPackets.field_effect(FieldEffectPackets.SCREEN, { "path": "quest/party/clear" }))
	client.step(1)
	assert_eq(_one_shots(field.hud), on_hud + 1, "the effect screen plays")


## The grab button picks up your own character without the pickup armed, and letting go throws it. Nothing is
## bound until an admin binds it: a mouse without a 4th and 5th button has neither to press.
func test_the_grab_button_holds_your_own_character() -> void:
	await client.start("Hero", World.REACTOR_MAP)
	var tools: DevToolsClient = client.field.dev_tools
	tools.admin = true
	tools.pickup = false
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_XBUTTON2
	press.pressed = true
	assert_false(tools.handle_input(press), "unbound, so the press goes through")
	tools.set_grab_button(MOUSE_BUTTON_XBUTTON2)
	assert_true(tools.handle_input(press), "the press is taken")
	assert_true(bool(tools.get(&"_held_local")), "holding your character")
	var release: InputEventMouseButton = press.duplicate()
	release.pressed = false
	assert_true(tools.handle_input(release))
	assert_false(bool(tools.get(&"_held_local")), "let go")


## One button can't do both jobs: binding it to the vacuum takes it off the grab.
func test_a_button_does_one_dev_job() -> void:
	await client.start("Hero", World.REACTOR_MAP)
	var tools: DevToolsClient = client.field.dev_tools
	tools.admin = true
	tools.set_grab_button(MOUSE_BUTTON_MIDDLE)
	tools.set_vacuum_button(MOUSE_BUTTON_XBUTTON1)
	assert_eq(tools.grab_button, MOUSE_BUTTON_MIDDLE, "the two sit side by side")
	tools.set_vacuum_button(MOUSE_BUTTON_MIDDLE)
	assert_eq(tools.grab_button, MOUSE_BUTTON_NONE, "the grab gives the button up")
	assert_eq(tools.vacuum_button, MOUSE_BUTTON_MIDDLE)


## A bound button is kept in the dev tools' own file, so the next session has it; a button that can no longer be
## bound is read back as unbound.
func test_the_bound_buttons_outlive_the_session() -> void:
	await client.start("Hero", World.REACTOR_MAP)
	var tools: DevToolsClient = client.field.dev_tools
	tools.set_grab_button(MOUSE_BUTTON_MIDDLE)
	tools.set_vacuum_button(MOUSE_BUTTON_XBUTTON1)
	var later := DevToolsClient.new(client.field)
	assert_eq(later.grab_button, MOUSE_BUTTON_MIDDLE, "the grab is read back")
	assert_eq(later.vacuum_button, MOUSE_BUTTON_XBUTTON1, "and the vacuum's")
	var config := ConfigFile.new()
	config.load(DevToolsClient.config_path)
	config.set_value(DevToolsClient.BINDINGS_SECTION, DevToolsClient.GRAB_KEY, MOUSE_BUTTON_LEFT)
	config.save(DevToolsClient.config_path)
	assert_eq(DevToolsClient.new(client.field).grab_button, MOUSE_BUTTON_NONE, "left click is not bindable")


## Ctrl+Shift+D opens the window and Ctrl+Shift+M the map viewer. A bare F8 is the Godot editor's "stop the
## running project", so no dev tool may sit on it (or on any other bare F key).
func test_the_dev_tools_keys_leave_the_editors_f_keys_alone() -> void:
	await client.start("Hero", World.REACTOR_MAP)
	var tools: DevToolsClient = client.field.dev_tools
	tools.admin = true
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_F8
	assert_false(tools.handle_key(key), "F8 is the editor's")
	key.keycode = DevToolsClient.WINDOW_KEY
	assert_false(tools.handle_key(key), "the letter alone is not it either")
	key.ctrl_pressed = true
	key.shift_pressed = true
	assert_true(tools.handle_key(key), "Ctrl+Shift+D")
	assert_true(tools.is_open(), "the window opens")
	assert_true(tools.handle_key(key), "and closes again")
	assert_false(tools.is_open())
	tools.admin = false
	assert_false(tools.handle_key(key), "no key at all for anyone else")


## Arriving at another map takes the keyboard from the chat box.
func test_map_change_closes_the_chat_box() -> void:
	await client.start("Hero", World.REACTOR_MAP)
	var chat: ChatInput = client.field.hud.status_bar.chat_input
	chat.open()
	assert_true(chat.typing)
	client.harness.server.set_field(client.own_session(), 10001002)
	var arrived: bool = await wait_until(
		func() -> bool:
			client.step()
			return client.field.map_id == 10001002,
		5.0,
	)
	assert_true(arrived)
	assert_false(chat.typing, "closed on arrival")


## Shift+F8 opens the admin's map viewer on the character's map; it asks the server who is where, and a click on a spot
## of another map teleports the character there.
func test_the_map_viewer_teleports_to_the_clicked_spot() -> void:
	await client.start("Hero", World.HENESYS)
	var tools: DevToolsClient = client.field.dev_tools
	tools.admin = true
	# The viewer's graph of every map takes seconds to load: two maps stand in for it.
	var nodes: Array[MapGraph.MapNode] = [
		MapGraph.make_node(Assets.map(World.HENESYS)),
		MapGraph.make_node(Assets.map(World.EMPTY_HOUSE)),
	]
	MapGraph._shared[Assets.root] = MapGraph.from_nodes(nodes)
	tools.toggle_map_viewer()
	assert_true(tools.is_open(), "the viewer takes the gameplay keys")
	await wait_process_frames(3)
	client.step(5)
	var viewer: MapViewer = tools.map_viewer
	assert_eq(viewer.current_map, World.HENESYS)
	assert_eq(viewer.get_node(MapViewer.BOXES).get_child_count(), 2)
	var box: MapViewerBox = viewer.get_node(MapViewer.BOXES).get_node("Map%d" % World.HENESYS)
	assert_eq(box.get_node(MapViewerBox.PLAYER_MARKERS).get_child_count(), 1, "the server's answer: you")
	var spot: PortalData = Assets.map(World.EMPTY_HOUSE).find_portal("out00")
	viewer.teleport_requested.emit(World.EMPTY_HOUSE, spot.x, spot.y - 20)
	assert_false(viewer.visible, "a teleport closes the viewer")
	assert_true(await World.wait_for_map(client, World.EMPTY_HOUSE), "the map changed")
	client.step(5)
	await wait_process_frames(2)
	assert_almost_eq(client.field.player.position.x, float(spot.x), 2.0, "at the clicked spot")
	MapGraph._shared.erase(Assets.root)
