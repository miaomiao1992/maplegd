## Every [Packet] builder (packet_cases.gd): its op, that the message survives the network trip
## ([MessageCodec]) unchanged and without objects, and a snapshot of each group's messages. Also
## the op constants' uniqueness and the rules a few builders add on top of their arguments.
extends "res://test/fixtures/cw_test.gd"

const Cases: GDScript = preload("res://test/unit/net/packet_cases.gd")
## The ops with CW opcodes (recv and send); the clone's own ops are CLONE_OP_BASE + n.
const CW_OP_NAMES: Array[String] = [
	"STAT_CHANGED",
	"MESSAGE",
	"MOB_ENTER_FIELD",
	"MOB_LEAVE_FIELD",
	"MOB_CHANGE_CONTROLLER",
	"MOB_CTRL_ACK",
	"MOB_HP_INDICATOR",
	"USER_CHAT",
	"DROP_ENTER_FIELD",
	"DROP_LEAVE_FIELD",
	"MOB_MOVE",
	"MELEE_ATTACK",
	"SHOOT_ATTACK",
	"MAGIC_ATTACK",
	"CHAT",
	"TRANSFER_FIELD",
	"HP_REGEN",
	"MP_REGEN",
	"USER_HIT",
]


## Every case of every group: case name -> [message, op] (character_list's clock removed).
func get_all_cases() -> Dictionary:
	var all: Dictionary = { }
	var groups: Dictionary[String, Dictionary] = Cases.get_groups()
	for group: String in groups:
		all.merge(groups[group])
	return all


## Every public static function of Packet and of the feature classes under res://net/packets/ is
## a builder with a case, no case names a builder no class has, and no builder name is in two
## classes (cases call builders by name).
func test_every_builder_is_listed() -> void:
	var listed: Dictionary = { }
	for case_name: String in get_all_cases():
		listed[Cases.get_builder_name(case_name)] = true
	var builders: Dictionary = { }
	var twice: Array[String] = []
	for script: GDScript in Cases.builder_scripts():
		for builder: String in Cases.builders_of(script):
			if builders.has(builder):
				twice.append("%s (%s, %s)" % [builder, builders[builder], script.resource_path])
			builders[builder] = script.resource_path
	var missing: Array = builders.keys().filter(
		func(builder: String) -> bool:
			return not listed.has(builder),
	)
	var stale: Array = listed.keys().filter(
		func(builder: String) -> bool:
			return not builders.has(builder),
	)
	assert_eq(missing, [], "builders missing from packet_cases.gd")
	assert_eq(stale, [], "packet_cases.gd lists builders no packet class has")
	assert_eq(twice, [] as Array[String], "builder names in two classes")
	assert_gt(builders.size(), 200, "the builders were found")


func test_each_builder_sets_its_op() -> void:
	var cases: Dictionary = get_all_cases()
	for case_name: String in cases:
		var message: Dictionary = cases[case_name][0]
		assert_eq(message.get("op"), cases[case_name][1], "op of %s" % case_name)


func test_messages_survive_the_network_trip() -> void:
	var cases: Dictionary = get_all_cases()
	for case_name: String in cases:
		var message: Dictionary = cases[case_name][0]
		var bytes: PackedByteArray = MessageCodec.encode(message)
		assert_eq(MessageCodec.decode(bytes), message, "decoded %s" % case_name)
		assert_eq(MessageCodec.round_trip(message), message, "round trip of %s" % case_name)


func test_messages_carry_no_objects() -> void:
	var cases: Dictionary = get_all_cases()
	for case_name: String in cases:
		var message: Dictionary = cases[case_name][0]
		assert_eq(MessageCodec.find_untransferable(message), "", "objects in %s" % case_name)


func test_login_messages_snapshot() -> void:
	var cases: Dictionary = Cases.get_login_cases()
	# The list carries the server's wall clock: pinned by its own test.
	(cases["character_list"][0] as Dictionary).erase("server_time")
	assert_snapshot("net/packets_login", cases)


func test_field_messages_snapshot() -> void:
	assert_snapshot("net/packets_field", Cases.get_field_cases())


func test_character_messages_snapshot() -> void:
	assert_snapshot("net/packets_character", Cases.get_character_cases())


func test_npc_messages_snapshot() -> void:
	assert_snapshot("net/packets_npc", Cases.get_npc_cases())


