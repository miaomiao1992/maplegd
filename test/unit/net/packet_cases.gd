## Every packet builder called with fixed, representative arguments, by group: builder name ->
## [message, expected op]. A builder used with several ops is listed once per op as "name#variant".
## test_packet_builders.gd checks each message and that every builder is listed here.
##
## The builders live in [Packet] and, as the packet split moves them, in the feature classes under
## res://net/packets/ (PartyPackets, TradePackets...). Cases call a builder by name on whichever
## class has it ([method build]) and read sub-codes by their Packet-era names ([method code]), so a
## builder that moves keeps its case and its snapshot unchanged. The expected ops stay literal:
## every op number stays in Packet, the op registry.
extends RefCounted

## Where the feature packet classes live.
const FEATURE_FOLDER: String = "res://net/packets/"

## Builder name -> the script that has it, filled on first use.
static var _owners: Dictionary[String, GDScript] = { }


## Packet's script, found by its class name (a path would break when it moves).
static func packet_script() -> GDScript:
	return script_of_class(&"Packet")


static func script_of_class(class_id: StringName) -> GDScript:
	for entry: Dictionary in ProjectSettings.get_global_class_list():
		if entry["class"] == class_id:
			return load(entry["path"]) as GDScript
	return null


## The feature packet classes (every global class under [constant FEATURE_FOLDER]), by class name.
static func feature_scripts() -> Dictionary[String, GDScript]:
	var found: Dictionary[String, GDScript] = { }
	for entry: Dictionary in ProjectSettings.get_global_class_list():
		if str(entry["path"]).begins_with(FEATURE_FOLDER):
			found[str(entry["class"])] = load(entry["path"]) as GDScript
	return found


## Packet's script first, then every feature class.
static func builder_scripts() -> Array[GDScript]:
	var scripts: Array[GDScript] = [packet_script()]
	scripts.append_array(feature_scripts().values())
	return scripts


## The public static functions of [param script] (its builders).
static func builders_of(script: GDScript) -> Array[String]:
	var names: Array[String] = []
	for method: Dictionary in script.get_script_method_list():
		var method_name: String = method["name"]
		if not method_name.begins_with("_") and method["flags"] & METHOD_FLAG_STATIC:
			names.append(method_name)
	return names


## Builder [param builder_name] called with [param args] on the class that has it.
static func build(builder_name: String, args: Array) -> Dictionary:
	if _owners.is_empty():
		for script: GDScript in builder_scripts():
			for owned: String in builders_of(script):
				_owners[owned] = script
	if not _owners.has(builder_name):
		push_error("No packet class has a builder named %s." % builder_name)
		return { }
	return _owners[builder_name].callv(builder_name, args)


## The sub-code Packet named [param constant_name]: Packet's own; else a feature class's
## constant of the same full name ("HIT_RESULT_HIT" kept whole in CombatPackets); else the
## feature class's with its prefix dropped ("PARTY_INVITE" -> PartyPackets.INVITE). A name two
## feature classes both have is an error: the case would read the wrong one.
static func code(constant_name: String) -> Variant:
	var constants: Dictionary = packet_script().get_script_constant_map()
	if constants.has(constant_name):
		return constants[constant_name]
	var features: Dictionary[String, GDScript] = feature_scripts()
	var found: Array[String] = []
	var value: Variant = null
	for class_id: String in features:
		var moved: Dictionary = features[class_id].get_script_constant_map()
		var prefix: String = class_id.trim_suffix("Packets").to_snake_case().to_upper() + "_"
		var short: String = constant_name.trim_prefix(prefix)
		if moved.has(constant_name):
			found.append("%s.%s" % [class_id, constant_name])
			value = moved[constant_name]
		elif constant_name.begins_with(prefix) and moved.has(short):
			found.append("%s.%s" % [class_id, short])
			value = moved[short]
	if found.size() > 1:
		push_error("%s is in several packet classes: %s." % [constant_name, ", ".join(found)])
		return null
	if found.is_empty():
		push_error("No packet class has a constant for %s." % constant_name)
	return value


