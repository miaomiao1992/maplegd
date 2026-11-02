## Confirm over an NPC clicks it (the world-object cursor), so it talks to it (the user, live 2026-11-02).
extends "res://test/fixtures/cw_test.gd"


func _make(state: int) -> ControllerInput:
	var controller: ControllerInput = add_child_autofree(ControllerInput.new())
	controller.is_over_window = func() -> bool:
		return false
	controller.is_holding_item = func() -> bool:
		return false
	controller.has_dialog = func() -> bool:
		return false
	controller.get_cursor_state = func() -> int:
		return state
	return controller


func test_confirm_over_an_npc_clicks() -> void:
	var controller: ControllerInput = _make(GameCursor.WORLD_OBJECT)
	var before: int = controller._last_click_ms
	controller.call(&"_run", [KeyMapData.Type.MENU, KeyMapData.MENU_CONFIRM])
	assert_ne(controller._last_click_ms, before, "a click")


func test_confirm_over_nothing_does_not_click() -> void:
	var controller: ControllerInput = _make(GameCursor.NORMAL)
	var before: int = controller._last_click_ms
	controller.call(&"_run", [KeyMapData.Type.MENU, KeyMapData.MENU_CONFIRM])
	assert_eq(controller._last_click_ms, before, "no click")