func test_social_messages_snapshot() -> void:
	assert_snapshot("net/packets_social", Cases.get_social_cases())


func test_systems_messages_snapshot() -> void:
	assert_snapshot("net/packets_systems", Cases.get_systems_cases())


## The clone's own ops (CLONE_OP_BASE + n) each have their own number, apart from CW's opcodes.
func test_op_constants_are_unique() -> void:
	var constants: Dictionary = Cases.packet_script().get_script_constant_map()
	var by_value: Dictionary = { }
	for constant_name: String in constants:
		var value: Variant = constants[constant_name]
		if constant_name == "CLONE_OP_BASE" or not value is int:
			continue
		if int(value) > Packet.CLONE_OP_BASE or constant_name in CW_OP_NAMES:
			var names: Array = by_value.get_or_add(int(value), [])
			names.append(constant_name)
	var shared: Array = by_value.values().filter(
		func(names: Array) -> bool:
			return names.size() > 1,
	)
	assert_eq(shared, [], "ops sharing a number")
	for op_name: String in CW_OP_NAMES:
		assert_lt(int(constants[op_name]), Packet.CLONE_OP_BASE, "%s is a CW opcode" % op_name)


## Every op a builder sends is one of Packet's named op constants.
func test_builder_ops_are_named_constants() -> void:
	var constants: Dictionary = Cases.packet_script().get_script_constant_map()
	var cases: Dictionary = get_all_cases()
	for case_name: String in cases:
		var op: int = int(cases[case_name][1])
		var named: bool = constants.keys().any(
			func(constant_name: String) -> bool:
				return (
					(constant_name in CW_OP_NAMES or op > Packet.CLONE_OP_BASE)
					and constants[constant_name] is int and int(constants[constant_name]) == op
				),
		)
		assert_true(named, "op of %s is a named op" % case_name)


func test_cw_opcodes_keep_their_numbers() -> void:
	assert_eq(Packet.CLONE_OP_BASE, 100000)
	assert_eq(Packet.STAT_CHANGED, 126)
	assert_eq(Packet.MESSAGE, 139)
	assert_eq(Packet.USER_CHAT, 556)
	assert_eq(Packet.MOB_ENTER_FIELD, 966)
	assert_eq(Packet.MOB_LEAVE_FIELD, 977)
	assert_eq(Packet.MOB_CHANGE_CONTROLLER, 978)
	assert_eq(Packet.MOB_CTRL_ACK, 996)
	assert_eq(Packet.MOB_HP_INDICATOR, 1008)
	assert_eq(Packet.DROP_ENTER_FIELD, 1134)
	assert_eq(Packet.DROP_LEAVE_FIELD, 1135)
	assert_eq(Packet.TRANSFER_FIELD, 209)
	assert_eq(Packet.MELEE_ATTACK, 223)
	assert_eq(Packet.SHOOT_ATTACK, 224)
	assert_eq(Packet.MAGIC_ATTACK, 225)
	assert_eq(Packet.USER_HIT, 229)
	assert_eq(Packet.CHAT, 231)
	assert_eq(Packet.HP_REGEN, 749)
	assert_eq(Packet.MP_REGEN, 750)
	assert_eq(Packet.MOB_MOVE, 763)


## Map chat always asks for the log line and the balloon (social_chat.md).
func test_chat_sends_log_and_balloon_flags() -> void:
	assert_eq(ChatPackets.chat("x")["flags"], ChatPackets.LOG | ChatPackets.BALLOON)
	assert_eq(ChatPackets.LOG | ChatPackets.BALLOON, 3)


## field.md "Portals and map transfer" 3-4 / "Death and revive" 2: target -1 by portal, 0 revives.
func test_transfer_targets_portal_or_revive() -> void:
	var by_portal: Dictionary = TransferPackets.transfer_field("east00", 1, 2)
	assert_eq(by_portal["target"], -1)
	assert_eq(by_portal["portal_name"], "east00")
	var revive: Dictionary = TransferPackets.revive_in_town()
	assert_eq(revive["target"], 0)
	assert_eq(revive["portal_name"], "")
	assert_false(revive.has("x"), "revive carries no position")


