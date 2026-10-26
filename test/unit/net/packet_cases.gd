## Every [Packet] builder called with fixed, representative arguments, by group: builder name ->
## [message, expected op]. A builder used with several ops is listed once per op as "name#variant".
## test_packet_builders.gd checks each message and that every builder of Packet is listed here.
extends RefCounted


## Every group: group name -> its cases.
static func get_groups() -> Dictionary[String, Dictionary]:
	return {
		"login": get_login_cases(),
		"field": get_field_cases(),
		"character": get_character_cases(),
		"npc": get_npc_cases(),
		"social": get_social_cases(),
		"systems": get_systems_cases(),
	}


## The builder each case name stands for ("attack#shoot" -> "attack").
static func get_builder_name(case_name: String) -> String:
	return case_name.get_slice("#", 0)


## Login, worlds, channels, character list and selection.
static func get_login_cases() -> Dictionary:
	var equipment: Array[int] = [1302000, 1040002]
	var items: Dictionary[int, int] = { 2000000: 5, 4000000: 2 }
	var stats: Dictionary = { "character_name": "Tester", "level": 12, "job": 100 }
	var worlds: Array = [
		{
			"id": 0,
			"name": "Windia",
			"flag": 0,
			"event_message": "",
			"channels": [{ "id": 0, "name": "Windia-1", "load": 12 }],
		},
	]
	var choice: Dictionary = {
		"name": "Newbie",
		"gender": 1,
		"skin": 0,
		"face": 21000,
		"hair": 31000,
		"top": 1041002,
		"bottom": 1061002,
		"shoes": 1072001,
		"weapon": 1302000,
		"strength": 12,
		"dexterity": 5,
		"intelligence": 4,
		"luck": 4,
	}
	var entry: Dictionary = { "id": 7, "name": "Newbie", "level": 1, "job": 0, "look": [] }
	return {
		"join": [Packet.join(stats, equipment, items), Packet.JOIN],
		"joined": [Packet.joined(42), Packet.JOINED],
		"login": [Packet.login("admin", "secret"), Packet.LOGIN],
		"login_result": [Packet.login_result(0, 3, "admin", true), Packet.LOGIN_RESULT],
		"world_list_request": [Packet.world_list_request(), Packet.WORLD_LIST_REQUEST],
		"world_list": [Packet.world_list(worlds, 0), Packet.WORLD_LIST],
		"world_select": [Packet.world_select(0), Packet.WORLD_SELECT],
		"channel_status": [
			Packet.channel_status(0, [{ "id": 0, "load": 30, "status": 0 }]),
			Packet.CHANNEL_STATUS,
		],
		"change_channel": [Packet.change_channel(2), Packet.CHANGE_CHANNEL],
		"channel_change_refused": [Packet.channel_change_refused(1), Packet.CHANNEL_CHANGE_REFUSED],
		"channel_changed": [
			Packet.channel_changed(1, 10001000, "sp", Vector2i(-120, 334)),
			Packet.CHANNEL_CHANGED,
		],
		"channel_select": [Packet.channel_select(0, 3), Packet.CHANNEL_SELECT],
		"character_list": [Packet.character_list(0, [entry], 7, 3), Packet.CHARACTER_LIST],
		"name_check": [Packet.name_check("Newbie"), Packet.NAME_CHECK],
		"name_check_result": [Packet.name_check_result("Newbie", 1), Packet.NAME_CHECK_RESULT],
		"create_character": [Packet.create_character(choice), Packet.CREATE_CHARACTER],
		"create_result": [Packet.create_result(0, entry), Packet.CREATE_RESULT],
		"delete_request#reserve": [
			Packet.delete_request(Packet.DELETE_RESERVE, 7),
			Packet.DELETE_RESERVE,
		],
		"delete_request#cancel": [
			Packet.delete_request(Packet.DELETE_CANCEL, 7),
			Packet.DELETE_CANCEL,
		],
		"delete_request#delete": [
			Packet.delete_request(Packet.DELETE_CHARACTER, 7),
			Packet.DELETE_CHARACTER,
		],
		"delete_result": [Packet.delete_result(7, 0, 1700000000), Packet.DELETE_RESULT],
		"select_character": [Packet.select_character(7), Packet.SELECT_CHARACTER],
		"select_result": [Packet.select_result(0, 7, 10001000), Packet.SELECT_RESULT],
		"logout": [Packet.logout(), Packet.LOGOUT],
		"character_data": [
			Packet.character_data(stats, { "skin": 1, "face": 20000, "hair": 30030 }, 2),
			Packet.CHARACTER_DATA,
		],
		"go_to_select": [Packet.go_to_select("token-1", 0, 1), Packet.GO_TO_SELECT],
		"shutdown": [Packet.shutdown(), Packet.SHUTDOWN],
	}


