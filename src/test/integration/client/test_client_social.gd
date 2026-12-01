## Social flows on the client-side Field (social.md "Whispers and find",
## "Party", "Trade", "Megaphones and notices"; login-and-channels.md
## "Channel change"): whispers in and out, a party invite's notice and its
## OK, the party on the HUD, a trade invite opening the trade window, other
## characters' megaphones, and the channel window with a channel change.
extends "res://test/fixtures/cw_test.gd"

const PeopleFixture := preload("res://test/integration/client/people_helpers.gd")
const UiHelpers := preload("res://test/ui/ui_helpers.gd")
const MEGAPHONE: int = 5070000
const SUPER_MEGAPHONE: int = 5070001

var client: PeopleFixture


func before_each() -> void:
	client = PeopleFixture.new(self)


func after_each() -> void:
	client.free_field()


## Another character at level 10 (megaphones need it) in [param map_id].
func join_level_ten(character_name: String, map_id: int) -> ClientSession:
	return client.harness.join(character_name, map_id, ServerHarness.make_stats(character_name, 10))


func test_a_whisper_to_the_client_is_logged_and_remembered() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	var bob: ClientSession = client.join_other("Bob", 10001002)
	var before: int = client.log_lines().size()
	client.harness.send(bob, ChatPackets.whisper("Hero", "psst"))
	client.step(3)
	assert_eq(client.log_lines_since(before), [[ChatType.WHISPER, "Bob>> psst"]] as Array[Array])
	assert_eq(client.field.whisper_client.history, ["Bob"] as Array[String])


## The client's own whisper has no local echo: the sent line shows on the
## server's answer.
## Below level 10 a whisper isn't sent: SP 6292 in the chat log (CW 1.1.0, 2026-10-29).
func test_no_whispers_below_level_ten() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	client.join_other("Bob", 10001002)
	client.field.whisper_client.partner = "Bob"
	var before: int = client.log_lines().size()
	client.field.hud.status_bar.chat_input.group_submitted.emit(ChatInput.WHISPER_TARGET, "hey Bob")
	assert_eq(client.sent_with_op(Packet.WHISPER), [] as Array[Dictionary])
	assert_eq(
		client.log_lines_since(before),
		[[ChatType.SYSTEM, "You must be Level 10 or higher to send whispers."]] as Array[Array],
	)


func test_a_whisper_from_the_client_echoes_on_the_answer() -> void:
	await client.start("Hero", ServerHarness.HENESYS, ServerHarness.make_stats("Hero", 10))
	var bob: ClientSession = client.join_other("Bob", 10001002)
	client.field.whisper_client.partner = "Bob"
	var before: int = client.log_lines().size()
	client.field.hud.status_bar.chat_input.group_submitted.emit(ChatInput.WHISPER_TARGET, "hey Bob")
	assert_eq(client.sent_with_op(Packet.WHISPER), [ChatPackets.whisper("Bob", "hey Bob")] as Array[Dictionary])
	assert_eq(client.log_lines_since(before), [] as Array[Array], "no echo yet")
	client.step(3)
	assert_eq(client.log_lines_since(before), [[ChatType.WHISPER, "Bob<< hey Bob"]] as Array[Array])
	var got: Array[Dictionary] = ServerHarness.with_op(ServerHarness.take(bob), Packet.WHISPER_IN)
	assert_eq(got.size(), 1)
	if not got.is_empty():
		assert_eq(str(got[0]["name"]), "Hero")
		assert_eq(str(got[0]["text"]), "hey Bob")


