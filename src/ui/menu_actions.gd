## The HUD's menu functions (decomp/spec/ui-windows.md 28): the key router's menu keys, the status bar's buttons and
## its Menu / Shortcut entries (one table maps those to the same functions), Picture Mode, the Mute key, the
## screenshot key's shots and the game controller.
class_name MenuActions
extends RefCounted

## The chat-target keys' targets: All, Party, Buddy ([ChatInput] targets).
const CHAT_TARGETS: Dictionary[int, int] = {
	KeyMapData.MENU_CHAT_ALL: 0,
	KeyMapData.MENU_CHAT_PARTY: 3,
	KeyMapData.MENU_CHAT_BUDDY: 1,
}

## SP 4917 and 4918, shown one after another as screen messages when Picture Mode starts.
const PICTURE_MODE_RULES: String = (
	"No using quickslot items. Using certain hotkeys or skills may exit the picture mode."
)
const PICTURE_MODE_END: String = (
	"You can either press the picture mode hotkey again or the Esc button to end picture mode."
)

## SP 5325: the master mute was turned off while every channel's stays on.
const ALL_MUTED: String = "All sounds are muted."
const MUTE_CHANNELS: Array[String] = ["mute_bgm", "mute_se", "mute_mob", "mute_skill"]

## The Options window's D-Pad Slots rows.
const DPAD_STANDARD: int = 1
const DPAD_CROSS: int = 2

## Menu / Shortcut entries with no key function of their own.
const GAME_OPTIONS: int = -1
const LOGOUT: int = -2
const QUIT: int = -3
const REPORT: int = -4
## Shortcut's Character Info entry (v2.0.0; ui-windows.md 71): it has no key function.
const CHARACTER_INFO: int = -5
## The status bar's buttons and the Menu / Shortcut submenus' entries ("menu/entry"), as menu functions.
const BUTTON_MENUS: Dictionary[String, int] = {
	"Inven": KeyMapData.MENU_ITEM,
	"Mailbox": KeyMapData.MENU_MAILBOX,
	"Equip": KeyMapData.MENU_EQUIP,
	"Stat": KeyMapData.MENU_ABILITY,
	"Skill": KeyMapData.MENU_SKILL,
	# The bar's Key button and Menu → Key Bindings open it like the Key Config function (ui.md 36).
	"Key": KeyMapData.MENU_SET_KEY,
	# In controller mode the Key button is the red controller one (a live screenshot, 2026-10-25).
	"Controller": KeyMapData.MENU_SET_KEY,
}
const ENTRY_MENUS: Dictionary[String, int] = {
	"shortcut/CharacterInfo": CHARACTER_INFO,
	"shortcut/Item": KeyMapData.MENU_ITEM,
	"shortcut/Equip": KeyMapData.MENU_EQUIP,
	"shortcut/Stat": KeyMapData.MENU_ABILITY,
	"shortcut/Skill": KeyMapData.MENU_SKILL,
	"shortcut/Comm": KeyMapData.MENU_BUDDY,
	"shortcut/Party": KeyMapData.MENU_PARTY,
	"shortcut/Quest": KeyMapData.MENU_QUEST,
	"shortcut/Messenger": KeyMapData.MENU_MAPLE_CHAT,
	"shortcut/Mailbox": KeyMapData.MENU_MAILBOX,
	"shortcut/Crafting": KeyMapData.MENU_CRAFTING,
	"menu/Channel": KeyMapData.MENU_CHANNEL,
	"menu/KeyBindings": KeyMapData.MENU_SET_KEY,
	"menu/GameOpt": GAME_OPTIONS,
	"menu/Logout": LOGOUT,
	"menu/Quit": QUIT,
	"menu/Claim": REPORT,
}

## Picture Mode (key function 48): all UI and the cursor hidden, only the field shows (ui-windows.md "Menu
## functions in detail").
var picture_mode: bool = false
## What Picture Mode hid (shown again when it ends).
var _picture_hidden: Array[CanvasItem] = []
## The HUD whose windows and signals the functions use.
var _hud: Hud


func _init(hud: Hud) -> void:
	_hud = hud


## Runs the bar's buttons and the submenus' entries through the menu functions.
func connect_status_bar(bar: StatusBar) -> void:
	bar.button_clicked.connect(
		func(button_name: String) -> void:
			if button_name in BUTTON_MENUS:
				run_menu_function(BUTTON_MENUS[button_name]),
	)
	bar.submenu.entry_chosen.connect(
		func(menu: String, entry: String) -> void:
			var key: String = menu + "/" + entry
			if key in ENTRY_MENUS:
				run_menu_function(ENTRY_MENUS[key]),
	)


## Adds the screenshot key's shots to the HUD (a refused shot says why in the chat log).
func add_screenshots() -> void:
	_hud.screenshots.name = "Screenshots"
	_hud.screenshots.refused.connect(
		func(text: String) -> void:
			_hud.chat_log.add_line(text, ChatType.SYSTEM),
	)
	_hud.add_child(_hud.screenshots)