## Mobs, drops, reactors, portals, clocks, ships, seats and field effects.
static func get_field_cases() -> Dictionary:
	var from := PortalData.new()
	from.portal_name = "tp00"
	from.x = 100
	from.y = -50
	var to := PortalData.new()
	to.portal_name = "tp01"
	to.x = 900
	to.y = 120
	var path: Array = [[0, 10, 20, 0, 0, 3, 2, 120]]
	return {
		"mob_enter_field": [
			Packet.mob_enter_field(
				5,
				100100,
				10,
				-20,
				33,
				true,
				12,
				-20,
				33,
				Packet.APPEAR_REGEN,
				8,
				0,
			),
			Packet.MOB_ENTER_FIELD,
		],
		"mob_leave_field": [Packet.mob_leave_field(5, Packet.DEAD_KILLED), Packet.MOB_LEAVE_FIELD],
		"mob_change_controller": [
			Packet.mob_change_controller(5, Packet.CONTROL_CHASE),
			Packet.MOB_CHANGE_CONTROLLER,
		],
		"mob_ctrl_ack": [Packet.mob_ctrl_ack(5, true, 30, 120, 2), Packet.MOB_CTRL_ACK],
		"mob_move": [Packet.mob_move(5, 2, 0, false, 40, -20, 33, path), Packet.MOB_MOVE],
		"mob_moved": [Packet.mob_moved(5, 2, path), Packet.MOB_MOVED],
		"mob_damaged": [Packet.mob_damaged(5, -150), Packet.MOB_DAMAGED],
		"mob_affected": [Packet.mob_affected(5, 114 | (3 << 16)), Packet.MOB_AFFECTED],
		"mob_hp_indicator": [Packet.mob_hp_indicator(5, 64), Packet.MOB_HP_INDICATOR],
		"mob_stat_set": [
			Packet.mob_stat_set(
				5,
				{ TemporaryStats.MOB_STUN: [1, 2201004, 2000] },
				{ TemporaryStats.MOB_INDIE_SLOW: { 2201003: [-30, 0, 4000] } },
				{ },
				[
					{
						"caster_id": 1,
						"skill_id": 2101005,
						"damage": 9,
						"interval_ms": 1000,
						"ticks": 4,
					}
				],
			),
			Packet.MOB_STAT_SET,
		],
		"mob_stat_reset": [
			Packet.mob_stat_reset(5, { TemporaryStats.MOB_STUN: [2201004] }, [[1, 2101005]]),
			Packet.MOB_STAT_RESET,
		],
		"debug_spawn_mob": [Packet.debug_spawn_mob(100100, 30, 40, 12), Packet.DEBUG_SPAWN_MOB],
		"drop_enter_field": [
			Packet.drop_enter_field(
				Packet.DROP_ENTER_NEW,
				9,
				4000000,
				0,
				1,
				Packet.OWN_OWNER,
				10,
				20,
				5,
				12,
				0,
				300,
			),
			Packet.DROP_ENTER_FIELD,
		],
		"drop_leave_field": [
			Packet.drop_leave_field(9, Packet.DROP_LEAVE_PICKED_UP, 1),
			Packet.DROP_LEAVE_FIELD,
		],
		"drop_pickup": [Packet.drop_pickup(9, 10, 20), Packet.DROP_PICKUP],
		"meso_drop": [Packet.meso_drop(500, 10, 20), Packet.MESO_DROP],
		"reactor_enter": [Packet.reactor_enter(3, 1002000, 0, 50, 60, true), Packet.REACTOR_ENTER],
		"reactor_change": [Packet.reactor_change(3, 1, 5, 6, 0, 2, 500, 1), Packet.REACTOR_CHANGE],
		"reactor_leave": [Packet.reactor_leave(3, 4, 50, 60), Packet.REACTOR_LEAVE],
		"reactor_hit": [Packet.reactor_hit(3, 3, 400, 0), Packet.REACTOR_HIT],
		"enter_field": [
			Packet.enter_field(10001000, { "x": 1, "y": 2, "action": 0, "foothold": 4 }),
			Packet.ENTER_FIELD,
		],
		"set_field": [Packet.set_field(10001000, "east00"), Packet.SET_FIELD],
		"revive_in_town": [Packet.revive_in_town(), Packet.TRANSFER_FIELD],
		"transfer_field": [Packet.transfer_field("east00", 120, -40), Packet.TRANSFER_FIELD],
		"script_portal": [Packet.script_portal("in00", 120, -40), Packet.SCRIPT_PORTAL],
		"transfer_ignored": [
			Packet.transfer_ignored(Packet.TRANSFER_TEXT, "You can't go there."),
			Packet.TRANSFER_IGNORED,
		],
		"teleport_report": [Packet.teleport_report(from, to, true), Packet.TELEPORT_REPORT],
		"clock_timer": [Packet.clock_timer(600), Packet.CLOCK],
		"clock_time_of_day": [Packet.clock_time_of_day(13, 5, 59), Packet.CLOCK],
		"clock_destroy": [Packet.clock_destroy(), Packet.CLOCK_DESTROY],
		"ship_request": [Packet.ship_request(), Packet.SHIP_REQUEST],
		"ship_state": [Packet.ship_state(Packet.SHIP_AWAY), Packet.SHIP_STATE],
		"ship_move": [Packet.ship_move(true), Packet.SHIP_MOVE],
		"sit": [Packet.sit(-1, 3010000), Packet.SIT],
		"sit_result": [Packet.sit_result(2, 0), Packet.SIT_RESULT],
		"field_effect": [
			Packet.field_effect(
				Packet.FIELD_EFFECT_SOUND,
				{ "name": "Party1/Clear", "volume": 100 },
			),
			Packet.FIELD_EFFECT,
		],
		"weather_use": [Packet.weather_use(4, 5120000, "Snow!"), Packet.WEATHER_USE],
		"weather": [Packet.weather(5120000, "Tester", "Snow!", 30), Packet.WEATHER],
		"user_enter": [
			Packet.user_enter(
				{
					"character_id": 2,
					"name": "Other",
					"level": 30,
					"job": 200,
					"gender": 0,
					"look": [["", 2000], ["Hair", 30030]],
					"x": 5,
					"y": 6,
					"action": 0,
					"foothold": 7,
				}
			),
			Packet.USER_ENTER,
		],
		"user_leave": [Packet.user_leave(2), Packet.USER_LEAVE],
		"user_move": [Packet.user_move(path), Packet.USER_MOVE],
		"user_moved": [Packet.user_moved(2, path), Packet.USER_MOVED],
		"user_look": [
			Packet.user_look(2, [["", 2000], ["Weapon", 1302000]], { "chat": 1112100 }),
			Packet.USER_LOOK,
		],
		"user_chair": [Packet.user_chair(2, -1, 3010000), Packet.USER_CHAIR],
		"emotion": [Packet.emotion(3, -1), Packet.EMOTION],
		"user_emotion": [Packet.user_emotion(2, 3, 5000), Packet.USER_EMOTION],
		"user_effect_remote": [
			Packet.user_effect_remote(2, Packet.REMOTE_EFFECT_JOB_CHANGED, { "job": 100 }),
			Packet.USER_EFFECT_REMOTE,
		],
		"user_temporary_set": [
			Packet.user_temporary_set(2, { TemporaryStats.SPEED: [10, 4101004] }),
			Packet.USER_TEMPORARY_SET,
		],
		"user_temporary_reset": [
			Packet.user_temporary_reset(2, [TemporaryStats.SPEED]),
			Packet.USER_TEMPORARY_RESET,
		],
		"user_attack": [
			Packet.user_attack(
				2,
				Packet.attack(Packet.MELEE_ATTACK, 0, 0, [{ "id": 5, "damage": [12] }]),
			),
			Packet.USER_ATTACK,
		],
		"user_hurt": [
			Packet.user_hurt(2, Packet.user_hit(15, Packet.HIT_RESULT_HIT, 5, 0)),
			Packet.USER_HURT,
		],
		"user_hit": [Packet.user_hit(25, Packet.HIT_RESULT_GUARD, 5, 1, 3), Packet.USER_HIT],
		"attack#melee": [
			Packet.attack(
				Packet.MELEE_ATTACK,
				1001004,
				3,
				[{ "id": 5, "damage": [10, 11], "delays": [300, 420] }],
			),
			Packet.MELEE_ATTACK,
		],
		"attack#shoot": [
			Packet.attack(
				Packet.SHOOT_ATTACK,
				0,
				0,
				[{ "id": 5, "damage": [9], "delays": [500] }],
				[3, 2060000, 1],
				3101004,
			),
			Packet.SHOOT_ATTACK,
		],
		"attack#magic": [
			Packet.attack(
				Packet.MAGIC_ATTACK,
				2001005,
				1,
				[{ "id": 5, "damage": [30], "delays": [600] }],
			),
			Packet.MAGIC_ATTACK,
		],
		"chat": [Packet.chat("hello"), Packet.CHAT],
		"user_chat": [Packet.user_chat(2, "Other", false, "hi", 3), Packet.USER_CHAT],
		"hp_regen": [Packet.hp_regen(-1, 10, 20), Packet.HP_REGEN],
		"mp_regen": [Packet.mp_regen(), Packet.MP_REGEN],
	}