## A party drop's Pick-Up Rights fields (drops.md 20b): Party Leader mode with a member list.
static func party_rights() -> Dictionary:
	var rights := DropRights.new()
	rights.loot_mode = Parties.LOOT_LEADER
	rights.priority_owner_id = 1
	rights.leader_rule = true
	rights.leader_ids = [1]
	rights.set_members(1, true, [1, 2])
	return rights.to_message(4000)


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
		"join": [build("join", [stats, equipment, items]), Packet.JOIN],
		"joined": [build("joined", [42]), Packet.JOINED],
		"login": [build("login", ["admin", "secret"]), Packet.LOGIN],
		"login_result": [build("login_result", [0, 3, "admin", true]), Packet.LOGIN_RESULT],
		"world_list_request": [build("world_list_request", []), Packet.WORLD_LIST_REQUEST],
		"world_list": [build("world_list", [worlds, 0]), Packet.WORLD_LIST],
		"world_select": [build("world_select", [0]), Packet.WORLD_SELECT],
		"channel_status": [build("channel_status", [0, [{ "id": 0, "load": 30, "status": 0 }]]), Packet.CHANNEL_STATUS],
		"change_channel": [build("change_channel", [2]), Packet.CHANGE_CHANNEL],
		"channel_change_refused": [build("channel_change_refused", [1]), Packet.CHANNEL_CHANGE_REFUSED],
		"channel_changed": [build("channel_changed", [1, 10001000, "sp", Vector2i(-120, 334)]), Packet.CHANNEL_CHANGED],
		"channel_select": [build("channel_select", [0, 3]), Packet.CHANNEL_SELECT],
		"character_list": [build("character_list", [0, [entry], 7, 3]), Packet.CHARACTER_LIST],
		"name_check": [build("name_check", ["Newbie"]), Packet.NAME_CHECK],
		"name_check_result": [build("name_check_result", ["Newbie", 1]), Packet.NAME_CHECK_RESULT],
		"create_character": [build("create_character", [choice]), Packet.CREATE_CHARACTER],
		"create_result": [build("create_result", [0, entry]), Packet.CREATE_RESULT],
		"delete_request#reserve": [build("delete_request", [code("DELETE_RESERVE"), 7]), Packet.DELETE_RESERVE],
		"delete_request#cancel": [build("delete_request", [code("DELETE_CANCEL"), 7]), Packet.DELETE_CANCEL],
		"delete_request#delete": [build("delete_request", [code("DELETE_CHARACTER"), 7]), Packet.DELETE_CHARACTER],
		"delete_result": [build("delete_result", [7, 0, 1700000000]), Packet.DELETE_RESULT],
		"select_character": [build("select_character", [7]), Packet.SELECT_CHARACTER],
		"select_result": [build("select_result", [0, 7, 10001000]), Packet.SELECT_RESULT],
		"logout": [build("logout", []), Packet.LOGOUT],
		"character_data": [
			build("character_data", [stats, { "skin": 1, "face": 20000, "hair": 30030 }, 2]),
			Packet.CHARACTER_DATA,
		],
		"go_to_select": [build("go_to_select", ["token-1", 0, 1]), Packet.GO_TO_SELECT],
		"shutdown": [build("shutdown", []), Packet.SHUTDOWN],
	}


