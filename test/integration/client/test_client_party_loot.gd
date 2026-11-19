## Party Pick-Up Rights on the client (social.md "Party" 8; drops.md 20a-20f; ui-drawing.md "User List"): the
## Party tab's label, tooltip and button (three modes, one click a second), the chat lines, and the drops: dimmed
## while the character has no rights on them, restored by the server's message, a member list or the drop's own
## timer, and never asked for meanwhile.
extends "res://test/fixtures/cw_test.gd"

const PeopleFixture := preload("res://test/integration/client/people_helpers.gd")
const World := preload("res://test/integration/client/world_helpers.gd")
const UiHelpers := preload("res://test/ui/ui_helpers.gd")
## Pig: 128 HP.
const PIG: int = 8
const TICK_MS: int = 30

var client: PeopleFixture
var bob: ClientSession


func before_each() -> void:
	client = PeopleFixture.new(self)


func after_each() -> void:
	client.free_field()


## Hero (the client) and Bob in Henesys, in one party led by Hero ([param hero_leads]) or by Bob.
func start_party(hero_leads: bool) -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	bob = client.join_beside("Bob", ServerHarness.HENESYS)
	client.step(3)
	if hero_leads:
		client.field.party_client.invite("Bob")
		client.step(3)
		client.harness.send(bob, PartyPackets.party_reply(client.connection.character_id, PartyPackets.INVITE_ACCEPTED))
	else:
		client.harness.send(bob, PartyPackets.party_request(PartyPackets.INVITE_PLAYER, { "name": "Hero" }))
		client.step(3)
		client.answer_notice(client.request_notices()[0], true)
	client.step(3)
	await wait_process_frames(1)
	assert_true(client.field.party_client.is_in_party())
	assert_eq(client.field.party_client.is_leader(), hero_leads)


## The User List on its Party tab.
func open_party_tab() -> UserListWindow:
	client.field.hud.toggle_user_list(UserListWindow.Tab.PARTY)
	await wait_process_frames(1)
	return client.field.hud.user_list_window


func label_of(window: UserListWindow) -> String:
	return (window.get_node(UserListWindow.PICKUP_LABEL) as UiText).text


func pickup_button(window: UserListWindow) -> TextureButton:
	return window.get_node("Party/Pickup")


func loot_requests() -> Array[int]:
	var modes: Array[int] = []
	for message: Dictionary in client.sent_with_op(Packet.PARTY_REQUEST):
		if int(message["action"]) == PartyPackets.SET_LOOT:
			modes.append(int(message["loot_mode"]))
	return modes