## Stats, EXP, items, skills, buffs and key settings of the character itself.
static func get_character_cases() -> Dictionary:
	var settings: KeySettingsData = KeySettingsData.classic()
	var quick_keys: Array[int] = []
	for key: int in 32:
		quick_keys.append(key + 2)
	return {
		"stat_changed": [
			Packet.stat_changed({ "hp": 50, "experience": 12 }, true),
			Packet.STAT_CHANGED,
		],
		"exp_changed": [Packet.exp_changed(-30), Packet.EXP_CHANGED],
		"safety_charm_used": [Packet.safety_charm_used(5130000), Packet.SAFETY_CHARM_USED],
		"death_dialog": [Packet.death_dialog(true), Packet.DEATH_DIALOG],
		"inc_exp": [Packet.inc_exp(120, true, false, 12), Packet.MESSAGE],
		"inc_meso": [Packet.inc_meso(-300), Packet.MESSAGE],
		"inc_fame": [Packet.inc_fame(1), Packet.MESSAGE],
		"inc_sp": [Packet.inc_sp(100, 3), Packet.MESSAGE],
		"pickup_result": [Packet.pickup_result(Packet.PICKUP_ITEM, 4000000, 2), Packet.MESSAGE],
		"inventory_operation": [
			Packet.inventory_operation(2, { 1: [2000000, 5], 2: [2000001, 0] }, true),
			Packet.INVENTORY_OPERATION,
		],
		"inventory_slots": [Packet.inventory_slots({ 1: 35, 4: 40 }), Packet.INVENTORY_SLOTS],
		"item_cooldown": [Packet.item_cooldown(2022000, false, 5000), Packet.ITEM_COOLDOWN],
		"arrange_items#gather": [Packet.arrange_items(Packet.GATHER_ITEMS, 2), Packet.GATHER_ITEMS],
		"arrange_items#sort": [Packet.arrange_items(Packet.SORT_ITEMS, 4), Packet.SORT_ITEMS],
		"item_move": [Packet.item_move(2, 3, 0, -1, 15, 25), Packet.ITEM_MOVE],
		"use_item": [Packet.use_item(1, 2000000), Packet.USE_ITEM],
		"scroll": [Packet.scroll(4, 1, -11), Packet.SCROLL],
		"scroll_result": [Packet.scroll_result(1, 1, 2040001, 1002000), Packet.SCROLL_RESULT],
		"stat_reset": [Packet.stat_reset(6, 5050000), Packet.STAT_RESET],
		"stat_reset_result": [Packet.stat_reset_result(5050000, true), Packet.STAT_RESET_RESULT],
		"script_item": [Packet.script_item(2, 7, 2430000), Packet.SCRIPT_ITEM],
		"portable_storage": [Packet.portable_storage(3), Packet.PORTABLE_STORAGE],
		"effect_item_use": [Packet.effect_item_use(5010000, 2), Packet.EFFECT_ITEM_USE],
		"effect_item": [Packet.effect_item(1, 5010000), Packet.EFFECT_ITEM],
		"ability_up": [Packet.ability_up("strength", 1), Packet.ABILITY_UP],
		"skill_up": [Packet.skill_up(1000001, 1), Packet.SKILL_UP],
		"skill_changed": [Packet.skill_changed({ 1000001: 2 }, true), Packet.SKILL_CHANGED],
		"skill_use": [Packet.skill_use(2301004, 5, 10, 20, Packet.NO_PARTY_MASK), Packet.SKILL_USE],
		"skill_cancel": [Packet.skill_cancel(4001003), Packet.SKILL_CANCEL],
		"skill_cooldown": [Packet.skill_cooldown(1121010, 300000), Packet.SKILL_COOLDOWN],
		"buff_expired": [Packet.buff_expired(), Packet.BUFF_EXPIRED],
		"temporary_stat_set": [
			Packet.temporary_stat_set(
				{ TemporaryStats.SPEED: [10, 4101004, 120000] },
				{ TemporaryStats.INDIE_PAD: { 4201002: [5, 0, 60000] } },
				{ TemporaryStats.DARK_SIGHT: 1 },
			),
			Packet.TEMPORARY_STAT_SET,
		],
		"temporary_stat_reset": [
			Packet.temporary_stat_reset({ TemporaryStats.SPEED: [4101004] }),
			Packet.TEMPORARY_STAT_RESET,
		],
		"user_effect_heal": [Packet.user_effect_heal(120), Packet.USER_EFFECT],
		"user_effect_affected": [Packet.user_effect_affected(2301002), Packet.USER_EFFECT],
		"quest_clear_effect": [Packet.quest_clear_effect(), Packet.USER_EFFECT],
		"quest_items_effect": [
			Packet.quest_items_effect([[4000000, -10], [2000000, 5]]),
			Packet.USER_EFFECT,
		],
		"quest_effect": [Packet.quest_effect("You got a reward.", 2), Packet.USER_EFFECT],
		"citizenship_effect": [
			Packet.citizenship_effect(Packet.USER_EFFECT_CITIZENSHIP_GET, 1, 30),
			Packet.USER_EFFECT,
		],
		"key_map": [Packet.key_map(settings), Packet.KEY_MAP],
		"change_key_map": [
			Packet.change_key_map(1, { 30: [4, 1001004], 31: [0, 0] }),
			Packet.CHANGE_KEY_MAP,
		],
		"select_key_preset": [Packet.select_key_preset(2), Packet.SELECT_KEY_PRESET],
		"key_preset": [Packet.key_preset(2), Packet.KEY_PRESET],
		"change_quick_slot_keys": [
			Packet.change_quick_slot_keys(quick_keys),
			Packet.CHANGE_QUICK_SLOT_KEYS,
		],
		"set_pet_potion": [Packet.set_pet_potion(1, 2000003), Packet.SET_PET_POTION],
		"appearance_changed": [
			Packet.appearance_changed({ "skin": 2, "face": 20001, "hair": 30040 }),
			Packet.APPEARANCE,
		],
		"profession": [Packet.profession(92000000, 3, 120, true), Packet.PROFESSION],
		"auto_screenshot": [Packet.auto_screenshot(500), Packet.AUTO_SCREENSHOT],
	}


