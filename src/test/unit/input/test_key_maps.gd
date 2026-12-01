## Key bindings: the three default key sets and quick slots (pinned whole),
## the controller map, aliases of the right-hand modifier keys, settings
## copies and their plain-data round trip, and the scan code <-> Godot key
## table.
extends "res://test/fixtures/cw_test.gd"


func test_default_sets_are_pinned() -> void:
	for default_set: int in KeyMapData.DEFAULT_SETS.size():
		var key_map: KeyMapData = KeyMapData.make_default(default_set)
		assert_snapshot("input/default_set_%d" % default_set, key_map.bindings)
		assert_snapshot(
			"input/default_quick_slots_%d" % default_set,
			KeyMapData.get_default_quick_slots(default_set),
		)


func test_classic_basic_actions() -> void:
	var key_map: KeyMapData = KeyMapData.make_default(KeySettingsData.DefaultSet.CLASSIC)
	assert_eq(key_map.find(KeyMapData.Type.ACTION, KeyMapData.ACTION_JUMP), [56, 90] as Array[int])
	assert_eq(
		key_map.find(KeyMapData.Type.ACTION, KeyMapData.ACTION_ATTACK),
		[29, 89] as Array[int],
	)
	assert_eq(key_map.get_binding(ScanCodes.RIGHT_ALT), key_map.get_binding(56), "alias")
	assert_eq(key_map.get_binding(ScanCodes.RIGHT_CTRL), key_map.get_binding(29))
	assert_eq(key_map.get_binding(ScanCodes.RIGHT_SHIFT), key_map.get_binding(42))


func test_unbound_key_is_none() -> void:
	var key_map := KeyMapData.new()
	assert_eq(key_map.get_binding(30), [KeyMapData.Type.NONE, 0])
	assert_eq(key_map.find(KeyMapData.Type.ACTION, KeyMapData.ACTION_JUMP), [] as Array[int])


func test_default_sets_bind_the_same_keys_and_quick_slots_count() -> void:
	for default_set: int in KeyMapData.DEFAULT_SETS.size():
		assert_eq(KeyMapData.get_default_quick_slots(default_set).size(), 32)
	var classic: KeyMapData = KeyMapData.make_default(KeySettingsData.DefaultSet.CLASSIC)
	assert_eq(classic.bindings.size(), KeyMapData.CLASSIC.size())


func test_make_default_copies_the_table() -> void:
	var key_map: KeyMapData = KeyMapData.make_default(KeySettingsData.DefaultSet.CLASSIC)
	var scan: int = key_map.bindings.keys()[0]
	key_map.bindings[scan][1] = -1
	assert_ne(int(KeyMapData.CLASSIC[scan][1]), -1, "the constant stays")
	var copy: KeyMapData = key_map.copy()
	copy.bindings[scan][1] = -2
	assert_eq(int(key_map.bindings[scan][1]), -1, "copy is deep")


func test_pad_codes_by_layer() -> void:
	assert_eq(KeyMapData.get_pad_code(KeyMapData.Pad.A, 0), 0)
	assert_eq(KeyMapData.get_pad_code(KeyMapData.Pad.A, KeyMapData.PAD_LT_LAYER), 24)
	assert_eq(KeyMapData.get_pad_code(KeyMapData.Pad.RIGHT, KeyMapData.PAD_RT_LAYER), 39)
	assert_eq(KeyMapData.get_pad_code(KeyMapData.Pad.LB, KeyMapData.PAD_LT_LAYER), 4, "not layered")
	assert_eq(KeyMapData.get_pad_code(KeyMapData.Pad.MENU, KeyMapData.PAD_RT_LAYER), 10)
	var pad: KeyMapData = KeyMapData.make_pad_default()
	assert_eq(pad.get_binding(0), [KeyMapData.Type.ACTION, KeyMapData.ACTION_JUMP])
	assert_eq(pad.bindings.size(), KeyMapData.PAD_DEFAULT.size())


func test_classic_settings_have_three_classic_presets() -> void:
	var settings: KeySettingsData = KeySettingsData.classic()
	assert_eq(settings.presets.size(), KeySettingsData.PRESETS)
	for preset: KeyMapData in settings.presets:
		assert_eq(preset.bindings, KeyMapData.make_default(0).bindings)
	assert_eq(settings.active, 0)
	assert_eq(settings.quick_slot_keys, KeyMapData.get_default_quick_slots(0))
	assert_eq(settings.pet_potions, [0, 0] as Array[int])
	assert_eq(settings.get_active(), settings.presets[0])
	settings.active = 9
	assert_eq(settings.get_active(), settings.presets[2], "clamped")


func test_settings_round_trip_through_data() -> void:
	var settings: KeySettingsData = KeySettingsData.classic()
	settings.active = 2
	settings.presets[1].bindings[30] = [KeyMapData.Type.SKILL, 2301003]
	settings.pet_potions = [2000000, 2000003] as Array[int]
	settings.controller.bindings[0] = [KeyMapData.Type.MENU, KeyMapData.MENU_ITEM]
	var data: Dictionary = settings.to_data()
	var copy: KeySettingsData = KeySettingsData.from_data(MessageCodec.round_trip(data))
	assert_eq(copy.to_data(), data)
	assert_eq(copy.presets[1].get_binding(30), [KeyMapData.Type.SKILL, 2301003])
	assert_eq(copy.active, 2)


func test_from_data_defaults() -> void:
	var settings: KeySettingsData = KeySettingsData.from_data({ })
	assert_eq(settings.presets.size(), 0)
	assert_eq(settings.pet_potions, [0, 0] as Array[int])
	assert_eq(settings.controller.bindings, KeyMapData.make_pad_default().bindings)
	settings = KeySettingsData.from_data({ "pet_potions": [1] })
	assert_eq(settings.pet_potions, [0, 0] as Array[int], "malformed potions reset")


func test_settings_copy_is_deep() -> void:
	var settings: KeySettingsData = KeySettingsData.classic()
	var copy: KeySettingsData = settings.copy()
	copy.presets[0].bindings[30] = [KeyMapData.Type.ITEM, 2000000]
	copy.quick_slot_keys[0] = 99
	copy.pet_potions[0] = 5
	copy.controller.bindings[0] = [KeyMapData.Type.NONE, 0]
	assert_ne(settings.presets[0].get_binding(30), [KeyMapData.Type.ITEM, 2000000])
	assert_ne(settings.quick_slot_keys[0], 99)
	assert_eq(settings.pet_potions[0], 0)
	assert_eq(settings.controller.get_binding(0), [KeyMapData.Type.ACTION, KeyMapData.ACTION_JUMP])


func test_scan_codes_round_trip_to_events() -> void:
	for scan: int in ScanCodes.KEYS:
		var event: InputEventKey = ScanCodes.to_event(scan)
		assert_eq(ScanCodes.from_event(event), scan, "scan %d" % scan)
	assert_null(ScanCodes.to_event(55))


func test_modifier_sides_differ_by_location() -> void:
	var left := InputEventKey.new()
	left.physical_keycode = KEY_CTRL
	left.location = KEY_LOCATION_LEFT
	var right := InputEventKey.new()
	right.physical_keycode = KEY_CTRL
	right.location = KEY_LOCATION_RIGHT
	assert_eq(ScanCodes.from_event(left), 29)
	assert_eq(ScanCodes.from_event(right), ScanCodes.RIGHT_CTRL)
	var unbound := InputEventKey.new()
	unbound.physical_keycode = KEY_F13
	assert_eq(ScanCodes.from_event(unbound), -1)