## Mobs, drops, reactors, portals, clocks, ships, seats and field effects.
static func get_field_cases() -> Dictionary:
	var own_owner: Variant = code("OWN_OWNER")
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
			build("mob_enter_field", [5, 100100, 10, -20, 33, true, 12, -20, 33, code("APPEAR_REGEN"), 8, 0]),
			Packet.MOB_ENTER_FIELD,
		],
		"mob_leave_field": [build("mob_leave_field", [5, code("DEAD_KILLED")]), Packet.MOB_LEAVE_FIELD],
		"mob_change_controller": [
			build("mob_change_controller", [5, code("CONTROL_CHASE")]),
			Packet.MOB_CHANGE_CONTROLLER,
		],
		"mob_ctrl_ack": [build("mob_ctrl_ack", [5, true, 30, 120, 2]), Packet.MOB_CTRL_ACK],
		"mob_move": [build("mob_move", [5, 2, 0, false, 40, -20, 33, path]), Packet.MOB_MOVE],
		"mob_moved": [build("mob_moved", [5, 2, path]), Packet.MOB_MOVED],
		"mob_damaged": [build("mob_damaged", [5, -150]), Packet.MOB_DAMAGED],
		"friendly_mob_damaged": [
			build("friendly_mob_damaged", [5, code("MOB_DAMAGE_SHOWN"), 63, 4937, 5000]),
			Packet.MOB_DAMAGED,
		],
		"mob_hit_by_mob": [build("mob_hit_by_mob", [7, 1001, 5]), Packet.MOB_HIT_BY_MOB],
		"mob_push": [build("mob_push", [5, 5, 1, 0, 320, -20, 44]), Packet.MOB_PUSH],
		"mob_pushed": [
			build("mob_pushed", [5, { "type": 2, "direction": 0, "hit": 0, "x": 40, "y": -20, "damage": 12 }]),
			Packet.MOB_PUSHED,
		],
		"mob_affected": [build("mob_affected", [5, 114 | (3 << 16)]), Packet.MOB_AFFECTED],
		"mob_hp_indicator": [build("mob_hp_indicator", [5, 64]), Packet.MOB_HP_INDICATOR],
		"mob_stat_set": [
			build(
				"mob_stat_set",
				[
					5,
					{ TemporaryStats.MOB_STUN: [1, 2201004, 2000] },
					{ TemporaryStats.MOB_INDIE_SLOW: { 2201003: [-30, 0, 4000] } },
					{ },
					[{ "caster_id": 1, "skill_id": 2101005, "damage": 9, "interval_ms": 1000, "ticks": 4 }],
				],
			),
			Packet.MOB_STAT_SET,
		],
		"mob_stat_reset": [
			build("mob_stat_reset", [5, { TemporaryStats.MOB_STUN: [2201004] }, [[1, 2101005]]]),
			Packet.MOB_STAT_RESET,
		],
		"debug_spawn_mob": [build("debug_spawn_mob", [100100, 30, 40, 12]), Packet.DEBUG_SPAWN_MOB],
		"drop_enter_field": [
			build("drop_enter_field", [code("DROP_ENTER_NEW"), 9, 4000000, 0, 1, own_owner, 10, 20, 5, 12, 0, 300]),
			Packet.DROP_ENTER_FIELD,
		],
		"drop_enter_field#party": [
			build(
				"drop_enter_field",
				[code("DROP_ENTER_EXISTING"), 9, 0, 50, 3, code("DROP_OWN_PARTY"), 10, 20, 5, 0, 0, 0, party_rights()],
			),
			Packet.DROP_ENTER_FIELD,
		],
		"drop_leave_field": [build("drop_leave_field", [9, code("DROP_LEAVE_PICKED_UP"), 1]), Packet.DROP_LEAVE_FIELD],
		"drop_priority_over": [build("drop_priority_over", [9]), Packet.DROP_PRIORITY_OVER],
		"drop_member_list": [build("drop_member_list", [9, 1, true, [1, 2]]), Packet.DROP_MEMBER_LIST],
		"drop_pickup": [build("drop_pickup", [9, 10, 20]), Packet.DROP_PICKUP],
		"meso_drop": [build("meso_drop", [500, 10, 20]), Packet.MESO_DROP],
		"reactor_enter": [build("reactor_enter", [3, 1002000, 0, 50, 60, true]), Packet.REACTOR_ENTER],
		"reactor_change": [build("reactor_change", [3, 1, 5, 6, 0, 2, 500, 1]), Packet.REACTOR_CHANGE],
		"reactor_leave": [build("reactor_leave", [3, 4, 50, 60]), Packet.REACTOR_LEAVE],
		"reactor_hit": [build("reactor_hit", [3, 3, 400, 0]), Packet.REACTOR_HIT],
		"enter_field": [
			build("enter_field", [10001000, { "x": 1, "y": 2, "action": 0, "foothold": 4 }]),
			Packet.ENTER_FIELD,
		],
		"set_field": [build("set_field", [10001000, "east00"]), Packet.SET_FIELD],
		"field_ready": [build("field_ready", []), Packet.FIELD_READY],
		"position_teleport": [build("position_teleport", [120, -40]), Packet.POSITION_TELEPORT],
		"revive_in_town": [build("revive_in_town", []), Packet.TRANSFER_FIELD],
		"transfer_field": [build("transfer_field", ["east00", 120, -40]), Packet.TRANSFER_FIELD],
		"script_portal": [build("script_portal", ["in00", 120, -40]), Packet.SCRIPT_PORTAL],
		"transfer_ignored": [
			build("transfer_ignored", [code("TRANSFER_TEXT"), "You can't go there."]),
			Packet.TRANSFER_IGNORED,
		],
		"teleport_report": [build("teleport_report", [from, to, true]), Packet.TELEPORT_REPORT],
		"clock_timer": [build("clock_timer", [600]), Packet.CLOCK],
		"clock_time_of_day": [build("clock_time_of_day", [13, 5, 59]), Packet.CLOCK],
		"clock_destroy": [build("clock_destroy", []), Packet.CLOCK_DESTROY],
		"ship_request": [build("ship_request", []), Packet.SHIP_REQUEST],
		"ship_state": [build("ship_state", [code("SHIP_AWAY")]), Packet.SHIP_STATE],
		"ship_move": [build("ship_move", [true]), Packet.SHIP_MOVE],
		"sit": [build("sit", [-1, 3010000]), Packet.SIT],
		"sit_result": [build("sit_result", [2, 0]), Packet.SIT_RESULT],
		"field_effect": [
			build("field_effect", [code("FIELD_EFFECT_SOUND"), { "name": "Party1/Clear", "volume": 100 }]),
			Packet.FIELD_EFFECT,
		],
		"weather_use": [build("weather_use", [4, 5120000, "Snow!"]), Packet.WEATHER_USE],
		"weather": [build("weather", [5120000, "Tester", "Snow!", 30]), Packet.WEATHER],
		"user_enter": [
			build(
				"user_enter",
				[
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
				],
			),
			Packet.USER_ENTER,
		],
		"user_leave": [build("user_leave", [2]), Packet.USER_LEAVE],
		"user_move": [build("user_move", [path]), Packet.USER_MOVE],
		"user_moved": [build("user_moved", [2, path]), Packet.USER_MOVED],
		"user_look": [build("user_look", [2, [["", 2000], ["Weapon", 1302000]], { "chat": 1112100 }]), Packet.USER_LOOK],
		"effect_options_change": [build("effect_options_change", [[1, 0, 1, 1, 0]]), Packet.EFFECT_OPTIONS_CHANGE],
		"effect_options": [build("effect_options", [2, [1, 0, 1, 1, 0]]), Packet.EFFECT_OPTIONS],
		"user_chair": [build("user_chair", [2, -1, 3010000]), Packet.USER_CHAIR],
		"emotion": [build("emotion", [3, -1]), Packet.EMOTION],
		"user_emotion": [build("user_emotion", [2, 3, 5000]), Packet.USER_EMOTION],
		"user_effect_remote": [
			build("user_effect_remote", [2, code("REMOTE_EFFECT_JOB_CHANGED"), { "job": 100 }]),
			Packet.USER_EFFECT_REMOTE,
		],
		"user_temporary_set": [
			build("user_temporary_set", [2, { TemporaryStats.SPEED: [10, 4101004] }]),
			Packet.USER_TEMPORARY_SET,
		],
		"user_temporary_reset": [
			build("user_temporary_reset", [2, [TemporaryStats.SPEED]]),
			Packet.USER_TEMPORARY_RESET,
		],
		"user_attack": [
			build("user_attack", [2, build("attack", [code("MELEE_ATTACK"), 0, 0, [{ "id": 5, "damage": [12] }]])]),
			Packet.USER_ATTACK,
		],
		"user_hurt": [build("user_hurt", [2, build("user_hit", [15, code("HIT_RESULT_HIT"), 5, 0])]), Packet.USER_HURT],
		"user_hit": [build("user_hit", [25, code("HIT_RESULT_GUARD"), 5, 1, 3]), Packet.USER_HIT],
		"attack#melee": [
			build("attack", [code("MELEE_ATTACK"), 1001004, 3, [{ "id": 5, "damage": [10, 11], "delays": [300, 420] }]]),
			Packet.MELEE_ATTACK,
		],
		"attack#shoot": [
			build(
				"attack",
				[code("SHOOT_ATTACK"), 0, 0, [{ "id": 5, "damage": [9], "delays": [500] }], [3, 2060000, 1], 3101004],
			),
			Packet.SHOOT_ATTACK,
		],
		"attack#magic": [
			build("attack", [code("MAGIC_ATTACK"), 2001005, 1, [{ "id": 5, "damage": [30], "delays": [600] }]]),
			Packet.MAGIC_ATTACK,
		],
		"chat": [build("chat", ["hello"]), Packet.CHAT],
		"user_chat": [build("user_chat", [2, "Other", false, "hi", 3]), Packet.USER_CHAT],
		"hp_regen": [build("hp_regen", [-1, 10, 20]), Packet.HP_REGEN],
		"mp_regen": [build("mp_regen", []), Packet.MP_REGEN],
	}


