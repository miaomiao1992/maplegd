## Slash commands (server_commands.gd) for GMs and players, and the admin dev tools
## (server_dev_tools.gd). A harness session is local with no account, so an admin; clearing
## ClientSession.local makes an ordinary player.
extends "res://test/fixtures/cw_test.gd"

const Helpers = preload("res://test/integration/field/field_helpers.gd")
const Harness = preload("res://test/fixtures/server_harness.gd")

var harness: Harness


func before_each() -> void:
	seed(31)
	harness = Harness.new(2)


func _line(text: String) -> Dictionary:
	return ChatPackets.chat_line(text, ChatLog.SYSTEM)


func _run(session: ClientSession, line: String) -> Array[Dictionary]:
	harness.send(session, ChatPackets.command(line))
	return harness.step(session)


## An ordinary player (no dev tools, no GM commands).
func _player(character_name: String, map_id: int = Helpers.HENESYS) -> ClientSession:
	var session: ClientSession = harness.join(character_name, map_id)
	session.local = false
	return session


func test_harness_sessions_are_admins_and_players_are_not() -> void:
	var admin: ClientSession = harness.join("Admin", Helpers.HENESYS)
	assert_true(ServerDevTools.is_admin(admin))
	var player: ClientSession = _player("Player")
	assert_false(ServerDevTools.is_admin(player))
	player.account_data["gm"] = true
	assert_true(ServerDevTools.is_admin(player), "an account's gm flag")


func test_player_gm_commands_are_swallowed() -> void:
	var player: ClientSession = _player("Player")
	player.character.stats.hp = 1
	assert_eq(_run(player, "/heal"), [] as Array[Dictionary])
	assert_eq(_run(player, "/nosuchcommand"), [] as Array[Dictionary])
	assert_eq(player.character.stats.hp, 1)


## /help, /find, /trade and /tr are player commands the client runs itself; one
## that reaches the server anyway is ignored (20116d6; it used to answer
## "Unknown command").
func test_client_run_commands_are_ignored_by_the_server() -> void:
	var player: ClientSession = _player("Player")
	for line: String in ["/help", "/find Someone", "/trade Someone", "/tr Someone"]:
		assert_eq(_run(player, line), [] as Array[Dictionary], line)


func test_gm_unknown_command_gets_a_hint_and_plain_lines_are_ignored() -> void:
	var admin: ClientSession = harness.join("Admin", Helpers.HENESYS)
	assert_eq(_run(admin, "/nosuchcommand"), [_line(ServerCommands.UNKNOWN)] as Array[Dictionary])
	assert_eq(_run(admin, "heal"), [] as Array[Dictionary])
	assert_eq(_run(admin, "   "), [] as Array[Dictionary])


func test_heal_restores_hp_and_mp() -> void:
	var admin: ClientSession = harness.join("Admin", Helpers.HENESYS)
	admin.character.stats.hp = 1
	admin.character.stats.mp = 0
	assert_eq(_run(admin, "/HEAL"), [CharacterPackets.stat_changed({ "hp": 50, "mp": 5 })] as Array[Dictionary])


func test_mesos_gives_and_takes() -> void:
	var admin: ClientSession = harness.join("Admin", Helpers.HENESYS)
	var target: ClientSession = harness.join("Target", Helpers.EMPTY_HOUSE, null, [], { }, 1)
	assert_eq(_run(admin, "/mesos target 500"), [_line("Target now has 500 mesos.")] as Array[Dictionary])
	assert_eq(Harness.take(target), [CharacterPackets.stat_changed({ "meso": 500 })] as Array[Dictionary])
	_run(admin, "/mesos Target -900")
	assert_eq(target.character.stats.meso, 0, "never below 0")
	_run(admin, "/mesos Target 999999999999999")
	assert_eq(target.character.stats.meso, ServerCharacter.MESO_CAP, "never past the meso cap")
	assert_eq(_run(admin, "/mesos Target lots"), [_line("Usage: /mesos <name> <amount>")] as Array[Dictionary])
	assert_eq(_run(admin, "/mesos Nobody 5"), [_line("Nobody isn't online.")] as Array[Dictionary])


func test_toggleexp_stops_kill_exp() -> void:
	var admin: ClientSession = harness.join("Admin", Helpers.EMPTY_HOUSE)
	assert_has(_run(admin, "/toggleexp"), _line("EXP gain is now off."))
	Helpers.kill(harness, admin, Helpers.first_mob(admin))
	assert_eq(admin.character.stats.experience, 0)
	assert_has(_run(admin, "/toggleexp"), _line("EXP gain is now on."))


