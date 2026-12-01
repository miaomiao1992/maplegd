## KeyRouter.is_key_bound (d92f517): whether the active preset binds a key's
## physical key to anything. Assigning settings rewrites the movement actions
## in the InputMap, so the test puts them back.
extends "res://test/fixtures/cw_test.gd"

var _saved_events: Dictionary[StringName, Array] = { }


func before_each() -> void:
	_saved_events.clear()
	for action: StringName in KeyRouter.ACTIONS.values():
		if InputMap.has_action(action):
			_saved_events[action] = InputMap.action_get_events(action)


func after_each() -> void:
	for action: StringName in _saved_events:
		InputMap.action_erase_events(action)
		for event: InputEvent in _saved_events[action]:
			InputMap.action_add_event(action, event)


func make_router() -> KeyRouter:
	var router: KeyRouter = autofree(KeyRouter.new())
	router.settings = KeySettingsData.classic()
	return router


func test_bound_and_unbound_keys() -> void:
	var router: KeyRouter = make_router()
	var key_map: KeyMapData = router.key_map
	var bound: int = -1
	var unbound: int = -1
	for scan: int in ScanCodes.KEYS:
		var none: bool = int(key_map.get_binding(scan)[0]) == KeyMapData.Type.NONE
		if none and unbound < 0:
			unbound = scan
		elif not none and bound < 0:
			bound = scan
	assert_true(router.is_key_bound(ScanCodes.to_event(bound)), "scan %d" % bound)
	assert_false(router.is_key_bound(ScanCodes.to_event(unbound)), "scan %d" % unbound)
	# Classic binds Alt to Jump; a key the scan table doesn't know is never bound.
	assert_true(router.is_key_bound(ScanCodes.to_event(56)))
	var unknown := InputEventKey.new()
	unknown.physical_keycode = KEY_F35
	assert_false(router.is_key_bound(unknown))


func test_no_settings_binds_nothing() -> void:
	var router: KeyRouter = autofree(KeyRouter.new())
	assert_false(router.is_key_bound(ScanCodes.to_event(56)))