## A mouse move over [param at] (window coordinates) of [param window].
func hover(window: UserListWindow, at: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = window.global_position + at
	window._gui_input(motion)
	await wait_process_frames(2)


## Bob kills a Pig at the client's feet, every row of its table dropping; returns the client's drops once they lie
## on the ground.
func bob_kills_a_pig() -> Array[DropView]:
	var spot: Dictionary = client.player_spot()
	var mob: ServerMob = World.server_field(client).spawn_mob(PIG, int(spot["x"]), int(spot["y"]), null, true, -1)
	bob.character.dev.drop_all = true
	client.step(2)
	World.kill(client, bob, mob)
	client.step(2)
	var drops: Array[DropView] = []
	drops.assign(client.field.drops.values())
	assert_gt(drops.size(), 0, "the loot shows")
	for drop: DropView in drops:
		assert_true(client.step_until(drop.is_pickable, 100), "it lands")
	return drops


func spin_alpha(drop: DropView) -> float:
	return (drop.get_node("Spin") as Node2D).modulate.a


func press_pick_up() -> void:
	client.field.hud.key_router.action_handler.call(KeyMapData.ACTION_PICK_UP, false)


## A party's Contribution drop pushed to the client: owned by party [param party_id], [param owner_id] holding the
## priority for [param priority_ms].
func push_drop(drop_id: int, party_id: int, owner_id: int, priority_ms: int) -> DropView:
	var rights := DropRights.new()
	rights.priority_owner_id = owner_id
	var spot: Dictionary = client.player_spot()
	client.own_session().send_to_client(
		DropPackets.drop_enter_field(
			DropPackets.ENTER_EXISTING,
			drop_id,
			0,
			10,
			party_id,
			DropPackets.OWN_PARTY,
			int(spot["x"]),
			int(spot["y"]),
			77,
			0,
			0,
			0,
			rights.to_message(priority_ms),
		)
	)
	client.step()
	return client.field.drops.get(drop_id)


func test_the_leaders_button_cycles_three_modes_one_click_a_second() -> void:
	await start_party(true)
	var window: UserListWindow = await open_party_tab()
	assert_eq(label_of(window), "Pick-Up Rights: Contribution", "a new party's mode")
	var button: TextureButton = pickup_button(window)
	assert_false(button.disabled)
	var before: int = client.log_lines().size()
	button.pressed.emit()
	assert_eq(loot_requests(), [Parties.LOOT_ALL] as Array[int])
	client.step(3)
	assert_eq(label_of(window), "Pick-Up Rights: All")
	assert_eq(
		client.log_lines_since(before),
		[[ChatType.SYSTEM, "The party's item pick-up rights changed to All."]] as Array[Array],
	)
	# 90 ms after the accepted click: dropped silently.
	button.pressed.emit()
	assert_eq(loot_requests(), [Parties.LOOT_ALL] as Array[int])
	@warning_ignore("integer_division")
	client.step(PartyClient.LOOT_CLICK_GAP_MS / TICK_MS - 4)
	button.pressed.emit()
	assert_eq(loot_requests().size(), 1, "960 ms: still inside the second")
	client.step(2)
	button.pressed.emit()
	assert_eq(loot_requests(), [Parties.LOOT_ALL, Parties.LOOT_LEADER] as Array[int])
	client.step(3)
	assert_eq(label_of(window), "Pick-Up Rights: Party Leader")
	@warning_ignore("integer_division")
	client.step(PartyClient.LOOT_CLICK_GAP_MS / TICK_MS)
	button.pressed.emit()
	assert_eq(loot_requests()[-1], Parties.LOOT_CONTRIBUTION, "and around")
	client.step(3)
	assert_eq(label_of(window), "Pick-Up Rights: Contribution")
	assert_eq(
		client.log_lines_since(before).slice(1),
		[
			[ChatType.SYSTEM, "The party's item pick-up rights changed to Party Leader."],
			[ChatType.SYSTEM, "The party's item pick-up rights changed to Contribution."],
		]
		as Array[Array],
	)


func test_a_member_cannot_change_the_mode_and_hears_the_leaders_change() -> void:
	await start_party(false)
	var window: UserListWindow = await open_party_tab()
	assert_true(pickup_button(window).disabled, "the button is the leader's")
	client.field.party_client.cycle_loot()
	assert_eq(loot_requests(), [] as Array[int])
	await wait_process_frames(1)
	assert_eq(client.hud_nodes(NoticeDialog).size(), 1, "the \"not the master\" notice")
	var before: int = client.log_lines().size()
	client.harness.send(bob, PartyPackets.party_request(PartyPackets.SET_LOOT, { "loot_mode": Parties.LOOT_LEADER }))
	client.step(3)
	assert_eq(client.field.party_client.get_loot_mode(), Parties.LOOT_LEADER)
	assert_eq(label_of(window), "Pick-Up Rights: Party Leader")
	assert_eq(
		client.log_lines_since(before),
		[[ChatType.SYSTEM, "The party's item pick-up rights changed to Party Leader."]] as Array[Array],
	)


func test_the_servers_in_combat_refusal_is_a_system_line() -> void:
	await start_party(true)
	var window: UserListWindow = await open_party_tab()
	bob.character.last_active_ms = client.harness.server.now_ms
	var before: int = client.log_lines().size()
	pickup_button(window).pressed.emit()
	assert_eq(loot_requests(), [Parties.LOOT_ALL] as Array[int], "the client makes no combat check")
	client.step(3)
	assert_eq(
		client.log_lines_since(before),
		[[ChatType.SYSTEM, "Loot rules cannot be changed while party members are in combat."]] as Array[Array],
	)
	assert_eq(label_of(window), "Pick-Up Rights: Contribution")


func test_hovering_the_pick_up_text_shows_the_modes_description() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	var window: UserListWindow = await open_party_tab()
	assert_eq(label_of(window), "", "no text without a party")
	assert_eq(window.get_pickup_text_rect(), Rect2())
	await hover(window, Vector2(250, 300))
	assert_null(window.get_node_or_null("ToolTip"), "nor a tooltip")
	client.field.party_client.create()
	client.step(3)
	await wait_process_frames(1)
	var font: Font = Assets.ui_font(UserListWindow.FONT_SIZE)
	var rect: Rect2 = window.get_pickup_text_rect()
	assert_eq(rect.end.x, UserListWindow.PICKUP_RIGHT)
	assert_eq(rect.position.y, UserListWindow.PICKUP_TOP)
	assert_eq(
		rect.size,
		Vector2(TextFormat.text_width(font, label_of(window), UserListWindow.FONT_SIZE), font.get_height(12)),
	)
	for loot_mode: int in Parties.LOOT_MODE_COUNT:
		client.field.party_client.party["loot_mode"] = loot_mode
		window.refresh()
		rect = window.get_pickup_text_rect()
		await hover(window, rect.position + Vector2(1, 1))
		var tip: TextToolTip = window.get_node("ToolTip")
		assert_true(tip.visible)
		var lines: PackedStringArray = "
" \
				.join(UiHelpers.visible_texts(tip)) \
				.split(
			"
"
		)
		assert_eq(" ".join(lines), PartyClient.get_loot_tip(loot_mode))
		assert_gt(lines.size(), 1, "wrapped")
		for line: String in lines:
			assert_lte(
				TextFormat.text_width(font, line, TextToolTip.FONT_SIZE),
				UserListWindow.PICKUP_TIP_WIDTH + 8.0,
				"lines break at 260 px (a word may end just past it)",
			)
		await hover(window, rect.position - Vector2(3, 0))
		assert_false(tip.visible, "left of the text")
		await hover(window, rect.end - Vector2(1, 1))
		assert_true(tip.visible)
		await hover(window, Vector2(rect.end.x - 1, rect.end.y + 1))
		assert_false(tip.visible, "below the text")
	assert_eq(
		PartyClient.get_loot_tip(Parties.LOOT_CONTRIBUTION),
		"The party member who dealt the most damage gets loot priority. After 1 minute, any party member can loot."
		+ " Boss drops are the exception: they use the \"All\" method, so any party member can loot them right away,"
		+ " regardless of damage dealt.",
	)
	assert_eq(PartyClient.get_loot_label(7), "Contribution", "anything unknown reads as Contribution")