## Stats, EXP, items, skills, buffs and key settings of the character itself.
static func get_character_cases() -> Dictionary:
	var pickup_item: Variant = code("PICKUP_ITEM")
	var yes: bool = true
	var settings: KeySettingsData = KeySettingsData.classic()
	var quick_keys: Array[int] = []
	for key: int in 32:
		quick_keys.append(key + 2)
	return {
		"stat_changed": [build("stat_changed", [{ "hp": 50, "experience": 12 }, true]), Packet.STAT_CHANGED],
		"exp_changed": [build("exp_changed", [-30]), Packet.EXP_CHANGED],
		"safety_charm_used": [build("safety_charm_used", [5130000]), Packet.SAFETY_CHARM_USED],
		"death_dialog": [build("death_dialog", [true]), Packet.DEATH_DIALOG],
		"inc_exp": [build("inc_exp", [120, true, false, 12]), Packet.MESSAGE],
		"inc_meso": [build("inc_meso", [-300]), Packet.MESSAGE],
		"inc_fame": [build("inc_fame", [1]), Packet.MESSAGE],
		"inc_sp": [build("inc_sp", [100, 3]), Packet.MESSAGE],
		"pickup_result": [build("pickup_result", [pickup_item, 4000000, 2]), Packet.MESSAGE],
		"inventory_operation": [
			build("inventory_operation", [2, { 1: [2000000, 5], 2: [2000001, 0] }, true]),
			Packet.INVENTORY_OPERATION,
		],
		"inventory_slots": [build("inventory_slots", [{ 1: 35, 4: 40 }]), Packet.INVENTORY_SLOTS],
		"item_cooldown": [build("item_cooldown", [2022000, false, 5000]), Packet.ITEM_COOLDOWN],
		"arrange_items#gather": [build("arrange_items", [code("GATHER_ITEMS"), 2]), Packet.GATHER_ITEMS],
		"arrange_items#sort": [build("arrange_items", [code("SORT_ITEMS"), 4]), Packet.SORT_ITEMS],
		"item_move": [build("item_move", [2, 3, 0, -1, 15, 25]), Packet.ITEM_MOVE],
		"use_item": [build("use_item", [1, 2000000]), Packet.USE_ITEM],
		"scroll": [build("scroll", [4, 1, -11]), Packet.SCROLL],
		"scroll_result": [build("scroll_result", [1, 1, 2040001, 1002000]), Packet.SCROLL_RESULT],
		"stat_reset": [build("stat_reset", [6, 5050000]), Packet.STAT_RESET],
		"stat_reset_result": [build("stat_reset_result", [5050000, yes]), Packet.STAT_RESET_RESULT],
		"script_item": [build("script_item", [2, 7, 2430000]), Packet.SCRIPT_ITEM],
		"portable_storage": [build("portable_storage", [3]), Packet.PORTABLE_STORAGE],
		"effect_item_use": [build("effect_item_use", [5010000, 2]), Packet.EFFECT_ITEM_USE],
		"effect_item": [build("effect_item", [1, 5010000]), Packet.EFFECT_ITEM],
		"ability_up": [build("ability_up", ["strength", 1]), Packet.ABILITY_UP],
		"skill_up": [build("skill_up", [1000001, 1]), Packet.SKILL_UP],
		"skill_changed": [build("skill_changed", [{ 1000001: 2 }, true]), Packet.SKILL_CHANGED],
		"skill_use": [build("skill_use", [2301004, 5, 10, 20, code("NO_PARTY_MASK")]), Packet.SKILL_USE],
		"skill_cancel": [build("skill_cancel", [4001003]), Packet.SKILL_CANCEL],
		"skill_cooldown": [build("skill_cooldown", [1121010, 300000]), Packet.SKILL_COOLDOWN],
		"buff_expired": [build("buff_expired", []), Packet.BUFF_EXPIRED],
		"temporary_stat_set": [
			build(
				"temporary_stat_set",
				[
					{ TemporaryStats.SPEED: [10, 4101004, 120000] },
					{ TemporaryStats.INDIE_PAD: { 4201002: [5, 0, 60000] } },
					{ TemporaryStats.DARK_SIGHT: 1 },
				],
			),
			Packet.TEMPORARY_STAT_SET,
		],
		"temporary_stat_reset": [
			build("temporary_stat_reset", [{ TemporaryStats.SPEED: [4101004] }]),
			Packet.TEMPORARY_STAT_RESET,
		],
		"user_effect_heal": [build("user_effect_heal", [120]), Packet.USER_EFFECT],
		"user_effect_affected": [build("user_effect_affected", [2301002]), Packet.USER_EFFECT],
		"user_effect_skill_use": [build("user_effect_skill_use", [2100000, 20]), Packet.USER_EFFECT],
		"quest_clear_effect": [build("quest_clear_effect", []), Packet.USER_EFFECT],
		"portal_sound_effect": [build("portal_sound_effect", []), Packet.USER_EFFECT],
		"quest_items_effect": [build("quest_items_effect", [[[4000000, -10], [2000000, 5]]]), Packet.USER_EFFECT],
		"quest_effect": [build("quest_effect", ["You got a reward.", 2]), Packet.USER_EFFECT],
		"citizenship_effect": [
			build("citizenship_effect", [code("USER_EFFECT_CITIZENSHIP_GET"), 1, 30]),
			Packet.USER_EFFECT,
		],
		"key_map": [build("key_map", [settings]), Packet.KEY_MAP],
		"change_key_map": [build("change_key_map", [1, { 30: [4, 1001004], 31: [0, 0] }]), Packet.CHANGE_KEY_MAP],
		"select_key_preset": [build("select_key_preset", [2]), Packet.SELECT_KEY_PRESET],
		"key_preset": [build("key_preset", [2]), Packet.KEY_PRESET],
		"change_quick_slot_keys": [build("change_quick_slot_keys", [quick_keys]), Packet.CHANGE_QUICK_SLOT_KEYS],
		"set_pet_potion": [build("set_pet_potion", [1, 2000003]), Packet.SET_PET_POTION],
		"appearance_changed": [
			build("appearance_changed", [{ "skin": 2, "face": 20001, "hair": 30040 }]),
			Packet.APPEARANCE,
		],
		"profession": [build("profession", [92000000, 3, 120, true]), Packet.PROFESSION],
		"auto_screenshot": [build("auto_screenshot", [500]), Packet.AUTO_SCREENSHOT],
	}