func test_a_party_invite_shows_a_notice_and_ok_joins_the_party() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	var bob: ClientSession = client.join_other("Bob", ServerHarness.HENESYS)
	client.step(3)
	client.harness.send(bob, PartyPackets.party_request(PartyPackets.CREATE))
	client.harness.send(bob, PartyPackets.party_request(PartyPackets.INVITE_PLAYER, { "name": "Hero" }))
	client.step(3)
	var notices: Array[RequestNotice] = client.request_notices()
	assert_eq(notices.size(), 1, "the invite notice shows")
	if notices.is_empty():
		return
	var notice: RequestNotice = notices[0]
	assert_eq(notice.first_line, "Party invite from")
	assert_eq(notice.second_line, "Bob.")
	assert_eq(notice.icon_path, RequestNotice.PARTY_ICON)
	assert_true(notice.with_buttons)
	assert_false(client.field.party_client.is_in_party())
	var before: int = client.log_lines().size()
	client.answer_notice(notice, true)
	assert_eq(
		client.sent_with_op(Packet.PARTY_REPLY),
		[PartyPackets.party_reply(bob.character.id, PartyPackets.INVITE_ACCEPTED)] as Array[Dictionary],
	)
	client.step(3)
	await wait_process_frames(1)
	assert_true(client.request_notices().is_empty(), "the notice closed")
	var party: PartyClient = client.field.party_client
	assert_true(party.is_in_party())
	assert_false(party.is_leader())
	var names: Array[String] = []
	for member: Dictionary in party.get_members():
		names.append(str(member["name"]))
	assert_eq(names, ["Bob", "Hero"] as Array[String])
	assert_eq(int(party.party["leader_id"]), bob.character.id)
	assert_eq(
		client.log_lines_since(before),
		[
			[ChatType.SYSTEM, PartyClient.JOINED],
			[ChatType.SYSTEM, "The party's current item pick-up rights is Contribution."],
		]
		as Array[Array],
	)
	# The Party HP window lists both, Bob leading and in the map.
	var window: PartyHpWindow = client.field.hud.party_hp_window
	assert_not_null(window)
	if window == null:
		return
	assert_true(window.visible)
	var rows: Array = []
	for row: Dictionary in window.rows:
		var shown: Dictionary = row.duplicate()
		shown.erase("character_id")
		rows.append(shown)
	assert_eq(rows.size(), 2)
	assert_eq(int(window.rows[0]["character_id"]), bob.character.id)
	assert_eq(int(window.rows[1]["character_id"]), client.connection.character_id)
	assert_snapshot("client/people/party_hp_rows", rows)
	# Bob is marked a party member on the client.
	var remote: RemoteCharacter = client.field.remote_characters.get(bob.character.id)
	assert_not_null(remote)
	if remote != null:
		assert_not_null(remote.party_bar, "Bob's overhead HP bar shows")


func test_cancel_on_a_party_invite_declines_it() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	var bob: ClientSession = client.join_other("Bob", ServerHarness.HENESYS)
	client.harness.send(bob, PartyPackets.party_request(PartyPackets.CREATE))
	client.harness.send(bob, PartyPackets.party_request(PartyPackets.INVITE_PLAYER, { "name": "Hero" }))
	client.step(3)
	var notices: Array[RequestNotice] = client.request_notices()
	assert_eq(notices.size(), 1)
	if notices.is_empty():
		return
	client.answer_notice(notices[0], false)
	assert_eq(
		client.sent_with_op(Packet.PARTY_REPLY),
		[PartyPackets.party_reply(bob.character.id, PartyPackets.INVITE_DECLINED)] as Array[Dictionary],
	)
	client.step(3)
	assert_false(client.field.party_client.is_in_party())


func test_a_trade_invite_shows_a_notice_and_ok_opens_the_window() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	var bob: ClientSession = client.join_other("Bob", ServerHarness.HENESYS)
	client.step(3)
	client.harness.send(
		bob,
		TradePackets.trade(TradePackets.INVITE, { "character_id": client.connection.character_id }),
	)
	client.step(3)
	var notices: Array[RequestNotice] = client.request_notices()
	assert_eq(notices.size(), 1, "the trade request notice shows")
	if notices.is_empty():
		return
	var notice: RequestNotice = notices[0]
	assert_eq(notice.first_line, "Trade request from")
	assert_eq(notice.second_line, "Bob.")
	assert_eq(notice.icon_path, TradeClient.INVITE_ICON)
	assert_false(client.field.trade_client.is_open())
	client.answer_notice(notice, true)
	var accepts: Array[Dictionary] = client.sent_with_op(Packet.TRADE)
	assert_eq(accepts.size(), 1)
	if not accepts.is_empty():
		assert_eq(int(accepts[0]["action"]), TradePackets.ACCEPT)
		assert_true(accepts[0].has("trade_id"))
	client.step(3)
	await wait_process_frames(2)
	assert_true(client.field.trade_client.is_open())
	var windows: Array[Node] = client.hud_nodes(TradeWindow)
	assert_eq(windows.size(), 1, "one trade window")
	if windows.is_empty():
		return
	var window: TradeWindow = windows[0]
	assert_true(window.is_visible_in_tree())
	var texts: PackedStringArray = UiHelpers.visible_texts(window)
	assert_true(texts.has("Hero"), "the own side's name (%s)" % [texts])
	assert_true(texts.has("Bob"), "the partner's name")
	# Bob's side of the server sees the room open too.
	var opened: Array[Dictionary] = []
	for message: Dictionary in ServerHarness.with_op(ServerHarness.take(bob), Packet.TRADE_EVENT):
		if int(message.get("action", -1)) == TradePackets.EVENT_JOINED:
			opened.append(message)
	assert_eq(opened.size(), 1, "Bob is told Hero joined")