## The controller (ui.md "Controller"): its buttons run through the key router; Confirm clicks over a window or
## with an item held, else confirms the open dialog; Cancel right-clicks a filled item slot; LB / RB cycle the top
## window's tabs.
func add_controller() -> void:
	_hud.controller.name = "Controller"
	_hud.controller.key_router = _hud.key_router
	# A modal's full-screen blocker isn't a window: over it, Confirm confirms the dialog (audit P56-11).
	_hud.controller.is_over_window = func() -> bool:
		var hovered: Control = _hud.get_viewport().gui_get_hovered_control()
		return hovered != null and not _hud.dialogs.is_blocker(hovered)
	_hud.controller.is_holding_item = func() -> bool:
		return (
			KeyDrag.is_carrying() or (_hud.item_window != null and not _hud.item_window.get_held().is_empty())
			or (_hud.equipment_window != null and not _hud.equipment_window.get_held().is_empty())
		)
	_hud.controller.is_over_filled_slot = func() -> bool:
		var hovered: Control = _hud.get_viewport().gui_get_hovered_control()
		return (
			hovered != null and hovered.has_method(&"get_cursor_state")
			and int(hovered.call(&"get_cursor_state", hovered.get_local_mouse_position())) == GameCursor.ITEM_SLOT
		)
	_hud.controller.has_dialog = func() -> bool:
		return _hud.dialogs.is_modal_open() or _hud.dialogs.is_npc_dialog_open()
	_hud.controller.get_cursor_state = func() -> int:
		var scaler: ScreenScalerNode = ScreenScalerNode.of(_hud)
		var cursor: GameCursor = scaler.cursor if scaler != null else null
		return cursor.state if cursor != null else GameCursor.NORMAL
	# The top window's tabs: a modal's dialog first (the Options window opens as one; audit P56-11), else the Esc
	# stack's.
	_hud.controller.cycle_tab = func(step: int) -> bool:
		var top: Node = _hud.dialogs.get_top_dialog()
		if top == null:
			top = _hud.escape_stack.get_top()
		if top == null or not top.has_method(&"cycle_tab"):
			return false
		top.call(&"cycle_tab", step)
		return true
	_hud.add_child(_hud.controller)
	_hud.controller.mode_changed.connect(
		func(_on: bool) -> void:
			show_pad_style(),
	)
	_hud.controller.layer_changed.connect(
		func(_layer: int) -> void:
			show_pad_style(),
	)
	# CW re-checks every update; a pad plugged in or out changes "Always Cross-Style" at once (audit OPT-10).
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	GameOptions.get_options().applied.connect(show_pad_style)


## The quick slot's style (ui.md "Controller" 6): cross with a pad active (connected, Enable Controller Support on)
## and D-Pad Slots Always Cross-Style, or D-Pad Slots not Always Standard in controller mode; the trigger layer's
## bindings in it.
func show_pad_style() -> void:
	if _hud.quick_slot == null:
		return
	var slots: int = GameOptions.get_options().get_value(GameOptions.DPAD_SLOTS)
	var active: bool = GameOptions.get_options().is_on(GameOptions.CONTROLLER) and _hud.controller.is_pad_connected()
	var cross: bool = active and (slots == DPAD_CROSS or (slots != DPAD_STANDARD and _hud.controller.controller_mode))
	_hud.quick_slot.show_pad(cross, _hud.controller.layer, _hud.controller.get_trigger_names())
	_show_key_button(active and _hud.controller.controller_mode)


## The bar's Key button, or in controller mode the red controller button in its place (a live screenshot,
## 2026-10-25).
func _show_key_button(pad: bool) -> void:
	if _hud.status_bar == null:
		return
	var key: CanvasItem = _hud.status_bar.get_piece("button:Key") as CanvasItem
	var controller: CanvasItem = _hud.status_bar.get_piece("button:Controller") as CanvasItem
	if key == null or controller == null:
		return
	key.visible = not pad
	controller.visible = pad