## NPC talk and dialogs, shops, storage and quests.
static func get_npc_cases() -> Dictionary:
	var goods: Array = [
		{
			"item_id": 2000000,
			"price": 50,
			"quantity": 1,
			"unit_price": 0.0,
			"max_per_slot": 100,
			"level_limit": 0,
		},
	]
	var contents: Dictionary = {
		"npc_id": 1012009,
		"slots": 4,
		"mesos": 1000,
		"items": { 2: [[2000000, 3]] },
	}
	return {
		"npc_talk": [Packet.npc_talk(1012100, 100, 200), Packet.NPC_TALK],
		"npc_dialog": [
			Packet.npc_dialog(1012100, 0, "Hello there.", { "prev": false, "next": true }),
			Packet.NPC_DIALOG,
		],
		"npc_dialog_reply": [Packet.npc_dialog_reply(3, 12), Packet.NPC_DIALOG_REPLY],
		"shop_open": [
			Packet.shop_open(1011100, goods, [{ "item_id": 4000000, "count": 3, "price": 6 }], 1),
			Packet.SHOP_OPEN,
		],
		"shop_buy": [Packet.shop_buy(0, 2000000, 10), Packet.SHOP_REQUEST],
		"shop_sell": [Packet.shop_sell(4, 2, 4000000, 3), Packet.SHOP_REQUEST],
		"shop_recharge": [Packet.shop_recharge(5), Packet.SHOP_REQUEST],
		"shop_buy_back": [Packet.shop_buy_back(0), Packet.SHOP_REQUEST],
		"shop_close": [Packet.shop_close(), Packet.SHOP_REQUEST],
		"shop_result": [Packet.shop_result(Packet.SHOP_UNDER_LEVEL, 30), Packet.SHOP_RESULT],
		"storage_result": [
			Packet.storage_result(Packet.STORAGE_OPENED, contents),
			Packet.STORAGE_RESULT,
		],
		"storage_get": [Packet.storage_get(2, 0, 3), Packet.STORAGE_REQUEST],
		"storage_put": [Packet.storage_put(2, 1, 2000000, 3), Packet.STORAGE_REQUEST],
		"storage_sort": [Packet.storage_sort(), Packet.STORAGE_REQUEST],
		"storage_mesos": [Packet.storage_mesos(-500), Packet.STORAGE_REQUEST],
		"storage_close": [Packet.storage_close(), Packet.STORAGE_REQUEST],
		"quest_action": [
			Packet.quest_action(Packet.QUEST_COMPLETE, 1021, 1012100, 3, 4, 2),
			Packet.QUEST_ACTION,
		],
		"quest_record": [Packet.quest_record(1021, 1, "001"), Packet.QUEST_RECORD],
		"quest_result": [
			Packet.quest_result(Packet.QUEST_SUCCESS, 1021, 1012100, 1022),
			Packet.QUEST_RESULT,
		],
		"quest_records": [
			Packet.quest_records({ 1021: "001" }, { 1000: 1700000000 }, { 510000: "town=1" }),
			Packet.QUEST_RECORDS,
		],
		"quest_ex": [Packet.quest_ex(510000, "town=1;exp=30"), Packet.QUEST_EX],
	}