func test_a_megaphone_from_another_character_is_logged() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	var bob: ClientSession = join_level_ten("Bob", 10001002)
	var slot: int = PeopleFixture.give(bob, MEGAPHONE)
	var before: int = client.log_lines().size()
	client.harness.send(bob, ChatPackets.megaphone(slot, MEGAPHONE, "selling stuff", false))
	client.step(3)
	assert_eq(client.log_lines_since(before), [[ChatType.MEGAPHONE, "Bob : selling stuff"]] as Array[Array])
	var line: Array = client.field.hud.chat_log.lines[-1]
	assert_eq(line[3], { }, "no channel badge")
	assert_eq(
		client.field.hud.chat_log.records[-1],
		{ "sender": "Bob", "text": "selling stuff", "kind": ChatType.MEGAPHONE },
	)


## A super megaphone's line carries the sender's channel and whisper icon
## (the badge drawn after its "Name :").
func test_a_super_megaphone_carries_the_channel_badge() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	var bob: ClientSession = join_level_ten("Bob", 10001002)
	var slot: int = PeopleFixture.give(bob, SUPER_MEGAPHONE)
	var before: int = client.log_lines().size()
	client.harness.send(bob, ChatPackets.megaphone(slot, SUPER_MEGAPHONE, "world hello", true))
	client.step(3)
	assert_eq(client.log_lines_since(before), [[ChatType.SUPER_MEGAPHONE, "Bob : world hello"]] as Array[Array])
	var line: Array = client.field.hud.chat_log.lines[-1]
	assert_eq(line[3], { "channel": 0, "whisper": true })


func test_the_channel_window_lists_the_worlds_channels() -> void:
	await client.start_world("Hero", ServerHarness.HENESYS, 2)
	assert_eq(client.field.channel, 0)
	assert_eq(client.field.world_channels.size(), 2, "the world list came on entry")
	client.field.hud.channel_window_wanted.emit()
	await wait_process_frames(1)
	var window: ChannelWindow = client.field.hud.channel_window
	assert_not_null(window)
	if window == null:
		return
	assert_true(window.visible)
	var texts: PackedStringArray = UiHelpers.visible_texts(window)
	assert_true(texts.has("CH.1"), "channel 1's cell (%s)" % [texts])
	assert_true(texts.has("CH.2"), "channel 2's cell")
	assert_false(texts.has("CH.3"))
	assert_true(window.can_pick(1), "the other channel can be picked")
	assert_snapshot("client/people/channel_window_texts", texts)


