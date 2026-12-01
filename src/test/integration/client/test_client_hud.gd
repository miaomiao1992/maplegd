## Server-driven changes reaching the HUD of the client-side Field: mesos
## (/mesos) in the item window, EXP and a level up from kills in the status
## bar and the stat window, HP / MP, an item added to the item window, AP and
## SP spent through the requests the windows send (the stat and skill
## windows), a job change opening the skill window, the notice ticker
## (/notice), a GM command's system line, the death dialog after a hit and the
## revive in town.
extends "res://test/fixtures/cw_test.gd"

const ClientFixture := preload("res://test/integration/client/client_helpers.gd")
const Helpers := preload("res://test/integration/client/hud_helpers.gd")
const UiHelpers := preload("res://test/ui/ui_helpers.gd")
const RED_POTION: int = 2000000
## Someone Else's House: Orange Mushrooms (mob 9, 15 EXP).
const EMPTY_HOUSE: int = 10001002
const ORANGE_MUSHROOM: int = 9
const THREE_SNAILS: int = 1000

var client: ClientFixture
var _saved_ticker: String


func before_each() -> void:
	_saved_ticker = Hud.ticker_text
	client = ClientFixture.new(self)


func after_each() -> void:
	client.free_field()
	Hud.ticker_text = _saved_ticker


## The Field in [param map_id], with Auto Screenshot off: a level up or a job
## change asks for one, and a headless viewport has no image to save.
func _start(map_id: int) -> void:
	await client.start("Hero", map_id)
	GameOptions.get_options().set_value(GameOptions.SHOT_AUTO, 0)


## A command typed in the chat input (the client sends what isn't its own).
func _type_command(line: String) -> void:
	client.field.hud.status_bar.chat_input.command_entered.emit(line)
	client.step(3)


## Waits (the status bar redraws its texts every 200 ms of frames) until
## [param window] shows [param text]; returns whether it did.
func _wait_for_text(window: CanvasItem, text: String) -> bool:
	return await wait_until(
		func() -> bool:
			return Helpers.texts_of(window).has(text),
		3.0,
	)


## Kills one mob of [param mob_id] with the request the client sends (one
## melee line of its remaining HP).
func _kill_mob(mob_id: int) -> bool:
	var session: ClientSession = Helpers.own_session(client)
	var ids: Array = session.field.mobs.keys()
	ids.sort()
	for id: int in ids:
		var mob: ServerMob = session.field.mobs[id]
		if mob.hp <= 0 or mob.data.id != mob_id:
			continue
		var target: Dictionary = { "id": mob.id, "damage": [mob.hp], "delays": [0], "critical": [] }
		client.connection.send(CombatPackets.attack(Packet.MELEE_ATTACK, 0, 0, [target]))
		client.step(3)
		return true
	return false


func test_entering_shows_the_character_in_the_status_bar() -> void:
	await _start(Helpers.HENESYS)
	var bar: StatusBar = client.field.hud.status_bar
	assert_true(await _wait_for_text(bar, "Hero"))
	assert_eq(
		Helpers.texts_of(bar),
		PackedStringArray([GameServer.WELCOME_LINE, "Beginner", "[50/50]", "[5/5]", "0[0.00%]", "1", "Hero"]),
	)


## /mesos typed in the chat: the command goes out, the GM's reply is a system
## line, the mesos show in the item window.
func test_mesos_command_reaches_the_item_window_and_chat() -> void:
	await _start(Helpers.HENESYS)
	var hud: Hud = client.field.hud
	hud.toggle_item_window()
	var from: int = hud.chat_log.lines.size()
	_type_command("/mesos Hero 5000")
	var commands: Array[Dictionary] = client.sent_with_op(Packet.COMMAND)
	assert_eq(commands.size(), 1)
	assert_eq(str(commands[0]["line"]), "/mesos Hero 5000")
	assert_eq(client.field.player_stats.meso, 5000)
	assert_eq(Helpers.chat_entries(client, from), [[ChatType.SYSTEM, "Hero now has 5000 mesos."]])
	assert_true(await _wait_for_text(hud.item_window, "5,000"), "the item window's mesos")