func test_goto_a_place_or_a_list() -> void:
	var admin: ClientSession = harness.join("Admin", Helpers.HENESYS)
	var went: Dictionary = Harness.first_op(_run(admin, "/goto lith harbor"), Packet.SET_FIELD)
	assert_eq(int(went["map_id"]), 10000000)
	# At a random spawn point.
	assert_eq(Assets.map_data(10000000).portals[int(went["portal_id"])].portal_name, "sp")
	for spelling: String in ["sleepy", "sleepywood"]:
		var sleepy: Dictionary = Harness.first_op(_run(admin, "/goto " + spelling), Packet.SET_FIELD)
		assert_eq(int(sleepy.get("map_id", 0)), 10005000, spelling)
	var unknown: Array[Dictionary] = _run(admin, "/goto atlantis")
	assert_has(unknown, _line("Unknown place \"atlantis\". /goto alone lists them."))
	var menu: Dictionary = Harness.first_op(_run(admin, "/goto"), Packet.NPC_DIALOG)
	assert_eq(int(menu["npc_id"]), ServerCommands.GOTO_NPC)
	assert_eq(int(menu["type"]), NpcDialogs.ASK_MENU)
	assert_snapshot("field/commands_goto_menu", menu["text"])
	harness.send(admin, NpcPackets.npc_dialog_reply(NpcDialogs.ASK_MENU, 4))
	assert_eq(int(Harness.first_op(harness.step(admin), Packet.SET_FIELD)["map_id"]), 10003000, "Kerning City")


func test_killall_kills_every_mob_for_the_gm() -> void:
	var admin: ClientSession = harness.join("Admin", Helpers.EMPTY_HOUSE)
	var replies: Array[Dictionary] = _run(admin, "/killall")
	assert_true(admin.field.mobs.is_empty())
	assert_eq(Harness.with_op(replies, Packet.MOB_LEAVE_FIELD).size(), 6)
	assert_true(_line("Killed 6 mobs.") in replies)
	assert_eq(admin.character.stats.level, 3, "4 × 15 EXP from level 1")


func test_loot_and_cleardrops() -> void:
	var admin: ClientSession = harness.join("Admin", Helpers.EMPTY_HOUSE)
	admin.character.dev.drop_all = true
	_run(admin, "/killall")
	var dropped: int = admin.field.drops.size()
	assert_gt(dropped, 0)
	var looted: Array[Dictionary] = _run(admin, "/loot")
	var left: int = admin.field.drops.size()
	assert_has(looted, _line("Picked up %d drops (those that fit)." % (dropped - left)))
	assert_gt(left, 0, "4 kills of equips overflow the 30 Equip slots")
	admin.character.dev.drop_all = false
	admin.character.stats.meso = 100
	harness.send(admin, InventoryPackets.meso_drop(10, 0, 0))
	harness.step(admin)
	var cleared: Array[Dictionary] = _run(admin, "/cleardrops")
	assert_has(cleared, _line("Cleared %d drops." % (left + 1)))
	# They expire in the same update.
	assert_eq(Harness.with_op(cleared, Packet.DROP_LEAVE_FIELD).size(), left + 1)
	assert_true(admin.field.drops.is_empty())


func test_notice_sets_the_ticker_for_everyone() -> void:
	var admin: ClientSession = harness.join("Admin", Helpers.HENESYS)
	var other: ClientSession = harness.join("Other", Helpers.EMPTY_HOUSE, null, [], { }, 1)
	Harness.take(admin)
	assert_eq(_run(admin, "/notice Server maintenance soon"), [ChatPackets.notice_ticker("Server maintenance soon")])
	assert_eq(Harness.take(other), [ChatPackets.notice_ticker("Server maintenance soon")] as Array[Dictionary])
	assert_eq(harness.world.ticker, "Server maintenance soon")
	var late: ClientSession = Helpers.connect_to(harness, "Late")
	var entry: Array[Dictionary] = Helpers.enter(harness, late, Helpers.HENESYS)
	assert_eq(Harness.first_op(entry, Packet.NOTICE_TICKER), ChatPackets.notice_ticker("Server maintenance soon"))
	_run(admin, "/notice")
	assert_eq(harness.world.ticker, "")