## A menu function's key was pressed (decomp/spec/ui-windows.md 28): the windows and submenus the clone has.
func run_menu_function(id: int) -> void:
	if picture_mode:
		# During Picture Mode only its own key, the Menu / Shortcut popups (they end it), Mute and screenshots act
		# (M: CW's handler is virtualized).
		if id not in [
			KeyMapData.MENU_PICTURE_MODE,
			KeyMapData.MENU_MENU,
			KeyMapData.MENU_SHORTCUT,
			KeyMapData.MENU_MUTE,
			KeyMapData.MENU_SCREENSHOT,
		]:
			return
		if id != KeyMapData.MENU_MUTE and id != KeyMapData.MENU_SCREENSHOT:
			set_picture_mode(false)
			if id == KeyMapData.MENU_PICTURE_MODE:
				return
	match id:
		KeyMapData.MENU_PICTURE_MODE:
			set_picture_mode(true)
		KeyMapData.MENU_MUTE:
			toggle_mute()
		KeyMapData.MENU_CHAT_ALL, KeyMapData.MENU_CHAT_PARTY, KeyMapData.MENU_CHAT_BUDDY:
			# No prefix and no party or buddy check (ui-windows.md "Menu functions in detail").
			if _hud.status_bar != null:
				_hud.status_bar.chat_input.select_target(CHAT_TARGETS[id])
		KeyMapData.MENU_CHAT_WHISPER:
			_hud.whisper_wanted.emit()
		KeyMapData.MENU_CASH_SHOP:
			_hud.cash_shop_wanted.emit()
		KeyMapData.MENU_SCREENSHOT:
			_hud.screenshots.press(Time.get_ticks_msec())
		KeyMapData.MENU_ITEM:
			_hud.toggle_item_window()
		KeyMapData.MENU_EQUIP:
			_hud.toggle_equipment_window()
		KeyMapData.MENU_ABILITY:
			_hud.toggle_stat_window()
		KeyMapData.MENU_SKILL:
			_hud.toggle_skill_window()
		KeyMapData.MENU_SET_KEY:
			_hud.toggle_key_binding_window()
		KeyMapData.MENU_QUEST:
			_hud.toggle_quest_window()
		KeyMapData.MENU_CHANNEL:
			_hud.channel_window_wanted.emit()
		KeyMapData.MENU_BUDDY:
			_hud.toggle_user_list(UserListWindow.Tab.BUDDY)
		KeyMapData.MENU_PARTY:
			_hud.toggle_user_list(UserListWindow.Tab.PARTY)
		KeyMapData.MENU_MAPLE_CHAT:
			_hud.maple_chat_wanted.emit()
		KeyMapData.MENU_MAILBOX:
			_hud.mailbox_wanted.emit()
		KeyMapData.MENU_CRAFTING:
			_hud.crafting_wanted.emit()
		KeyMapData.MENU_WORLD_MAP:
			_hud.toggle_world_map()
		KeyMapData.MENU_MINIMAP:
			if _hud.minimap != null:
				_hud.minimap.cycle_state()
		KeyMapData.MENU_QUICK_SLOT:
			if _hud.quick_slot != null:
				_hud.quick_slot.toggle()
		KeyMapData.MENU_CHAT_EXPAND:
			if _hud.status_bar != null:
				_hud.status_bar.set_chat_expanded(not _hud.status_bar.chat_expanded)
		KeyMapData.MENU_KEYSET_1, KeyMapData.MENU_KEYSET_2, KeyMapData.MENU_KEYSET_3:
			_hud.preset_wanted.emit(id - KeyMapData.MENU_KEYSET_1)
		KeyMapData.MENU_SHORTCUT:
			if _hud.status_bar != null:
				_hud.status_bar.submenu.toggle("shortcut")
		KeyMapData.MENU_MENU:
			if _hud.status_bar != null:
				_hud.status_bar.submenu.toggle("menu")
		GAME_OPTIONS:
			_hud.open_options_window()
		LOGOUT:
			_hud.logout_wanted.emit()
		QUIT:
			_hud.quit_wanted.emit()
		REPORT:
			_hud.report_wanted.emit()
		CHARACTER_INFO:
			_hud.toggle_own_character_info()


## Starts or ends Picture Mode: every window and bar hides (the world overlay's effects stay, being the field's),
## and starting it shows SP 4917 then 4918 as screen messages.
func set_picture_mode(on: bool) -> void:
	if on == picture_mode:
		return
	picture_mode = on
	GameCursor.hidden = on
	if on:
		_picture_hidden.clear()
		for item: CanvasItem in _hud.get_layer_items(true):
			# The screen messages stay, quest progress notices included (they share CW's screen-message slots).
			if (
				item.visible and item != _hud.world_overlay and item != _hud.screen_messages.label
				and item != _hud.weather_view and item != _hud.quest_notices
			):
				item.visible = false
				_picture_hidden.append(item)
		_hud.show_screen_messages([PICTURE_MODE_RULES, PICTURE_MODE_END])
	else:
		for item: CanvasItem in _picture_hidden:
			if is_instance_valid(item):
				item.visible = true
		_picture_hidden.clear()
		# The lines end with it (M).
		_hud.screen_messages.clear()
	_hud.picture_mode_changed.emit(on)


## The Mute key: the master mute, saved; un-muting it while every channel stays muted says so (SP 5325).
func toggle_mute() -> void:
	var options: GameOptions = GameOptions.get_options()
	var muting: bool = not options.is_on(GameOptions.MUTE_MASTER)
	options.set_value(GameOptions.MUTE_MASTER, 1 if muting else 0)
	options.apply()
	options.save()
	var all_muted: bool = MUTE_CHANNELS.all(
		func(option: String) -> bool:
			return options.is_on(option),
	)
	if not muting and all_muted:
		_hud.chat_log.add_line(ALL_MUTED, ChatType.SYSTEM)


func _on_joy_connection_changed(_device: int, _connected: bool) -> void:
	show_pad_style()