## An unknown command answers the GM with a system line.
func test_unknown_command_gets_a_system_line() -> void:
	await _start(Helpers.HENESYS)
	var from: int = client.field.hud.chat_log.lines.size()
	_type_command("/nosuchcommand")
	assert_eq(
		Helpers.chat_entries(client, from),
		[[ChatType.SYSTEM, "Unknown command. Type /help for the list."]],
	)


func test_item_added_shows_in_the_item_window() -> void:
	await _start(Helpers.HENESYS)
	var hud: Hud = client.field.hud
	hud.toggle_item_window()
	hud.item_window.select_tab(ItemData.Tab.USE)
	Helpers.make_item(client, RED_POTION, 7)
	assert_eq(Helpers.count_item(client, RED_POTION), 7)
	var slots: Dictionary = client.field.inventory[ItemData.Tab.USE]
	assert_eq(slots.get(1), [RED_POTION, 7], "the first Use slot")
	await wait_process_frames(2)
	var icons: Array = UiHelpers.entries_of(hud.item_window).filter(
		func(entry: Dictionary) -> bool:
			return str(entry["look"]).contains("item/02000000.png"),
	)
	assert_eq(icons.size(), 1, "the potion's icon in the Use tab")


## An Orange Mushroom's EXP takes a level 1 character to level 2: the EXP
## and level in the status bar, 5 AP in the stat window, the quest helper
## opens.
func test_kill_levels_up_into_the_status_bar_and_stat_window() -> void:
	await _start(EMPTY_HOUSE)
	var hud: Hud = client.field.hud
	hud.quest_helper.visible = false
	assert_true(_kill_mob(ORANGE_MUSHROOM))
	var stats: CharacterStats = client.field.player_stats
	assert_eq([stats.level, stats.experience, stats.ap], [2, 0, 5])
	assert_true(hud.quest_helper.visible, "the quest helper opens at level 2")
	assert_true(await _wait_for_text(hud.status_bar, "2"), "the level")
	assert_snapshot("client/hud/level_two_status_bar", Array(Helpers.texts_of(hud.status_bar)))
	hud.toggle_stat_window()
	await wait_process_frames(2)
	assert_snapshot("client/hud/level_two_stat_window", Array(Helpers.texts_of(hud.stat_window)))


## The dev tools' stat change (a GM's): HP and MP texts in the status bar and
## the stat window.
func test_hp_and_mp_changes_reach_the_gauges() -> void:
	await _start(Helpers.HENESYS)
	var hud: Hud = client.field.hud
	Helpers.set_stats(client, { "hp": 20, "mp": 3 })
	assert_eq(client.field.player_stats.hp, 20)
	assert_true(await _wait_for_text(hud.status_bar, "[20/50]"), "the HP text")
	assert_true(Helpers.texts_of(hud.status_bar).has("[3/5]"), "the MP text")
	hud.toggle_stat_window()
	await wait_process_frames(2)
	var texts: PackedStringArray = Helpers.texts_of(hud.stat_window)
	assert_true(texts.has("20/50") and texts.has("3/5"), str(texts))


## The stat window's AP request: STR up by one, the AP left shown.
func test_spending_ap_updates_the_stat_window() -> void:
	await _start(Helpers.HENESYS)
	var hud: Hud = client.field.hud
	Helpers.set_stats(client, { "ap": 2 })
	hud.toggle_stat_window()
	await wait_process_frames(2)
	assert_eq(Array(Helpers.texts_of(hud.stat_window)).slice(-5), ["12", "5", "4", "4", "2"])
	hud.stat_window.ap_requested.emit("strength", 1)
	client.step(3)
	var requests: Array[Dictionary] = client.sent_with_op(Packet.ABILITY_UP)
	assert_eq(requests, [CharacterPackets.ability_up("strength", 1)] as Array[Dictionary])
	assert_eq(client.field.player_stats.strength, 13)
	assert_eq(client.field.player_stats.ap, 1)
	await wait_process_frames(2)
	assert_eq(Array(Helpers.texts_of(hud.stat_window)).slice(-5), ["13", "5", "4", "4", "1"])