## Parties, chat, whispers, buddies, fame, trade, mini rooms, player shops, megaphones and mail.
static func get_social_cases() -> Dictionary:
	var lines := PackedStringArray(["first line", "second line"])
	var item_lines: Array[Dictionary] = [
		{ "text": "Tester : look", "item": { "item_id": 1302000, "data": { } } },
	]
	var mails: Array[Dictionary] = [
		{ "id": 1, "sender": "Maple Admin", "item_id": 2000000, "count": 5 }
	]
	return {
		"party_request": [
			Packet.party_request(Packet.PARTY_INVITE_PLAYER, { "name": "Other" }),
			Packet.PARTY_REQUEST,
		],
		"party_reply": [Packet.party_reply(2, Packet.INVITE_ACCEPTED), Packet.PARTY_REPLY],
		"party_data": [
			Packet.party_data({ "id": 1, "leader_id": 2, "members": [] }),
			Packet.PARTY_DATA,
		],
		"party_result": [
			Packet.party_result(Packet.PARTY_RESULT_JOINED, "Other", 2, true),
			Packet.PARTY_RESULT,
		],
		"party_invite": [Packet.party_invite(2, "Other", 30, 200), Packet.PARTY_INVITE],
		"party_hp": [Packet.party_hp(2, 300, 500), Packet.PARTY_HP],
		"group_chat": [Packet.group_chat(Packet.GROUP_PARTY, [2, 3], "hi all"), Packet.GROUP_CHAT],
		"group_chat_line": [
			Packet.group_chat_line(Packet.GROUP_BUDDY, 2, "Other", "hi"),
			Packet.GROUP_CHAT_LINE,
		],
		"whisper": [Packet.whisper("Other", "psst"), Packet.WHISPER],
		"whisper_result": [Packet.whisper_result("Other", true, false), Packet.WHISPER_RESULT],
		"whisper_in": [
			Packet.whisper_in("Other", 1, "Windia-2", false, "psst", true),
			Packet.WHISPER_IN,
		],
		"whisper_block": [Packet.whisper_block("Other"), Packet.WHISPER_BLOCK],
		"find": [Packet.find("Other"), Packet.FIND],
		"find_result": [
			Packet.find_result("Other", Packet.FIND_MAP, 10001000, 0),
			Packet.FIND_RESULT,
		],
		"chat_line": [Packet.chat_line("a line", 3), Packet.CHAT_LINE],
		"notice": [Packet.notice("Notice text"), Packet.NOTICE],
		"notice_line": [Packet.notice_line("Everyone listen"), Packet.NOTICE_LINE],
		"notice_ticker": [Packet.notice_ticker("Ticker"), Packet.NOTICE_TICKER],
		"megaphone": [Packet.megaphone(3, 5071000, "hello", true), Packet.MEGAPHONE],
		"item_megaphone": [
			Packet.item_megaphone(3, 5076000, lines, [{ "tab": 1, "slot": 2 }], false),
			Packet.MEGAPHONE,
		],
		"megaphone_line": [
			Packet.megaphone_line(1, "Tester : hello", 2, true),
			Packet.MEGAPHONE_LINE,
		],
		"item_megaphone_line": [
			Packet.item_megaphone_line(false, item_lines, 2, false),
			Packet.MEGAPHONE_LINE,
		],
		"megaphone_sent": [Packet.megaphone_sent(), Packet.MEGAPHONE_SENT],
		"buddy_request": [
			Packet.buddy_request(Packet.BUDDY_ADD, { "name": "Other", "group": "Friends" }),
			Packet.BUDDY_REQUEST,
		],
		"buddy_list": [
			Packet.buddy_list(
				20,
				["Friends"],
				[{ "id": 2, "name": "Other", "group": "Friends", "channel": 1 }],
				false,
				[{ "name": "Rude", "memo": "" }],
			),
			Packet.BUDDY_LIST,
		],
		"buddy_result": [
			Packet.buddy_result(Packet.BUDDY_RESULT_SENT, "Other"),
			Packet.BUDDY_RESULT,
		],
		"buddy_invite": [Packet.buddy_invite(2, "Other"), Packet.BUDDY_INVITE],
		"buddy_login": [Packet.buddy_login("Other"), Packet.BUDDY_LOGIN],
		"buddy_location": [
			Packet.buddy_location(2, Packet.FIND_OTHER_CHANNEL, 0, "Windia-3"),
			Packet.BUDDY_LOCATION,
		],
		"character_info_request": [
			Packet.character_info_request(2, true),
			Packet.CHARACTER_INFO_REQUEST,
		],
		"character_info": [
			Packet.character_info(
				2,
				"Other",
				30,
				200,
				12,
				[["", 2000]],
				[[1302000, 1]],
				"town=1",
				true,
				{ "item_id": 5000000, "name": "Kitty" },
			),
			Packet.CHARACTER_INFO,
		],
		"fame": [Packet.fame(2, true), Packet.FAME],
		"fame_result": [
			Packet.fame_result(Packet.FAME_RESULT_GIVEN, "Other", false, 11, 2),
			Packet.FAME_RESULT,
		],
		"maple_chat": [
			Packet.maple_chat(Packet.MAPLE_CHAT_INVITE, { "name": "Other" }),
			Packet.MAPLE_CHAT,
		],
		"maple_chat_event": [
			Packet.maple_chat_event(
				4,
				Packet.MAPLE_CHAT_EVENT_LINE,
				{ "name": "Other", "text": "yo" },
			),
			Packet.MAPLE_CHAT_EVENT,
		],
		"trade": [Packet.trade(Packet.TRADE_PUT_MESOS, { "amount": 1000 }), Packet.TRADE],
		"trade_event": [
			Packet.trade_event(Packet.TRADE_EVENT_RESULT, { "result": Packet.TRADE_RESULT_FAILED }),
			Packet.TRADE_EVENT,
		],
		"mini_room": [Packet.mini_room(Packet.MINI_ROOM_FLIP, { "index": 3 }), Packet.MINI_ROOM],
		"mini_room_event": [
			Packet.mini_room_event(Packet.MINI_ROOM_EVENT_STONE, { "x": 7, "y": 7, "color": 1 }),
			Packet.MINI_ROOM_EVENT,
		],
		"mini_room_balloon": [
			Packet.mini_room_balloon(2, { "kind": Packet.MINI_ROOM_OMOK, "title": "Omok!" }),
			Packet.MINI_ROOM_BALLOON,
		],
		"player_shop": [
			Packet.player_shop(Packet.PLAYER_SHOP_BUY, { "index": 0, "bundles": 2 }),
			Packet.PLAYER_SHOP,
		],
		"player_shop_event": [
			Packet.player_shop_event(Packet.PLAYER_SHOP_EVENT_STATE, { "state": 1 }),
			Packet.PLAYER_SHOP_EVENT,
		],
		"mail": [Packet.mail(1, Packet.MAIL_CLAIM), Packet.MAIL],
		"mail_list": [Packet.mail_list(mails, true), Packet.MAIL_LIST],
		"mail_result": [
			Packet.mail_result(Packet.MAIL_RESULT_ITEM, 1, mails[0]),
			Packet.MAIL_RESULT,
		],
		"report": [
			Packet.report(3, "Rude", "spamming", [{ "sender": "Rude", "text": "buy", "kind": 0 }]),
			Packet.REPORT,
		],
		"report_result": [Packet.report_result(Packet.REPORT_SUCCESS, 5, 1), Packet.REPORT_RESULT],
		"report_state": [Packet.report_state(5, 1, true), Packet.REPORT_STATE],
	}