## A change request goes out with the target; the server moves the session
## and the client enters the same map again on the new channel (the others
## left on channel 1 are gone).
func test_a_channel_change_moves_the_client_to_the_other_channel() -> void:
	await client.start_world("Hero", ServerHarness.HENESYS, 2)
	var bob: ClientSession = client.join_other("Bob", ServerHarness.HENESYS)
	client.step(3)
	assert_eq(client.field.remote_characters.size(), 1)
	client.field.hud.channel_window_wanted.emit()
	await wait_process_frames(1)
	var window: ChannelWindow = client.field.hud.channel_window
	assert_not_null(window)
	if window == null:
		return
	# The exclusive gate times its 500 ms gap since the map entry's answer on
	# the wall clock (ExclusiveGate): wait it out.
	await wait_seconds(0.6)
	var entered_before: int = client.sent_with_op(Packet.ENTER_FIELD).size()
	window.change_requested.emit(1)
	assert_false(window.visible, "the window closes on the request")
	assert_eq(client.sent_with_op(Packet.CHANGE_CHANNEL), [ChannelPackets.change_channel(1)] as Array[Dictionary])
	var moved: bool = false
	for attempt: int in 60:
		client.step(5)
		await wait_process_frames(1)
		if (
			client.field.channel == 1 and client.sent_with_op(Packet.ENTER_FIELD).size() > entered_before
			and client.field.player != null
		):
			moved = true
			break
	assert_true(moved, "the client entered the map on channel 2")
	client.step(5)
	await wait_process_frames(2)
	assert_eq(client.field.channel, 1)
	assert_eq(client.field.map_id, ServerHarness.HENESYS)
	assert_not_null(client.field.player)
	var own: ClientSession = client.own_session()
	assert_not_null(own)
	if own != null:
		assert_eq(own.channel, 1)
		assert_true(own in client.harness.world.channels[1].sessions)
		assert_eq(own.field.map_id, ServerHarness.HENESYS)
	assert_false(client.field.remote_characters.has(bob.character.id), "Bob stays on channel 1")
	assert_true(client.field.remote_characters.is_empty())


## Lets the next exclusive request out at once (entering the map answered one
## just now, and the next needs 500 ms after it).
func _open_gate() -> void:
	client.field.hud.exclusive_gate.clear()
	client.field.hud.exclusive_gate._last_ms = -ExclusiveGate.DEFAULT_GAP_MS


## Hero in the party Bob leads (Bob in the same map).
func _join_bobs_party() -> ClientSession:
	await client.start("Hero", ServerHarness.HENESYS)
	var bob: ClientSession = client.join_other("Bob", ServerHarness.HENESYS)
	client.step(3)
	client.harness.send(bob, PartyPackets.party_request(PartyPackets.CREATE))
	client.harness.send(bob, PartyPackets.party_request(PartyPackets.INVITE_PLAYER, { "name": "Hero" }))
	client.step(3)
	client.answer_notice(client.request_notices()[0], true)
	client.step(3)
	await wait_process_frames(1)
	ServerHarness.take(bob)
	return bob


## The client doesn't log its own party line on sending it: the line shows
## once, when the server sends it back (social.md "Group chat").
func test_own_party_chat_shows_when_the_server_sends_it_back() -> void:
	var bob: ClientSession = await _join_bobs_party()
	assert_true(client.field.party_client.is_in_party())
	var before: int = client.log_lines().size()
	client.field.hud.status_bar.chat_input.group_submitted.emit(ChatClient.PARTY_TARGET, "hi party")
	assert_eq(
		client.sent_with_op(Packet.GROUP_CHAT),
		[ChatPackets.group_chat(ChatPackets.GROUP_PARTY, [bob.character.id], "hi party")] as Array[Dictionary],
	)
	assert_eq(client.log_lines_since(before), [] as Array[Array], "nothing is logged on sending")
	assert_true(client.balloons_over(client.field.player).is_empty(), "no balloon yet either")
	client.step(3)
	assert_eq(client.log_lines_since(before), [[ChatType.PARTY, "Hero : hi party"]] as Array[Array])
	assert_eq(client.field.hud.chat_log.records[-1], { "sender": "Hero", "text": "hi party", "kind": ChatType.PARTY })
	assert_eq(client.balloons_over(client.field.player).size(), 1, "the party line's balloon")
	var heard: Array[Dictionary] = ServerHarness.with_op(ServerHarness.take(bob), Packet.GROUP_CHAT_LINE)
	assert_eq(
		heard,
		[ChatPackets.group_chat_line(ChatPackets.GROUP_PARTY, client.connection.character_id, "Hero", "hi party")]
		as Array[Dictionary],
	)


## The character's own buddy line shows even with Friend Chat off, which only
## drops the others' lines.
func test_own_buddy_line_skips_the_friend_chat_option() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	GameOptions.get_options().set_value(GameOptions.FRIEND_CHAT, 0)
	var before: int = client.log_lines().size()
	var chat: ChatClient = client.field.chat_client
	chat._on_group_chat_line(ChatPackets.group_chat_line(ChatPackets.GROUP_BUDDY, 999999, "Bob", "hidden"))
	chat._on_group_chat_line(
		ChatPackets.group_chat_line(ChatPackets.GROUP_BUDDY, client.connection.character_id, "Hero", "shown")
	)
	assert_eq(client.log_lines_since(before), [[ChatType.BUDDY, "Hero : shown"]] as Array[Array])