## field.md "Ships and instanced maps" 3: (12, 6) arrive, (8, 2) leave.
func test_ship_move_targets() -> void:
	assert_eq([ShipPackets.ship_move(true)["target"], ShipPackets.ship_move(true)["value"]], [12, 6])
	assert_eq([ShipPackets.ship_move(false)["target"], ShipPackets.ship_move(false)["value"]], [8, 2])
	assert_eq(ShipPackets.ship_state(1)["value"], 0)


func test_user_attack_relays_the_attack_op_as_type() -> void:
	var attack: Dictionary = CombatPackets.attack(
		Packet.SHOOT_ATTACK,
		3101005,
		2,
		[{ "id": 1 }],
		[3, 2060000, 1],
	)
	var relayed: Dictionary = UserPackets.user_attack(9, attack)
	assert_eq(relayed["op"], Packet.USER_ATTACK)
	assert_eq(relayed["type"], Packet.SHOOT_ATTACK)
	assert_eq(relayed["character_id"], 9)
	assert_eq(relayed["bullet"], [3, 2060000, 1])
	assert_eq(attack["op"], Packet.SHOOT_ATTACK, "the attack itself is untouched")
	assert_false(attack.has("character_id"))


func test_user_hurt_defaults_from_a_bare_hit() -> void:
	var hurt: Dictionary = UserPackets.user_hurt(4, { })
	assert_eq(hurt["damage"], 0)
	assert_eq(hurt["result"], CombatPackets.HIT_RESULT_HIT)
	assert_eq(hurt["mob_id"], 0)
	assert_eq(hurt["attack"], -1)
	assert_false(hurt.has("reflect"), "reflect stays with the hitter")


func test_merging_builders_keep_op_and_copy_input() -> void:
	var choice: Dictionary = { "name": "A", "op": 5 }
	var created: Dictionary = LoginPackets.create_character(choice)
	assert_eq(created["op"], Packet.CREATE_CHARACTER)
	assert_eq(choice["op"], 5, "the choice is copied")
	var info: Dictionary = { "character_id": 1 }
	UserPackets.user_enter(info)
	assert_false(info.has("op"))
	var contents: Dictionary = { "mesos": 10 }
	var stored: Dictionary = StoragePackets.storage_result(StoragePackets.GOT, contents)
	assert_eq(stored, { "op": Packet.STORAGE_RESULT, "code": StoragePackets.GOT, "mesos": 10 })
	# The extra fields win over the builder's own on a clash (Dictionary.merge without overwrite).
	assert_eq(DevPackets.dev("warp", { "op": 1 })["op"], Packet.DEV)


func test_quest_records_are_copies() -> void:
	var started: Dictionary = { 1: "0" }
	var message: Dictionary = QuestPackets.quest_records(started, { })
	started[2] = "1"
	assert_eq(message["started"], { 1: "0" })
	assert_eq(message["ex"], { })


func test_item_megaphone_text_is_its_first_line() -> void:
	var message: Dictionary = ChatPackets.item_megaphone(
		1,
		5076000,
		PackedStringArray(["a", "b"]),
		[],
		true,
	)
	assert_eq(message["text"], "a")
	assert_eq(message["lines"], ["a", "b"])
	assert_eq(ChatPackets.item_megaphone(1, 5076000, PackedStringArray(), [], true)["text"], "")
	assert_eq(ChatPackets.item_megaphone_line(true, [], 0, false)["kind"], Megaphones.KIND_ITEM)


func test_channel_changed_unpacks_the_position() -> void:
	var message: Dictionary = ChannelPackets.channel_changed(2, 100, "sp", Vector2i(-3, 7))
	assert_eq([message["x"], message["y"]], [-3, 7])
	assert_false(message.has("chase"))


func test_character_list_stamps_the_server_clock() -> void:
	var message: Dictionary = LoginPackets.character_list(0, [], 0, 3)
	assert_typeof(message["server_time"], TYPE_INT)
	assert_gt(int(message["server_time"]), 1600000000, "unix seconds")


func test_key_map_sends_plain_settings() -> void:
	var message: Dictionary = KeyMapPackets.key_map(KeySettingsData.classic())
	var settings: Dictionary = message["settings"]
	assert_eq(
		settings.keys(),
		["presets", "active", "quick_slot_keys", "pet_potions", "controller"],
	)
	assert_eq((settings["presets"] as Array).size(), KeySettingsData.PRESETS)
	assert_eq((settings["quick_slot_keys"] as Array).size(), 32)