## NPC talk and dialogs, shops, storage and quests.
static func get_npc_cases() -> Dictionary:
	var goods: Array = [
		{ "item_id": 2000000, "price": 50, "quantity": 1, "unit_price": 0.0, "max_per_slot": 100, "level_limit": 0 },
	]
	var contents: Dictionary = { "npc_id": 1012009, "slots": 4, "mesos": 1000, "items": { 2: [[2000000, 3]] } }
	return {
		"npc_talk": [build("npc_talk", [1012100, 100, 200]), Packet.NPC_TALK],
		"npc_dialog": [
			build("npc_dialog", [1012100, 0, "Hello there.", { "prev": false, "next": true }]),
			Packet.NPC_DIALOG,
		],
		"npc_dialog_reply": [build("npc_dialog_reply", [3, 12]), Packet.NPC_DIALOG_REPLY],
		"shop_open": [
			build("shop_open", [1011100, goods, [{ "item_id": 4000000, "count": 3, "price": 6 }], 1]),
			Packet.SHOP_OPEN,
		],
		"shop_buy": [build("shop_buy", [0, 2000000, 10]), Packet.SHOP_REQUEST],
		"shop_sell": [build("shop_sell", [4, 2, 4000000, 3]), Packet.SHOP_REQUEST],
		"shop_recharge": [build("shop_recharge", [5]), Packet.SHOP_REQUEST],
		"shop_buy_back": [build("shop_buy_back", [0]), Packet.SHOP_REQUEST],
		"shop_close": [build("shop_close", []), Packet.SHOP_REQUEST],
		"shop_result": [build("shop_result", [code("SHOP_UNDER_LEVEL"), 30]), Packet.SHOP_RESULT],
		"storage_result": [build("storage_result", [code("STORAGE_OPENED"), contents]), Packet.STORAGE_RESULT],
		"storage_get": [build("storage_get", [2, 0, 3]), Packet.STORAGE_REQUEST],
		"storage_put": [build("storage_put", [2, 1, 2000000, 3]), Packet.STORAGE_REQUEST],
		"storage_sort": [build("storage_sort", []), Packet.STORAGE_REQUEST],
		"storage_mesos": [build("storage_mesos", [-500]), Packet.STORAGE_REQUEST],
		"storage_close": [build("storage_close", []), Packet.STORAGE_REQUEST],
		"quest_action": [build("quest_action", [code("QUEST_COMPLETE"), 1021, 1012100, 3, 4, 2]), Packet.QUEST_ACTION],
		"quest_record": [build("quest_record", [1021, 1, "001"]), Packet.QUEST_RECORD],
		"quest_result": [build("quest_result", [code("QUEST_SUCCESS"), 1021, 1012100, 1022]), Packet.QUEST_RESULT],
		"quest_records": [
			build("quest_records", [{ 1021: "001" }, { 1000: 1700000000 }, { 510000: "town=1" }]),
			Packet.QUEST_RECORDS,
		],
		"quest_ex": [build("quest_ex", [510000, "town=1;exp=30"]), Packet.QUEST_EX],
	}