func test_online_lists_each_channel() -> void:
	var admin: ClientSession = harness.join("Admin", Helpers.HENESYS)
	harness.join("Other", Helpers.HENESYS, null, [], { }, 1)
	Harness.take(admin)
	var expected: Array[Dictionary] = [_line("Windia-1: Admin"), _line("Windia-2: Other"), _line("2 online in Windia.")]
	assert_eq(_run(admin, "/online"), expected)


func test_getacc_saveall_and_setgm_without_a_database() -> void:
	var admin: ClientSession = harness.join("Admin", Helpers.HENESYS)
	var direct: Array[Dictionary] = [_line("Admin: account (none: a direct join).")]
	assert_eq(_run(admin, "/getacc admin"), direct)
	assert_eq(_run(admin, "/getacc Nobody"), [_line("No character named Nobody.")] as Array[Dictionary])
	assert_eq(_run(admin, "/saveall"), [_line("Saved 1 characters.")] as Array[Dictionary])
	assert_eq(_run(admin, "/setgm someone"), [_line("No account named someone.")] as Array[Dictionary])


func test_addchannels_grows_the_world() -> void:
	var admin: ClientSession = harness.join("Admin", Helpers.HENESYS)
	var replies: Array[Dictionary] = _run(admin, "/addchannels 2")
	assert_eq(harness.world.channels.size(), 4)
	assert_eq(replies[-1], _line("The world has 4 channels now."))
	assert_eq(int(replies[0]["op"]), Packet.WORLD_LIST, "everyone gets the new list")
	assert_eq(_run(admin, "/addchannels 0"), [_line("Usage: /addchannels <count>")] as Array[Dictionary])


func test_buffme_gives_the_party_buffs() -> void:
	var admin: ClientSession = harness.join("Admin", Helpers.HENESYS)
	var replies: Array[Dictionary] = _run(admin, "/buffme")
	assert_eq(replies[-1], _line("Buffed."))
	assert_eq(
		Harness.with_op(replies, Packet.TEMPORARY_STAT_SET).size(),
		ServerCommands.BUFF_SKILLS.size() + ServerCommands.BUFF_ITEMS.size(),
	)
	assert_true(admin.character.stats.temporary.has_stat(TemporaryStats.BLESS))
	assert_true(admin.character.stats.temporary.has_stat(TemporaryStats.PAD), "Inkwell's")


func test_shutdown_tells_every_client() -> void:
	var admin: ClientSession = harness.join("Admin", Helpers.HENESYS)
	var other: ClientSession = harness.join("Other", Helpers.HENESYS, null, [], { }, 1)
	Harness.take(admin)
	assert_eq(_run(admin, "/forceshutdown"), [Packet.shutdown()] as Array[Dictionary])
	assert_eq(Harness.take(other), [Packet.shutdown()] as Array[Dictionary])


func test_dev_requests_from_a_player_are_dropped() -> void:
	var player: ClientSession = _player("Player")
	harness.send(player, DevPackets.dev(DevPackets.WARP, { "map_id": Helpers.EMPTY_HOUSE }))
	harness.send(player, DevPackets.dev(DevPackets.SETTINGS, { "settings": { "god_mode": true } }))
	assert_eq(harness.step(player), [] as Array[Dictionary])
	assert_false(player.character.dev.god_mode)


func test_dev_state_on_entry_hides_settings_from_players() -> void:
	var player: ClientSession = Helpers.connect_to(harness, "Player")
	player.local = false
	var replies: Array[Dictionary] = Helpers.enter(harness, player, Helpers.HENESYS)
	assert_eq(Harness.first_op(replies, Packet.DEV_STATE), DevPackets.dev_state(false, { }))


func test_dev_settings_are_clamped_and_echoed() -> void:
	var admin: ClientSession = harness.join("Admin", Helpers.HENESYS)
	var settings: Dictionary = { "exp_rate": 5000, "god_mode": true, "respawn_ms": -50, "attack_speed_override": -50 }
	harness.send(admin, DevPackets.dev(DevPackets.SETTINGS, { "settings": settings }))
	var replies: Array[Dictionary] = harness.step(admin)
	var dev: DevSettings = admin.character.dev
	assert_eq(dev.exp_rate, DevSettings.RATE_MAX)
	assert_true(dev.god_mode)
	assert_eq(dev.respawn_ms, -1)
	assert_eq(replies, [DevPackets.dev_state(true, dev.to_dictionary())] as Array[Dictionary])
	assert_snapshot("field/commands_dev_settings", replies[0])