## Crafting, the Cash Shop, pets, housing, the Beauty Album, dev tools and commands.
static func get_systems_cases() -> Dictionary:
	var book: Dictionary = { 0: { "open": true, "slots": { 0: 30030 } } }
	return {
		"craft": [
			Packet.craft(1, { "profession": 92000000, "key": "a", "count": -1 }),
			Packet.CRAFT,
		],
		"craft_result": [
			Packet.craft_result(1, 0, { "item_id": 4011000, "item_count": 1 }),
			Packet.CRAFT_RESULT,
		],
		"cash_shop": [Packet.cash_shop(2, { "sn": 10000001 }), Packet.CASH_SHOP],
		"cash_shop_event": [Packet.cash_shop_event(3, { "points": 500 }), Packet.CASH_SHOP_EVENT],
		"pet": [Packet.pet(1, { "slot": 2 }), Packet.PET],
		"pet_event": [Packet.pet_event(4, { "character_id": 1, "level": 3 }), Packet.PET_EVENT],
		"housing": [Packet.housing(0, { "account_id": 3 }), Packet.HOUSING],
		"housing_event": [Packet.housing_event(1, { "result": 0 }), Packet.HOUSING_EVENT],
		"beauty_album": [Packet.beauty_album(1, 0, 2), Packet.BEAUTY_ALBUM],
		"beauty_album_state": [Packet.beauty_album_state(1, 0, 0, book), Packet.BEAUTY_ALBUM_STATE],
		"dev": [Packet.dev(Packet.DEV_WARP, { "map_id": 10001000 }), Packet.DEV],
		"dev_state": [Packet.dev_state(true, { "god_mode": false }), Packet.DEV_STATE],
		"dev_hold": [Packet.dev_hold(1.5, -2.0, 30.25, 0.0, true), Packet.DEV_HOLD],
		"command": [Packet.command("/help"), Packet.COMMAND],
	}