## Parties, chat, whispers, buddies, fame, trade, mini rooms, player shops, megaphones and mail.
static func get_social_cases() -> Dictionary:
	var lines := PackedStringArray(["first line", "second line"])
	var item_lines: Array[Dictionary] = [{ "text": "Tester : look", "item": { "item_id": 1302000, "data": { } } }]
	var mails: Array[Dictionary] = [{ "id": 1, "sender": "Maple Admin", "item_id": 2000000, "count": 5 }]
	return {
		"party_request": [
			build("party_request", [code("PARTY_INVITE_PLAYER"), { "name": "Other" }]),
			Packet.PARTY_REQUEST,
		],
		"party_reply": [build("party_reply", [2, code("INVITE_ACCEPTED")]), Packet.PARTY_REPLY],
		"party_data": [build("party_data", [{ "id": 1, "leader_id": 2, "members": [] }]), Packet.PARTY_DATA],
		"party_result": [
			build("party_result", [code("PARTY_RESULT_JOINED"), "Other", 2, true, Parties.LOOT_LEADER]),
			Packet.PARTY_RESULT,
		],
		"party_invite": [build("party_invite", [2, "Other", 30, 200]), Packet.PARTY_INVITE],
		"party_hp": [build("party_hp", [2, 300, 500]), Packet.PARTY_HP],
		"group_chat": [build("group_chat", [code("GROUP_PARTY"), [2, 3], "hi all"]), Packet.GROUP_CHAT],
		"group_chat_line": [build("group_chat_line", [code("GROUP_BUDDY"), 2, "Other", "hi"]), Packet.GROUP_CHAT_LINE],
		"whisper": [build("whisper", ["Other", "psst"]), Packet.WHISPER],
		"whisper_result": [build("whisper_result", ["Other", true, false]), Packet.WHISPER_RESULT],
		"whisper_in": [build("whisper_in", ["Other", 1, "Windia-2", false, "psst", true]), Packet.WHISPER_IN],
		"whisper_block": [build("whisper_block", ["Other"]), Packet.WHISPER_BLOCK],
		"find": [build("find", ["Other"]), Packet.FIND],
		"find_result": [build("find_result", ["Other", code("FIND_MAP"), 10001000, 0]), Packet.FIND_RESULT],
		"chat_line": [build("chat_line", ["a line", 3]), Packet.CHAT_LINE],
		"notice": [build("notice", ["Notice text"]), Packet.NOTICE],
		"notice_line": [build("notice_line", ["Everyone listen"]), Packet.NOTICE_LINE],
		"notice_ticker": [build("notice_ticker", ["Ticker"]), Packet.NOTICE_TICKER],
		"megaphone": [build("megaphone", [3, 5071000, "hello", true]), Packet.MEGAPHONE],
		"item_megaphone": [
			build("item_megaphone", [3, 5076000, lines, [{ "tab": 1, "slot": 2 }], false]),
			Packet.MEGAPHONE,
		],
		"megaphone_line": [build("megaphone_line", [1, "Tester : hello", 2, true]), Packet.MEGAPHONE_LINE],
		"item_megaphone_line": [build("item_megaphone_line", [false, item_lines, 2, false]), Packet.MEGAPHONE_LINE],
		"megaphone_sent": [build("megaphone_sent", []), Packet.MEGAPHONE_SENT],
		"buddy_request": [
			build("buddy_request", [code("BUDDY_ADD"), { "name": "Other", "group": "Friends" }]),
			Packet.BUDDY_REQUEST,
		],
		"buddy_list": [
			build(
				"buddy_list",
				[
					20,
					["Friends"],
					[{ "id": 2, "name": "Other", "group": "Friends", "channel": 1 }],
					false,
					[{ "name": "Rude", "memo": "" }],
				],
			),
			Packet.BUDDY_LIST,
		],
		"buddy_result": [build("buddy_result", [code("BUDDY_RESULT_SENT"), "Other"]), Packet.BUDDY_RESULT],
		"buddy_invite": [build("buddy_invite", [2, "Other"]), Packet.BUDDY_INVITE],
		"buddy_login": [build("buddy_login", ["Other"]), Packet.BUDDY_LOGIN],
		"buddy_location": [
			build("buddy_location", [2, code("FIND_OTHER_CHANNEL"), 0, "Windia-3"]),
			Packet.BUDDY_LOCATION,
		],
		"character_info_request": [build("character_info_request", [2, true]), Packet.CHARACTER_INFO_REQUEST],
		"character_info": [
			build(
				"character_info",
				[
					2,
					"Other",
					30,
					200,
					12,
					[["", 2000]],
					[[1302000, 1, { "PAD": 17 }]],
					"town=1",
					true,
					{ "item_id": 5000000, "name": "Kitty" },
				],
			),
			Packet.CHARACTER_INFO,
		],
		"fame": [build("fame", [2, true]), Packet.FAME],
		"fame_result": [build("fame_result", [code("FAME_RESULT_GIVEN"), "Other", false, 11, 2]), Packet.FAME_RESULT],
		"maple_chat": [build("maple_chat", [code("MAPLE_CHAT_INVITE"), { "name": "Other" }]), Packet.MAPLE_CHAT],
		"maple_chat_event": [
			build("maple_chat_event", [4, code("MAPLE_CHAT_EVENT_LINE"), { "name": "Other", "text": "yo" }]),
			Packet.MAPLE_CHAT_EVENT,
		],
		"trade": [build("trade", [code("TRADE_PUT_MESOS"), { "amount": 1000 }]), Packet.TRADE],
		"trade_restriction": [build("trade_restriction", [1795000000]), Packet.TRADE_RESTRICTION],
		"trade_event": [
			build("trade_event", [code("TRADE_EVENT_RESULT"), { "result": code("TRADE_RESULT_FAILED") }]),
			Packet.TRADE_EVENT,
		],
		"mini_room": [build("mini_room", [code("MINI_ROOM_FLIP"), { "index": 3 }]), Packet.MINI_ROOM],
		"mini_room_event": [
			build("mini_room_event", [code("MINI_ROOM_EVENT_STONE"), { "x": 7, "y": 7, "color": 1 }]),
			Packet.MINI_ROOM_EVENT,
		],
		"mini_room_balloon": [
			build("mini_room_balloon", [2, { "kind": code("MINI_ROOM_OMOK"), "title": "Omok!" }]),
			Packet.MINI_ROOM_BALLOON,
		],
		"player_shop": [
			build("player_shop", [code("PLAYER_SHOP_BUY"), { "index": 0, "bundles": 2 }]),
			Packet.PLAYER_SHOP,
		],
		"player_shop_event": [
			build("player_shop_event", [code("PLAYER_SHOP_EVENT_STATE"), { "state": 1 }]),
			Packet.PLAYER_SHOP_EVENT,
		],
		"mail": [build("mail", [1, code("MAIL_CLAIM")]), Packet.MAIL],
		"mail_list": [build("mail_list", [mails, true]), Packet.MAIL_LIST],
		"mail_result": [build("mail_result", [code("MAIL_RESULT_ITEM"), 1, mails[0]]), Packet.MAIL_RESULT],
		"report": [
			build("report", [3, "Rude", "spamming", [{ "sender": "Rude", "text": "buy", "kind": 0 }]]),
			Packet.REPORT,
		],
		"report_result": [build("report_result", [code("REPORT_SUCCESS"), 5, 1]), Packet.REPORT_RESULT],
		"report_state": [build("report_state", [5, 1, true]), Packet.REPORT_STATE],
	}