func test_dev_stats_sets_base_stats_within_limits() -> void:
	var admin: ClientSession = harness.join("Admin", Helpers.HENESYS)
	harness.send(admin, DevPackets.dev(DevPackets.STATS, { "values": { "level": 500, "strength": 40, "job": 777 } }))
	var replies: Array[Dictionary] = harness.step(admin)
	assert_eq(admin.character.stats.level, 200)
	assert_eq(admin.character.stats.strength, 40)
	assert_eq(admin.character.stats.job, 0, "an unknown job is skipped")
	var changed: Dictionary = Harness.first_op(replies, Packet.STAT_CHANGED)
	assert_eq((changed["stats"] as Dictionary).keys(), ["strength", "level", "hp", "mp"])


func test_dev_warp_and_bad_map() -> void:
	var admin: ClientSession = harness.join("Admin", Helpers.HENESYS)
	harness.send(admin, DevPackets.dev(DevPackets.WARP, { "map_id": Helpers.EMPTY_HOUSE }))
	assert_eq(harness.step(admin), [TransferPackets.set_field(Helpers.EMPTY_HOUSE, "")] as Array[Dictionary])
	harness.send(admin, DevPackets.dev(DevPackets.WARP, { "map_id": 5 }))
	assert_eq(harness.step(admin), [CharacterPackets.notice("Map 5 doesn't exist.")] as Array[Dictionary])


## The map viewer's click: a spot of another map goes with the transfer, a spot of the character's own map is a
## position teleport; and its list of who is where.
func test_dev_warp_to_a_spot_and_the_players_list() -> void:
	var admin: ClientSession = harness.join("Admin", Helpers.HENESYS)
	harness.send(admin, DevPackets.dev(DevPackets.WARP, { "map_id": Helpers.EMPTY_HOUSE, "x": 40, "y": -30 }))
	assert_eq(
		harness.step(admin),
		[TransferPackets.set_field(Helpers.EMPTY_HOUSE, "", -1, Vector2i(40, -30))] as Array[Dictionary],
	)
	assert_eq(TransferPackets.set_field(Helpers.EMPTY_HOUSE, "", -1, Vector2i(40, -30))["x"], 40)
	harness.send(admin, DevPackets.dev(DevPackets.WARP, { "map_id": Helpers.HENESYS, "x": 500, "y": 200 }))
	assert_eq(harness.step(admin), [TransferPackets.position_teleport(500, 200)] as Array[Dictionary])
	admin.character.x = 120
	admin.character.y = 274
	harness.send(admin, DevPackets.dev(DevPackets.PLAYERS))
	assert_eq(
		harness.step(admin),
		[DevPackets.dev_players({ Helpers.HENESYS: [["Admin", 120, 274]] })] as Array[Dictionary],
	)
	var player: ClientSession = _player("Player")
	harness.send(player, DevPackets.dev(DevPackets.PLAYERS))
	assert_eq(harness.step(player), [] as Array[Dictionary], "not for players")


func test_dev_spawn_and_item() -> void:
	var admin: ClientSession = harness.join("Admin", Helpers.HENESYS)
	harness.send(admin, DevPackets.dev(DevPackets.SPAWN, { "mob_id": Helpers.MOB_TUTORIAL, "count": 3 }))
	var spawned: Array[Dictionary] = harness.step(admin)
	assert_eq(admin.field.mobs.size(), 3)
	assert_eq(Harness.with_op(spawned, Packet.MOB_ENTER_FIELD).size(), 3)
	harness.send(admin, DevPackets.dev(DevPackets.SPAWN, { "mob_id": 123456, "count": 1 }))
	assert_eq(harness.step(admin), [CharacterPackets.notice("Mob 123456 doesn't exist.")] as Array[Dictionary])
	harness.send(admin, DevPackets.dev(DevPackets.ITEM, { "item_id": 2000000, "count": 250 }))
	harness.step(admin)
	assert_eq(admin.character.inventory.count_item(2000000), 250)
	harness.send(admin, DevPackets.dev(DevPackets.ITEM, { "item_id": 1302000, "count": 2, "drop": true }))
	harness.step(admin)
	assert_eq(admin.field.drops.size(), 2, "equips one per piece, dropped")
	# An equip comes unrolled, with the template's stats.
	harness.send(admin, DevPackets.dev(DevPackets.ITEM, { "item_id": 1302000, "count": 1 }))
	harness.step(admin)
	var made: Dictionary = (admin.character.inventory.tabs[ItemData.Tab.EQUIP] as Dictionary).values()[0][2]
	assert_eq(made, EquipSlots.make_stats(Assets.item(1302000).info), "clean stats")