## Sending a megaphone selects the chat log's All tab at once and saves it;
## another character's megaphone never switches tabs (social.md "Chat tabs:
## All and Social" 7).
func test_sending_a_megaphone_selects_the_all_tab() -> void:
	await client.start("Hero", ServerHarness.HENESYS, ServerHarness.make_stats("Hero", 10))
	var bob: ClientSession = join_level_ten("Bob", 10001002)
	var chat_log: ChatLog = client.field.hud.chat_log
	chat_log.select_tab(ChatLog.TAB_SOCIAL)
	var before: int = client.log_lines().size()
	client.harness.send(bob, ChatPackets.megaphone(PeopleFixture.give(bob, MEGAPHONE), MEGAPHONE, "selling", false))
	client.step(3)
	assert_eq(chat_log.selected_tab, ChatLog.TAB_SOCIAL, "receiving one keeps the tab")
	assert_eq(client.log_lines_since(before), [[ChatType.MEGAPHONE, "Bob : selling"]] as Array[Array])
	assert_eq(chat_log.get_tab_lines().size(), chat_log.lines.size() - 1, "kept for All, hidden on Social")
	var slot: int = PeopleFixture.give(client.own_session(), MEGAPHONE)
	client.field.hud.item_window.megaphone_requested.emit(slot, MEGAPHONE)
	await wait_process_frames(1)
	var dialogs: Array[Node] = client.hud_nodes(MegaphoneDialog)
	assert_eq(dialogs.size(), 1, "the megaphone dialog")
	if dialogs.is_empty():
		return
	_open_gate()
	(dialogs[0] as MegaphoneDialog).confirmed.emit("buying", false)
	assert_eq(
		client.sent_with_op(Packet.MEGAPHONE),
		[ChatPackets.megaphone(slot, MEGAPHONE, "buying", false)] as Array[Dictionary],
	)
	assert_eq(chat_log.selected_tab, ChatLog.TAB_ALL, "before the server answers")
	assert_eq(GameOptions.get_options().get_value(GameOptions.CHAT_TAB), ChatLog.TAB_ALL)


## /trade <name> and /tr <name> are the user menu's Trade on a character of
## the map (social.md "Slash commands"): no new message.
func test_the_trade_commands_request_a_trade_on_the_map() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	var bob: ClientSession = client.join_other("Bob", ServerHarness.HENESYS)
	client.join_other("Cid", 10001002)
	client.step(3)
	var input: ChatInput = client.field.hud.status_bar.chat_input
	var before: int = client.log_lines().size()
	# Not on this map (or nobody at all): SP 410 as a chat line.
	input.command_entered.emit("/trade Cid")
	input.command_entered.emit("/tr Nobody")
	assert_eq(
		client.log_lines_since(before),
		[[ChatType.SYSTEM, TradeClient.NOT_FOUND], [ChatType.SYSTEM, TradeClient.NOT_FOUND]] as Array[Array],
	)
	# Without a name the commands do nothing.
	input.command_entered.emit("/trade")
	input.command_entered.emit("/tr")
	assert_eq(client.log_lines_since(before).size(), 2)
	assert_eq(client.sent_with_op(Packet.TRADE), [] as Array[Dictionary])
	_open_gate()
	input.command_entered.emit("/tr Bob")
	assert_eq(
		client.sent_with_op(Packet.TRADE),
		[TradePackets.trade(TradePackets.INVITE, { "character_id": bob.character.id })] as Array[Dictionary],
	)
	assert_eq(client.sent_with_op(Packet.COMMAND), [] as Array[Dictionary], "none goes to the server")
	client.step(3)
	var invites: Array[Dictionary] = []
	for message: Dictionary in ServerHarness.with_op(ServerHarness.take(bob), Packet.TRADE_EVENT):
		if int(message.get("action", -1)) == TradePackets.EVENT_INVITED:
			invites.append(message)
	assert_eq(invites.size(), 1, "Bob gets the trade request")