## Crafting, the Cash Shop, pets, housing, the Beauty Album, dev tools and commands.
static func get_systems_cases() -> Dictionary:
	var book: Dictionary = { 0: { "open": true, "slots": { 0: 30030 } } }
	return {
		"craft": [build("craft", [1, { "profession": 92000000, "key": "a", "count": -1 }]), Packet.CRAFT],
		"craft_result": [build("craft_result", [1, 0, { "item_id": 4011000, "item_count": 1 }]), Packet.CRAFT_RESULT],
		"cash_shop": [build("cash_shop", [2, { "sn": 10000001 }]), Packet.CASH_SHOP],
		"cash_shop_event": [build("cash_shop_event", [3, { "points": 500 }]), Packet.CASH_SHOP_EVENT],
		"pet": [build("pet", [1, { "slot": 2 }]), Packet.PET],
		"pet_event": [build("pet_event", [4, { "character_id": 1, "level": 3 }]), Packet.PET_EVENT],
		"housing": [build("housing", [0, { "account_id": 3 }]), Packet.HOUSING],
		"housing_event": [build("housing_event", [1, { "result": 0 }]), Packet.HOUSING_EVENT],
		"beauty_album": [build("beauty_album", [1, 0, 2]), Packet.BEAUTY_ALBUM],
		"beauty_album_state": [build("beauty_album_state", [1, 0, 0, book]), Packet.BEAUTY_ALBUM_STATE],
		"dev": [build("dev", [code("DEV_WARP"), { "map_id": 10001000 }]), Packet.DEV],
		"dev_state": [build("dev_state", [true, { "god_mode": false }]), Packet.DEV_STATE],
		"dev_hold": [build("dev_hold", [1.5, -2.0, 30.25, 0.0, true]), Packet.DEV_HOLD],
		"dev_players": [build("dev_players", [{ 10001000: [["Hero", 120, -35]] }]), Packet.DEV_PLAYERS],
		"command": [build("command", ["/help"]), Packet.COMMAND],
	}