func test_dev_quest_and_slots() -> void:
	var admin: ClientSession = harness.join("Admin", Helpers.HENESYS)
	var fields: Dictionary = { "quest_id": 1005, "state": QuestRecords.State.STARTED, "value": "002" }
	harness.send(admin, DevPackets.dev(DevPackets.QUEST, fields))
	var replies: Array[Dictionary] = harness.step(admin)
	assert_eq(replies, [QuestPackets.quest_record(1005, QuestRecords.State.STARTED, "002")] as Array[Dictionary])
	harness.send(admin, DevPackets.dev(DevPackets.SLOTS, { "slots": { ItemData.Tab.USE: 999 }, "storage": 0 }))
	replies = harness.step(admin)
	assert_eq(admin.character.inventory.get_slot_count(ItemData.Tab.USE), Inventory.MAX_SLOTS)
	assert_eq(int(admin.character.storage["slots"]), 1)
	assert_eq(int(replies[0]["op"]), Packet.INVENTORY_SLOTS)


func test_dev_vacuum_takes_the_mobs_and_snaps_them() -> void:
	var owner_session: ClientSession = harness.join("Driver", Helpers.EMPTY_HOUSE)
	var admin: ClientSession = harness.join("Admin", Helpers.EMPTY_HOUSE)
	harness.step(admin)
	Harness.take(owner_session)
	harness.send(admin, DevPackets.dev(DevPackets.VACUUM, { "on": true }))
	var replies: Array[Dictionary] = harness.step(admin)
	assert_eq(Harness.with_op(replies, Packet.MOB_CHANGE_CONTROLLER).size(), 6)
	var released: Array[Dictionary] = Harness.take(owner_session)
	assert_eq(Harness.with_op(released, Packet.MOB_CHANGE_CONTROLLER).size(), 6, "released")
	for mob: ServerMob in admin.field.mobs.values():
		assert_eq(mob.controller, admin)
	harness.send(admin, DevPackets.dev(DevPackets.VACUUM_AT, { "x": -700, "y": 215 }))
	harness.step(admin)
	for mob: ServerMob in admin.field.mobs.values():
		assert_eq(Vector2i(mob.x, mob.y), Vector2i(-700, 215))


func test_dev_talk_opens_a_shop_anywhere() -> void:
	var admin: ClientSession = harness.join("Admin", Helpers.HENESYS)
	harness.send(admin, DevPackets.dev(DevPackets.TALK, { "npc_id": 212 }))
	assert_eq(Harness.ops(harness.step(admin)), [Packet.SHOP_OPEN] as Array[int])
	harness.send(admin, DevPackets.dev(DevPackets.TALK, { "npc_id": 205 }))
	var refused: Dictionary = CharacterPackets.notice(
		"NPC 205 has no script, shop or storage, or a talk is already open."
	)
	assert_eq(harness.step(admin), [refused] as Array[Dictionary])


## /loot goes through the same pickup: at the meso cap a meso drop stays.
func test_loot_at_the_meso_cap_leaves_meso_drops() -> void:
	var admin: ClientSession = harness.join("Admin", Helpers.HENESYS)
	admin.character.stats.meso = 1000
	harness.send(admin, InventoryPackets.meso_drop(100, 0, 0))
	harness.step(admin)
	harness.tick(1000)
	admin.character.stats.meso = ServerCharacter.MESO_CAP
	assert_has(_run(admin, "/loot"), _line("Picked up 0 drops (those that fit)."))
	assert_eq(admin.field.drops.size(), 1)
	assert_eq(admin.character.stats.meso, ServerCharacter.MESO_CAP)


## /uptime on a channel without a world counts the channel's own server time.
func test_uptime_on_a_lone_channel() -> void:
	var lone := GameServer.new()
	var session: ClientSession = lone.connect_client(Harness.make_stats("Lone"))
	session.local = true
	session.send_to_server(TransferPackets.enter_field(Helpers.HENESYS, { }))
	lone.tick(30)
	session.take_from_server()
	lone.tick(65000)
	session.send_to_server(ChatPackets.command("/uptime"))
	lone.tick(30)
	assert_eq(Harness.take(session), [_line("Server uptime: 0d 0h 1m 5s.")] as Array[Dictionary])