func test_a_drop_another_member_has_priority_on_is_dimmed_and_not_asked_for() -> void:
	await start_party(false)
	var drops: Array[DropView] = bob_kills_a_pig()
	for drop: DropView in drops:
		assert_eq(drop.rights.loot_mode, Parties.LOOT_CONTRIBUTION)
		assert_eq(drop.rights.priority_owner_id, bob.character.id)
		assert_true(drop.dimmed)
		assert_almost_eq(spin_alpha(drop), 128.0 / 255.0, 0.001)
		assert_false(client.field.may_pick_up(drop), "the pet's test too")
	press_pick_up()
	assert_eq(client.sent_with_op(Packet.DROP_PICKUP), [] as Array[Dictionary], "no useless request")
	# The server ends the priority (its owner left, or the minute passed).
	World.server_field(client).end_loot_priority_of(bob.character.id)
	client.step(2)
	for drop: DropView in drops:
		assert_true(drop.rights.priority_over)
		assert_false(drop.dimmed)
		assert_eq(spin_alpha(drop), 1.0)
		assert_true(client.field.may_pick_up(drop))
	press_pick_up()
	assert_eq(client.sent_with_op(Packet.DROP_PICKUP).size(), 1)


func test_the_priority_owner_sees_its_drops_at_full_alpha() -> void:
	await start_party(true)
	var spot: Dictionary = client.player_spot()
	var mob: ServerMob = World.server_field(client).spawn_mob(PIG, int(spot["x"]), int(spot["y"]), null, true, -1)
	client.own_session().character.dev.drop_all = true
	client.step(2)
	World.kill(client, client.own_session(), mob)
	client.step(2)
	assert_gt(client.field.drops.size(), 0)
	for drop: DropView in client.field.drops.values():
		assert_eq(drop.rights.priority_owner_id, client.connection.character_id)
		assert_false(drop.rights.priority_over)
		assert_false(drop.dimmed)
		assert_true(client.field.may_pick_up(drop))


func test_the_client_ends_a_priority_itself_a_second_after_its_time() -> void:
	await start_party(false)
	var party_id: int = int(client.field.party_client.party["party_id"])
	var drop: DropView = push_drop(900001, party_id, bob.character.id, 300)
	assert_not_null(drop)
	assert_true(drop.dimmed)
	assert_false(client.field.may_pick_up(drop))
	# 300 ms + 1000 ms after it arrived, with no message from the server.
	@warning_ignore("integer_division")
	client.step(1300 / TICK_MS - 3)
	assert_true(drop.dimmed, "1230 ms")
	client.step(4)
	assert_false(drop.dimmed)
	assert_true(drop.rights.priority_over)
	assert_true(client.field.may_pick_up(drop))
	assert_eq(spin_alpha(drop), 1.0)


func test_another_partys_drop_stays_dimmed_until_a_member_list_names_the_character() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	# A drop that arrives with no time left (a boss's): its priority is over, but it isn't this character's.
	var drop: DropView = push_drop(900002, 4242, 0, 0)
	assert_true(drop.rights.priority_over)
	assert_true(drop.dimmed, "no rights on it")
	assert_false(client.field.may_pick_up(drop))
	client.own_session().send_to_client(DropPackets.drop_priority_over(drop.id))
	client.step()
	assert_true(drop.dimmed, "the priority ending doesn't make it this character's")
	client.own_session().send_to_client(
		DropPackets.drop_member_list(drop.id, 0, false, [client.connection.character_id])
	)
	client.step()
	assert_false(drop.dimmed)
	assert_true(client.field.may_pick_up(drop))


func test_joining_the_drops_party_restores_it() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	bob = client.join_beside("Bob", ServerHarness.HENESYS)
	client.harness.send(bob, PartyPackets.party_request(PartyPackets.CREATE))
	client.step(3)
	var party_id: int = client.harness.world.parties.get_party(bob.character.id).id
	var drop: DropView = push_drop(900003, party_id, 0, 0)
	assert_true(drop.dimmed)
	client.harness.send(bob, PartyPackets.party_request(PartyPackets.INVITE_PLAYER, { "name": "Hero" }))
	client.step(3)
	client.answer_notice(client.request_notices()[0], true)
	client.step(3)
	assert_false(drop.dimmed, "a member of the owning party now")