## A level 4 Beginner has 3 SP for its book: one into Three Snails through
## the skill window's request; its level and the SP left show.
func test_spending_sp_updates_the_skill_window() -> void:
	await _start(Helpers.HENESYS)
	var hud: Hud = client.field.hud
	Helpers.set_stats(client, { "level": 4 })
	hud.toggle_skill_window()
	await wait_process_frames(2)
	var before: Array = Array(Helpers.texts_of(hud.skill_window))
	hud.skill_window.sp_requested.emit(THREE_SNAILS, 1)
	client.step(3)
	assert_eq(
		client.sent_with_op(Packet.SKILL_UP),
		[SkillPackets.skill_up(THREE_SNAILS, 1)] as Array[Dictionary],
	)
	assert_eq(int(client.field.player_stats.skills.get(THREE_SNAILS, 0)), 1)
	await wait_process_frames(2)
	assert_snapshot(
		"client/hud/skill_window_sp",
		{ "before": before, "after": Array(Helpers.texts_of(hud.skill_window)) },
	)


## A real job change opens the skill window (the stats resent on entering a
## map don't).
func test_job_change_opens_the_skill_window() -> void:
	await _start(Helpers.HENESYS)
	var hud: Hud = client.field.hud
	assert_false(hud.skill_window.visible)
	Helpers.set_stats(client, { "level": 10 })
	assert_false(hud.skill_window.visible, "no job change")
	Helpers.set_stats(client, { "job": 100 })
	assert_eq(client.field.player_stats.job, 100)
	assert_true(hud.skill_window.visible, "opened on the job change")
	var job_name: String = CharacterStats.JOB_NAMES[100]
	assert_true(
		await _wait_for_text(hud.status_bar, job_name),
		"%s in the status bar: %s" % [job_name, Helpers.texts_of(hud.status_bar)],
	)


## /notice: the scrolling ticker over the windows; /notice alone clears it.
func test_notice_command_shows_the_ticker() -> void:
	await _start(Helpers.HENESYS)
	_type_command("/notice Welcome to the clone")
	assert_eq(Hud.ticker_text, "Welcome to the clone")
	var tickers: Array[Node] = Helpers.hud_nodes(client, "NoticeTicker")
	assert_eq(tickers.size(), 1)
	assert_true((tickers[0] as CanvasItem).is_visible_in_tree(), "the ticker shows")
	_type_command("/notice")
	assert_eq(Hud.ticker_text, "")


## A hit for more than the HP (the hit the client reports; the server takes
## the damage): HP 0, the revive window; Revive in Town sends the revive and
## the character is back in town with 50 HP.
func test_death_dialog_and_revive_in_town() -> void:
	await _start(Helpers.HENESYS)
	var hud: Hud = client.field.hud
	client.connection.send(CombatPackets.user_hit(9999))
	client.step(5)
	assert_eq(client.field.player_stats.hp, 0)
	assert_true(is_instance_valid(hud.revive_window), "the death dialog")
	assert_eq(
		Helpers.texts_of(hud.revive_window),
		PackedStringArray(["You have died.", "REVIVE IN TOWN"]),
	)
	assert_true(await _wait_for_text(hud.status_bar, "[0/50]"), "no HP left")
	var transfers: int = client.sent_with_op(Packet.TRANSFER_FIELD).size()
	# The exclusive gate lets a request out 500 ms (wall clock) after the last answer.
	await wait_until(
		func() -> bool:
			return hud.exclusive_gate.can_send(true),
		2.0,
	)
	hud.revive_window.town_pressed.emit()
	var revives: Array[Dictionary] = client.sent_with_op(Packet.TRANSFER_FIELD)
	assert_eq(revives.size(), transfers + 1)
	assert_eq(revives[-1], TransferPackets.revive_in_town())
	var revived: bool = false
	for attempt: int in 60:
		client.step(5)
		await wait_process_frames(2)
		if client.field.player_stats.hp > 0 and client.field.player != null:
			revived = true
			break
	assert_true(revived, "revived")
	assert_eq(client.field.player_stats.hp, 50)
	assert_eq(client.field.map_id, Helpers.HENESYS, "Henesys is its own return map")
	assert_false(is_instance_valid(hud.revive_window), "the death dialog closed")
	assert_eq(Helpers.own_session(client).character.stats.hp, 50)
