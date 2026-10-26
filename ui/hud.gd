## The in-game HUD over the field: the status bar (bottom-center) and the side messages above its right end. It is
## drawn in window pixels, at the UI scale (decomp/spec/ui.md 13-14: 1.0, or 2.0 once the window is at least
## 1440 px tall), not stretched with the world.
##
## Its scene (hud.tscn, made with [method create]; canvas layer 10, above the world view and the field's own
## layers) holds fixed layers under Root, drawn in this order: FieldOverlay (the field timer, side messages, weather,
## field effect screens, buff icons, floating notice, quest progress lines and the world overlay), StatusBarSlot (the
## quick slot behind the status bar), Windows (the windows, rooms, the ticker, the Cash Shop), Notices (fade notices
## and the screen message), Modals (the modal dialogs' blockers), Menus (right-click menus) and Popups (the Menu /
## Shortcut submenus, tooltips and the carried icon). Within a layer the latest opened or raised draws on top.
class_name Hud
extends CanvasLayer

## A Keyset key asked for key preset [param preset].
signal preset_wanted(preset: int)
## The channel window's key or the Menu's Channel entry (the field decides whether it opens).
signal channel_window_wanted
## The Party HP window's Display HP setting changed: the field redraws its party view.
signal party_view_changed
## The Character Info window's fame up / down was pressed.
signal fame_wanted(character_id: int, up: bool)
## The MapleChat key or the Shortcut menu's Messenger.
signal maple_chat_wanted
## Character Info's trade button.
signal trade_wanted(character_id: int)
## The Mailbox key, the status bar's Mailbox button or the Shortcut menu's Mailbox.
signal mailbox_wanted
## The Crafting key or the Shortcut menu's Crafting entry.
signal crafting_wanted
## The Cash Shop key (the status bar button's path).
signal cash_shop_wanted
## The Menu's Claim: the Report window on the main chat log (social.md "Report" 5).
signal report_wanted
## The Whisper key: the whisper name prompt.
signal whisper_wanted
## The system menu's Logout and Quit.
signal logout_wanted
signal quit_wanted
## Picture Mode started or ended.
signal picture_mode_changed(on: bool)
## The quick slot's keys changed (send them).
signal quick_slot_keys_changed(keys: Array[int])

## Field effect screens play this far from the screen center.
const SCREEN_EFFECT_SHIFT := Vector2(0, -40)
## An item megaphone link's tooltip closes once the mouse is this far from the press.
const LINK_TIP_CLOSE_DISTANCE: float = 20.0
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
## The screen message (live 2026-10-25_16-35-04 / 07; ui-windows.md "Picture Mode"): bold #00FF00 Arial 20 (17 on
## screens narrower than 1024) with a 1 px black outline, centered on the screen, the glyph tops at y 92; it holds
## 2000 ms at full alpha, then fades out over 500 ms (no fade-in); the next line starts 3000 ms after the last.
const SCREEN_MESSAGE_COLOR := Color8(0x00, 0xFF, 0x00)
const SCREEN_MESSAGE_SIZE: int = 20
const SCREEN_MESSAGE_SMALL_SIZE: int = 17
const SCREEN_MESSAGE_SMALL_WIDTH: float = 1024.0
const SCREEN_MESSAGE_TOP: float = 92.0
const SCREEN_MESSAGE_MS: int = 3000
const SCREEN_MESSAGE_HOLD_MS: int = 2000
const SCREEN_MESSAGE_FADE_MS: int = 500
## Arial 20 bold's glyph tops sit 4 px below its text cell's top (measured; the lines then match live to 2 px wide).
const SCREEN_MESSAGE_GLYPH_TOP: float = 4.0
## SP 5325: the master mute was turned off while every channel's stays on.
const ALL_MUTED: String = "All sounds are muted."
const MUTE_CHANNELS: Array[String] = ["mute_bgm", "mute_se", "mute_mob", "mute_skill"]
## The user list's first spot (ui.md 11: id 7's default table entry, M).
const USER_LIST_POSITION := Vector2(240, 240)
const BEAUTY_ALBUM_MARGIN := Vector2(2, 0)
## Where the citizenship window opens, from Character Info (measured).
const CITIZENSHIP_INFO_OFFSET := Vector2(317, 0)
## The Options window's D-Pad Slots rows.
const DPAD_STANDARD: int = 1
const DPAD_CROSS: int = 2
## The side messages' strips: their top-left is this far from the screen's bottom-right corner (decomp/spec/ui.md 61:
## strip 0 at (W − 346, H − 235)).
const MESSAGES_FROM_CORNER := Vector2(346, 235)
## The saved scene with the HUD's layers.
const SCENE_PATH: String = "res://ui/hud.tscn"

var status_bar: StatusBar
## Turns key presses into actions, menus, skills and items by the character's key map.
var key_router := KeyRouter.new()
var stat_window: StatWindow
var skill_window: SkillWindow
var key_binding_window: KeyBindingWindow
var quick_slot: QuickSlotWindow
var quick_slot_keys_dialog: QuickSlotKeysDialog
## The skill carried toward a key (KeyDrag), drawn at 50 % alpha at the cursor.
var _carried_icon := KeySlot.new()
var item_window: ItemWindow
var quest_window: QuestWindow
var minimap: MinimapWindow
var world_map: WorldMapWindow
var channel_window: ChannelWindow
var options_window: OptionsWindow
## The screenshot key's shots.
var screenshots := Screenshots.new()
## The game controller (Options → controller).
var controller := ControllerInput.new()
## Whether the current map forces its resolution (the Options window then refuses a new one, SP 4691).
var is_resolution_locked: Callable = func() -> bool:
	return false
## The current map (for the world map), set by the field.
var get_map_id: Callable = func() -> int:
	return 0
var quest_helper: QuestHelper
## The Party HP window, shown while the character is in a party and Display HP is on (the default).
var party_hp_window: PartyHpWindow
## The User List window (Buddy / Party / Blacklist tabs), made on first use.
var user_list_window: UserListWindow
## The Character Info window, made on first use.
var character_info_window: CharacterInfoWindow
## The citizenship window opened from Character Info (made on first use).
var citizenship_info_window: CitizenshipInfoWindow
## Whether the Party HP window shows (the user list's Display HP box; saved as ShowPartyHP in CW).
var show_party_hp_window: bool = true
## The party, for the user list (set by the field).
var party_client: PartyClient
## The buddy list and blacklist, for the user list (set by the field).
var buddy_client: BuddyClient
## The local character's id (set by the field).
var get_character_id: Callable = func() -> int:
	return 0
## The current map's name, whispering a name and inviting a name to the party (set by the field; the buddy list
## uses them).
var get_map_name: Callable = func() -> String:
	return ""
var whisper_to: Callable = func(_name_text: String) -> void:
	pass
var invite_to_party: Callable = func(_name_text: String) -> void:
	pass
## Asks for a character's Character Info by id (the buddy menu's INFO; the server answers for the same map).
var request_info: Callable = func(_character_id: int) -> void:
	pass
## The open megaphone dialog, closed when its line goes out.
var _megaphone_dialog: MegaphoneDialog
var field_timer: FieldTimer
var equipment_window: EquipmentWindow
## The character's look (set by the field; the equipment window's Beauty tab names it).
var look_source: Callable = func() -> Array:
	return []
var revive_window: ReviveWindow
## The client's one exclusive request gate (the inventory and the revive window share it).
var exclusive_gate := ExclusiveGate.new()
var side_messages := SideMessages.create()
## The buff icons (top-right, behind the windows).
var buff_tray := BuffTray.new()
## The chat log, kept from map to map.
var chat_log := ChatLog.new()

## The NPC script dialog showing, if any.
var npc_dialog: NpcDialog
## The open NPC shop or storage window, if any (one unique dialog at a time).
var trade_window: Control
## The HUD's root (sized to the window at the UI scale) and its layers (see the class doc).
var _root: Control
var _overlay_layer: Control
var _bar_layer: Control
var _windows: Control
var _notices: Control
var _modal_layer: Control
var _menus: Control
## Picture Mode (key function 48): all UI and the cursor hidden, only the field shows (ui-windows.md "Menu
## functions in detail").
var picture_mode: bool = false
## An item megaphone link's tooltip(s), what they show, and where the press was.
var _link_tips: Array[ItemToolTip] = []
var _link_tips_key: String = ""
var _link_pressed_at := Vector2.ZERO
## The character's items and stats the link tooltip compares with (set by the field).
var inventory_view: Dictionary = { }
var character_stats: CharacterStats
## The map's item weather and its floating notice.
var weather_view := WeatherView.new()
var float_notice := FloatNotice.new()
## The quest progress lines over the field ("Maple Leaf 2 / 30").
var quest_notices := QuestProgressNotices.new()
## When the shown weather started (Time.get_ticks_msec; a new one waits 2000 ms).
var weather_started_ms: int = -WeatherItems.START_GAP_MS
## What Picture Mode hid (shown again when it ends).
var _picture_hidden: Array[CanvasItem] = []
## The screen message line and the lines waiting after it.
var _screen_message := UiText.new()
var _screen_queue: Array[String] = []
var _screen_serial: int = 0
## The Cash Shop stage while it shows ([method show_cash_shop]), and the field windows it hid.
var cash_shop_stage: CashShopStage
## What Esc does in the Cash Shop when no dialog is open (asks to leave).
var cash_shop_escape: Callable
var _cash_shop_hidden: Array[CanvasItem] = []
## World-coordinate effects drawn over the whole world and the buff icons, under popups and windows: your own
## level-up (map-rendering.md 13b, raw z 0). Its transform follows [member get_world_transform].
var world_overlay := Node2D.new()
## Maps world canvas coordinates to window pixels (the camera and the world view's stretch); set by the field.
var get_world_transform: Callable
## StringPool 170.
const NOT_ON_WORLD_MAP: String = "This location can not be seen on the world map."
## The status bar's Menu / Shortcut popups and the tooltips, above every window (the Popups layer).
var _popups: Control
## The open modal dialogs' blockers (notices, Yes / No): while any is up the character takes no keys.
var _modals: Array = []
## Esc's stack (decomp/spec/ui.md "Esc"): open windows in the order they opened, each with how it closes (the
## same path as its X). Clicking a window doesn't reorder it.
var _escape_stack: Array[Control] = []
var _escape_close: Dictionary[Control, Callable] = { }
## Windows with a saved position (WindowPlacement): window → its id; the ones restored at the current resolution.
var _placement_ids: Dictionary[Control, int] = { }
var _restored: Dictionary[Control, bool] = { }


## A new HUD from its saved scene.
static func create() -> Hud:
	return (load(SCENE_PATH) as PackedScene).instantiate() as Hud


## Finds the saved layers and puts the field overlay's parts and the screen message in them (the scene root gets
## its children only after [method Object._init]).
func _take_layers() -> void:
	# The UI is pixel art scaled by whole numbers: no smoothing (the scene's Root starts nearest).
	_root = get_node(^"Root")
	_overlay_layer = _root.get_node(^"FieldOverlay")
	_bar_layer = _root.get_node(^"StatusBarSlot")
	_windows = _root.get_node(^"Windows")
	_notices = _root.get_node(^"Notices")
	_modal_layer = _root.get_node(^"Modals")
	_menus = _root.get_node(^"Menus")
	_popups = _root.get_node(^"Popups")
	_overlay_layer.add_child(side_messages)
	buff_tray.name = "BuffTray"
	buff_tray.tool_tip_layer = _popups
	# Item weather: a screen layer over the field's effects, under the buff icons (field.md "Weather" 3).
	weather_view.name = "Weather"
	_overlay_layer.add_child(weather_view)
	_overlay_layer.add_child(buff_tray)
	float_notice.name = "FloatNotice"
	_overlay_layer.add_child(float_notice)
	quest_notices.name = "QuestNotices"
	_overlay_layer.add_child(quest_notices)
	world_overlay.name = "WorldOverlay"
	_overlay_layer.add_child(world_overlay)
	_screen_message.name = "ScreenMessage"
	_screen_message.font_size = SCREEN_MESSAGE_SIZE
	_screen_message.color = SCREEN_MESSAGE_COLOR
	_screen_message.outline_color = Color.BLACK
	_screen_message.visible = false
	_notices.add_child(_screen_message)


## Adds the status bar for the current client (its saved scene, or built from the converted image).
func add_status_bar() -> void:
	status_bar = StatusBar.create()
	_bar_layer.add_child(status_bar)
	status_bar.chat_log = chat_log
	status_bar.submenu.use_layer(_popups)
	if is_inside_tree():
		_fit()


## Adds the inventory window (hidden) showing [param inventory] and the mesos of [param stats]; the status bar's
## Inven button, the Shortcut submenu's Item entry and the I key toggle it.
func add_item_window(inventory: Dictionary[int, Dictionary], stats: CharacterStats) -> void:
	item_window = ItemWindow.create()
	item_window.inventory = inventory
	item_window.gate = exclusive_gate
	item_window.stats = stats
	item_window.tool_tip_layer = _popups
	item_window.visible = false
	_windows.add_child(item_window)
	item_window.close_requested.connect(toggle_item_window)
	_track_placement(item_window, WindowPlacement.Id.ITEM)
	_track_escape(item_window, toggle_item_window)
	item_window.number_wanted.connect(ask_number)
	if status_bar != null:
		status_bar.button_clicked.connect(
			func(button_name: String) -> void:
				if button_name == "Inven":
					toggle_item_window()
				elif button_name == "Mailbox":
					mailbox_wanted.emit(),
		)
		status_bar.submenu.entry_chosen.connect(
			func(menu: String, entry: String) -> void:
				if menu == "shortcut" and entry == "Item":
					toggle_item_window()
				elif menu == "menu" and entry == "Channel":
					channel_window_wanted.emit()
				elif menu == "menu" and entry == "GameOpt":
					open_options_window()
				elif menu == "menu" and entry == "Logout":
					logout_wanted.emit()
				elif menu == "menu" and entry == "Quit":
					quit_wanted.emit()
				elif menu == "menu" and entry == "Claim":
					report_wanted.emit()
				elif menu == "shortcut" and entry == "Comm":
					toggle_user_list(UserListWindow.Tab.BUDDY)
				elif menu == "shortcut" and entry == "Party":
					toggle_user_list(UserListWindow.Tab.PARTY)
				elif menu == "shortcut" and entry == "Messenger":
					maple_chat_wanted.emit()
				elif menu == "shortcut" and entry == "Mailbox":
					mailbox_wanted.emit()
				elif menu == "shortcut" and entry == "Crafting":
					crafting_wanted.emit(),
		)


## Adds the equipment window (hidden), opened by the Equip key and the Shortcut menu's Equip entry; it and the
## inventory hand held items to each other.
func add_equipment_window(inventory: Dictionary[int, Dictionary]) -> void:
	equipment_window = EquipmentWindow.create()
	equipment_window.inventory = inventory
	equipment_window.tool_tip_layer = _popups
	equipment_window.get_look = func() -> Array:
		return look_source.call()
	if item_window != null:
		equipment_window.stats = item_window.stats
	equipment_window.visible = false
	_windows.add_child(equipment_window)
	equipment_window.close_requested.connect(toggle_equipment_window)
	_track_placement(equipment_window, WindowPlacement.Id.EQUIPMENT)
	_track_escape(equipment_window, toggle_equipment_window)
	equipment_window.move_requested.connect(
		func(tab: int, source: int, destination: int) -> void:
			if exclusive_gate.begin(true):
				item_window.move_requested.emit(tab, source, destination, 1),
	)
	if item_window != null:
		equipment_window.inventory_held = item_window.get_held
		equipment_window.release_inventory_held = item_window.release_held
		equipment_window.equip_requested.connect(
			func(_tab: int, slot: int, destination: int) -> void:
				if _tab == ItemData.Tab.EQUIP:
					item_window.try_equip(slot, destination)
				elif _tab == ItemData.Tab.USE or _tab == ItemData.Tab.CASH:
					# A Use or Cash item on a worn item: the Equip tab's, or the Deco tab's (items.md "Scrolling" 1).
					item_window.try_scroll(
						slot,
						(ItemData.Tab.DECO
							if equipment_window.current_tab == 1
							else ItemData.Tab.EQUIP),
						destination,
						_tab,
					),
		)
		item_window.equipment_held = equipment_window.get_held
		item_window.release_equipment_held = equipment_window.release_held
	if status_bar != null:
		status_bar.button_clicked.connect(
			func(button_name: String) -> void:
				if button_name == "Equip":
					toggle_equipment_window(),
		)
		status_bar.submenu.entry_chosen.connect(
			func(menu: String, entry: String) -> void:
				if menu == "shortcut" and entry == "Equip":
					toggle_equipment_window(),
		)


## Shows or hides the equipment window, in front of the other windows.
func toggle_equipment_window() -> void:
	if equipment_window == null:
		return
	equipment_window.visible = not equipment_window.visible
	if equipment_window.visible:
		equipment_window.refresh()
		_windows.move_child(equipment_window, -1)


## Adds the stat window (hidden), opened by the bar's Stat button, the Shortcut menu's Stat entry and the Stat key.
func add_stat_window(stats: CharacterStats, exp_table: ExpTableData) -> void:
	stat_window = StatWindow.create()
	stat_window.stats = stats
	stat_window.exp_table = exp_table
	stat_window.gate = exclusive_gate
	stat_window.tool_tip_layer = _popups
	stat_window.visible = false
	_windows.add_child(stat_window)
	stat_window.close_requested.connect(toggle_stat_window)
	_track_placement(stat_window, WindowPlacement.Id.STATS)
	_track_escape(stat_window, toggle_stat_window)
	stat_window.number_wanted.connect(ask_number)
	if status_bar != null:
		status_bar.button_clicked.connect(
			func(button_name: String) -> void:
				if button_name == "Stat":
					toggle_stat_window(),
		)
		status_bar.submenu.entry_chosen.connect(
			func(menu: String, entry: String) -> void:
				if menu == "shortcut" and entry == "Stat":
					toggle_stat_window(),
		)


## Adds the skill window (hidden), opened by the bar's Skill button, the Shortcut menu's Skill entry and the
## Skill key.
func add_skill_window(stats: CharacterStats) -> void:
	skill_window = SkillWindow.create()
	skill_window.stats = stats
	skill_window.gate = exclusive_gate
	skill_window.tool_tip_layer = _popups
	skill_window.visible = false
	_windows.add_child(skill_window)
	skill_window.close_requested.connect(toggle_skill_window)
	_track_placement(skill_window, WindowPlacement.Id.SKILLS)
	_track_escape(skill_window, toggle_skill_window)
	skill_window.number_wanted.connect(ask_number)
	if status_bar != null:
		status_bar.button_clicked.connect(
			func(button_name: String) -> void:
				if button_name == "Skill":
					toggle_skill_window(),
		)
		status_bar.submenu.entry_chosen.connect(
			func(menu: String, entry: String) -> void:
				if menu == "shortcut" and entry == "Skill":
					toggle_skill_window(),
		)


## Adds the key binding window (hidden), opened by the Set Key function. It edits [member key_router]'s settings.
func add_key_binding_window(inventory: Dictionary[int, Dictionary], stats: CharacterStats) -> void:
	key_binding_window = KeyBindingWindow.create()
	key_binding_window.inventory = inventory
	key_binding_window.stats = stats
	key_binding_window.visible = false
	_windows.add_child(key_binding_window)
	key_binding_window.close_requested.connect(
		func() -> void:
			key_binding_window.visible = false,
	)
	_track_placement(key_binding_window, WindowPlacement.Id.KEY_BINDINGS)
	_track_escape(key_binding_window, key_binding_window.ask_close)
	key_binding_window.question_wanted.connect(ask_yes_no)
	key_binding_window.bindings_changed.connect(key_router.apply_actions)
	key_binding_window.bindings_changed.connect(refresh_quick_slot)
	key_binding_window.default_wanted.connect(
		func() -> void:
			var dialog := DefaultKeyDialog.create()
			dialog.chosen.connect(key_binding_window.apply_default)
			_show_modal(dialog),
	)
	key_binding_window.quick_slot_keys_wanted.connect(open_quick_slot_keys)
	# The bar's Key button and Menu → Key Bindings open it like the Key Config function (ui.md 36).
	if status_bar != null:
		status_bar.button_clicked.connect(
			func(button_name: String) -> void:
				if button_name == "Key":
					toggle_key_binding_window(),
		)
		status_bar.submenu.entry_chosen.connect(
			func(menu: String, entry: String) -> void:
				if menu == "menu" and entry == "KeyBindings":
					toggle_key_binding_window(),
		)


## Adds the quick slot behind the status bar, showing [member key_router]'s settings; the Quick Slot function and
## the bar's QuickSlot / QuickSlotD buttons slide it in and out, and the bar shows the button that would change it.
func add_quick_slot(
	inventory: Dictionary[int, Dictionary],
	stats: CharacterStats,
	cooldowns: Dictionary[int, Array] = { },
) -> void:
	quick_slot = QuickSlotWindow.create()
	quick_slot.inventory = inventory
	quick_slot.stats = stats
	quick_slot.cooldowns = cooldowns
	_bar_layer.add_child(quick_slot)
	if status_bar != null:
		_bar_layer.move_child(quick_slot, status_bar.get_index())
		status_bar.button_clicked.connect(
			func(button_name: String) -> void:
				if button_name == "QuickSlot":
					quick_slot.set_shown(true)
				elif button_name == "QuickSlotD":
					quick_slot.set_shown(false),
		)
	quick_slot.shown_changed.connect(_show_quick_slot_buttons)
	quick_slot.shown_changed.connect(
		func(is_shown: bool) -> void:
			_save_character_option("quick_slot_hidden", not is_shown),
	)
	quick_slot.bindings_dropped.connect(
		func(_changes: Dictionary) -> void:
			key_router.apply_actions(),
	)
	_show_quick_slot_buttons(quick_slot.shown)
	key_router.settings_changed.connect(refresh_quick_slot)
	if is_inside_tree():
		_fit()


## Puts the character's own quick slot settings in place (Enable 3 Rows, hidden), once its options are loaded.
func apply_character_options() -> void:
	if quick_slot == null:
		return
	var options: GameOptions = GameOptions.get_options()
	quick_slot.three_rows = options.is_on("quick_slot_3_rows")
	quick_slot.set_shown_at_once(not options.is_on(GameOptions.QUICK_SLOT_HIDDEN))
	refresh_quick_slot()


## Saves the character's own option [param key] (the client keeps these per character, not on the server).
func _save_character_option(key: String, on: bool) -> void:
	var options: GameOptions = GameOptions.get_options()
	if options.character_name.is_empty() or options.is_on(key) == on:
		return
	options.set_value(key, int(on))
	options.save()


## Shows the quick slot's bindings again (after a key map change or an inventory change).
func refresh_quick_slot() -> void:
	if quick_slot != null:
		quick_slot.settings = key_router.settings
		quick_slot.refresh()


## The bar shows QuickSlotD while the quick slot is out and QuickSlot while it is in.
func _show_quick_slot_buttons(is_shown: bool) -> void:
	if status_bar == null:
		return
	for entry: Array in [["button:QuickSlot", not is_shown], ["button:QuickSlotD", is_shown]]:
		var button: CanvasItem = status_bar.get_piece(entry[0])
		if button != null:
			button.visible = entry[1]


## Opens the Quick Slot Keys dialog on the current quick-slot keys and the quick slot's row option (only
## focusing it when open); its Confirm applies them.
func open_quick_slot_keys() -> void:
	if quick_slot_keys_dialog == null:
		quick_slot_keys_dialog = QuickSlotKeysDialog.create()
		quick_slot_keys_dialog.visible = false
		_windows.add_child(quick_slot_keys_dialog)
		quick_slot_keys_dialog.question_wanted.connect(ask_yes_no)
		quick_slot_keys_dialog.close_requested.connect(
			func() -> void:
				quick_slot_keys_dialog.visible = false,
		)
		_track_escape(quick_slot_keys_dialog, quick_slot_keys_dialog.ask_cancel)
		quick_slot_keys_dialog.confirmed.connect(
			func(keys: Array[int], keys_changed: bool, rows: bool) -> void:
				if keys_changed and key_router.settings != null:
					key_router.settings.quick_slot_keys = keys
					quick_slot_keys_changed.emit(keys)
				if quick_slot != null:
					quick_slot.three_rows = rows
				_save_character_option("quick_slot_3_rows", rows)
				refresh_quick_slot(),
		)
	if not quick_slot_keys_dialog.visible and key_router.settings != null:
		quick_slot_keys_dialog.open(
			key_router.settings.quick_slot_keys,
			quick_slot.three_rows if quick_slot != null else false,
		)
	_windows.move_child(quick_slot_keys_dialog, -1)


## Opens the key binding window in front of the other windows (on the router's current settings), or closes it the
## way its X does (asking to save changes).
func toggle_key_binding_window() -> void:
	if key_binding_window == null:
		return
	if key_binding_window.visible:
		key_binding_window.ask_close()
		return
	key_binding_window.settings = key_router.settings
	key_binding_window.visible = true
	_windows.move_child(key_binding_window, -1)


## A job change opens the skill window on the new job's book (ui-drawing.md "Skills": on stat flag 0x20), in
## front of the other windows.
func open_skill_window_on_job() -> void:
	if skill_window == null:
		return
	skill_window.book = -1
	skill_window.visible = true
	skill_window.refresh.call_deferred()
	_windows.move_child(skill_window, -1)


## Shows or hides the skill window, in front of the other windows.
func toggle_skill_window() -> void:
	if skill_window == null:
		return
	skill_window.visible = not skill_window.visible
	if skill_window.visible:
		skill_window.refresh()
		_windows.move_child(skill_window, -1)


## Shows or hides the stat window, in front of the other windows.
func toggle_stat_window() -> void:
	if stat_window == null:
		return
	stat_window.visible = not stat_window.visible
	if stat_window.visible:
		stat_window.refresh()
		_windows.move_child(stat_window, -1)


## Asks for a number in a modal [NumberDialog] centered on the screen; [param on_value] gets the answer (nothing
## when canceled).
func ask_number(
	prompt: String,
	default: int,
	low: int,
	high: int,
	on_value: Callable,
	digits: int = NumberDialog.MAX_DIGITS,
) -> void:
	var dialog := NumberDialog.ask(prompt, default, low, high, digits)
	dialog.confirmed.connect(on_value)
	dialog.notice_wanted.connect(show_notice)
	_show_modal(dialog)


## Opens the megaphone dialog (the super's with its whisper box); [param on_text] gets the text and the whisper
## choice.
func ask_megaphone(is_super: bool, on_text: Callable) -> void:
	var dialog := MegaphoneDialog.ask(is_super)
	dialog.confirmed.connect(on_text)
	dialog.notice_wanted.connect(show_notice)
	_show_modal(dialog)
	_megaphone_dialog = dialog


## The megaphone sent: its dialog closes (a refused send keeps it open).
func close_megaphone_dialog() -> void:
	if is_instance_valid(_megaphone_dialog):
		_megaphone_dialog.queue_free()
	_megaphone_dialog = null


## Shows the new MapleChat [param window] centered; Esc runs [param on_escape] (its close) while it is open.
func show_maple_chat(window: MapleChatWindow, on_escape: Callable) -> void:
	_show_room(window, on_escape)


## Shows the new trade [param window] centered; Esc runs [param on_escape] (leaving the room) while it is open.
func show_trade_room(window: TradeWindow, on_escape: Callable) -> void:
	_show_room(window, on_escape)


## Shows a new room window (a mini game, a player shop) centered; Esc runs [param on_escape] while it is open.
func show_room_window(window: Control, on_escape: Callable) -> void:
	_show_room(window, on_escape)


## Shows the new Mailbox [param window] centered; Esc closes it.
func show_mailbox(window: MailboxWindow) -> void:
	_show_room(
		window,
		func() -> void:
			window.close_requested.emit(),
	)


## Shows the Beauty Album beside the Equipment window (its subWndMargin (2, 0) to the right; items.md 10, M).
func show_beauty_album(window: BeautyAlbumWindow) -> void:
	_show_room(
		window,
		func() -> void:
			window.close_requested.emit(),
	)
	if equipment_window != null:
		window.position = equipment_window.position + Vector2(
			equipment_window.size.x + BEAUTY_ALBUM_MARGIN.x,
			BEAUTY_ALBUM_MARGIN.y,
		)


## Shows a housing window (Visit Neighbors, Home Decoration) centered; Esc closes it.
func show_housing_window(window: Control) -> void:
	_show_room(
		window,
		func() -> void:
			if window.has_signal(&"close_requested"):
				window.emit_signal(&"close_requested")
			elif window.has_signal(&"cancel_requested"):
				window.emit_signal(&"cancel_requested"),
	)


## Shows the Crafting Journal, centered (ui-windows.md 84; Esc closes it).
func show_crafting(window: CraftingWindow) -> void:
	_show_room(
		window,
		func() -> void:
			window.close_requested.emit(),
	)


## Opens the buddy add dialog, with [param name_text] filled in (the user menu's Friend).
func open_buddy_add(name_text: String = "") -> void:
	var dialog := BuddyDialog.open(BuddyDialog.Kind.ADD, buddy_client.get_group_names(), name_text)
	dialog.confirmed.connect(
		func(entered: String, group: String) -> void:
			buddy_client.add(entered, group),
	)
	show_dialog(dialog)


## Opens the blacklist add dialog, with [param name_text] filled in (the user menu's Blacklist).
func open_blacklist_add(name_text: String = "") -> void:
	var dialog := BuddyDialog.open(BuddyDialog.Kind.BLACKLIST, [], name_text)
	dialog.confirmed.connect(
		func(entered: String, memo: String) -> void:
			if buddy_client.find_entry(entered).is_empty():
				buddy_client.request(Packet.BLACKLIST_ADD, { "name": entered, "memo": memo })
			else:
				show_notice(BuddyClient.ON_BUDDY_LIST % entered),
	)
	show_dialog(dialog)


## The linked item of a pressed item megaphone row (social.md "Item megaphone details" 3): its tooltip (the equip
## comparison when another item is worn there) at the cursor + (0, 20); it closes once the mouse moves 20 px from
## the press, on a right press, or when the chat log hides.
func show_item_link(link: Dictionary) -> void:
	_link_tips_key = ItemToolTip.update_hover(_popups, _link_tips, _link_tips_key, "", [], { }, null, false)
	var entry: Array = [int(link.get("item_id", 0)), 1, link.get("data", { })]
	_link_tips_key = ItemToolTip.update_hover(
		_popups,
		_link_tips,
		_link_tips_key,
		str(link),
		entry,
		inventory_view,
		character_stats,
		true,
	)
	_link_pressed_at = _root.get_local_mouse_position()


func _hide_item_link() -> void:
	if not _link_tips.is_empty():
		_link_tips_key = ItemToolTip.update_hover(_popups, _link_tips, _link_tips_key, "", [], { }, null, false)


## Opens modeless [param window] centered; Esc closes it (the Item Megaphone dialog).
func show_window(window: Control) -> void:
	_show_room(window, window.queue_free)


## A room window (MapleChat, trade, the Mailbox) opens centered, on Esc's stack until it closes.
func _show_room(window: Control, on_escape: Callable) -> void:
	_windows.add_child(window)
	window.position = ((_root.size - window.size) / 2.0).floor()
	WindowPlacement.register(window)
	_escape_close[window] = on_escape
	_escape_stack.append(window)
	Sfx.play(_root, "UI/MenuUp")
	window.tree_exiting.connect(
		func() -> void:
			_escape_stack.erase(window)
			_escape_close.erase(window)
			Sfx.play(_root, "UI/MenuDown"),
	)


## Brings [param window] to the front.
func raise_window(window: Control) -> void:
	window.get_parent().move_child(window, -1)


## Whether a window's text edit (MapleChat's input, the Report details) has the keyboard.
func is_text_input_focused() -> bool:
	var focused: Control = _root.get_viewport().gui_get_focus_owner()
	return focused is LineEdit or focused is TextEdit


## Adds the admin dev tools [param window] (hidden; Esc closes it through [param close]).
func add_dev_tools_window(window: Control, close: Callable) -> void:
	window.visible = false
	_windows.add_child(window)
	window.position = ((_root.size - window.size) / 2.0).floor()
	_track_escape(window, close)


## The scrolling notice's text ("" for none); kept across maps (the HUD is made again on each).
static var ticker_text: String = ""
var _ticker: NoticeTicker


## Shows the scrolling notice [param text] above the windows ("" hides it).
func show_ticker(text: String) -> void:
	ticker_text = text
	if _ticker == null:
		if text.is_empty():
			return
		_ticker = NoticeTicker.create()
		_windows.add_child(_ticker)
	_windows.move_child(_ticker, -1)
	_ticker.show_text(text)


## Adds [param overlay] over the HUD's windows (the dev tools' debug readout), passing the mouse through.
func add_overlay(overlay: Control) -> void:
	_windows.add_child(overlay)


## Shows the Character Info window for [param info] (made on first use; Esc closes it).
func show_character_info(info: Dictionary, own: bool, fame_blocked: bool, can_invite: bool) -> void:
	if character_info_window == null:
		character_info_window = CharacterInfoWindow.create()
		character_info_window.visible = false
		_windows.add_child(character_info_window)
		character_info_window.fame_requested.connect(
			func(character_id: int, up: bool) -> void:
				fame_wanted.emit(character_id, up),
		)
		character_info_window.party_requested.connect(
			func(name_text: String) -> void:
				invite_to_party.call(name_text),
		)
		character_info_window.trade_requested.connect(
			func(character_id: int) -> void:
				trade_wanted.emit(character_id),
		)
		character_info_window.citizenship_requested.connect(show_citizenship_info)
		WindowPlacement.register(character_info_window)
		_track_escape(
			character_info_window,
			func() -> void:
				character_info_window.visible = false,
		)
	character_info_window.fame_blocked = fame_blocked
	character_info_window.can_invite = can_invite
	character_info_window.show_info(info, own)
	if not character_info_window.visible:
		character_info_window.position = ((_root.size - character_info_window.size) / 2.0).floor()
		character_info_window.visible = true
	_windows.move_child(character_info_window, -1)


## Opens the citizenship window for the Character Info window's character, 317 px right of it and top-aligned
## (measured; Esc closes it).
func show_citizenship_info() -> void:
	if citizenship_info_window == null:
		citizenship_info_window = CitizenshipInfoWindow.create()
		citizenship_info_window.visible = false
		_windows.add_child(citizenship_info_window)
		citizenship_info_window.close_requested.connect(
			func() -> void:
				citizenship_info_window.visible = false,
		)
		WindowPlacement.register(citizenship_info_window)
		_track_escape(
			citizenship_info_window,
			func() -> void:
				citizenship_info_window.visible = false,
		)
	citizenship_info_window.set_records(character_info_window.get_citizenship_records(), character_info_window.level)
	if not citizenship_info_window.visible:
		citizenship_info_window.position = character_info_window.position + CITIZENSHIP_INFO_OFFSET
		citizenship_info_window.visible = true
	_windows.move_child(citizenship_info_window, -1)


## An open Character Info window of [param character_id] shows its new [param fame].
func update_character_info_fame(character_id: int, fame: int) -> void:
	if character_info_window != null and character_info_window.character_id == character_id:
		character_info_window.fame = fame
		character_info_window.refresh()


func set_fame_blocked(blocked: bool) -> void:
	if character_info_window != null:
		character_info_window.fame_blocked = blocked
		character_info_window.refresh()


## Opens a right-click menu of [param items] ([art name, Callable] each) at the window point [param at].
func show_context_menu(items: Array[Array], at: Vector2) -> void:
	var menu := UiContextMenu.open(items, at - _root.get_global_rect().position)
	_menus.add_child(menu)


## Opens the user menu (a right-click on another character; ui.md 30) of [param items] at [param at] (the HUD
## window's pixels).
func show_user_menu(items: Array[Array], at: Vector2) -> void:
	var menu := UiContextMenu.open_user(
		items,
		_root.get_global_transform_with_canvas().affine_inverse() * at,
		_root.size,
	)
	_menus.add_child(menu)


## Opens the Options window (modal, centered; ui-windows.md 73d), one at a time.
func open_options_window() -> void:
	if is_instance_valid(options_window) and not options_window.is_queued_for_deletion():
		return
	options_window = OptionsWindow.create()
	options_window.is_resolution_locked = is_resolution_locked
	options_window.question_wanted.connect(
		func(text: String, on_yes: Callable, on_no: Callable) -> void:
			ask_yes_no(text, on_yes, on_no),
	)
	options_window.notice_wanted.connect(show_notice)
	_show_modal(options_window)


## Shows [param dialog] modal, centered.
func show_dialog(dialog: Control) -> void:
	_show_modal(dialog)


## Asks for a name with [param prompt] in a modal [NamePromptDialog]; [param on_name] gets the trimmed entry.
func ask_name(prompt: String, on_name: Callable) -> void:
	var dialog := NamePromptDialog.ask(prompt)
	dialog.confirmed.connect(on_name)
	_show_modal(dialog)


## Asks [param prompt] for free text up to [param limit] characters (no name memory); [param on_text] gets it trimmed.
func ask_text(prompt: String, limit: int, on_text: Callable) -> void:
	var dialog := NamePromptDialog.ask(prompt)
	dialog.text_limit = limit
	dialog.remembers = false
	dialog.confirmed.connect(on_text)
	_show_modal(dialog)


## Opens the revive window (decomp/spec/field.md "Death and revive"; not modal), unless it is open. Its town button
## calls [param on_town] when the exclusive gate lets the request out (then it closes).
func show_revive(on_the_spot: bool, on_town: Callable) -> void:
	set_picture_mode(false)
	if is_instance_valid(revive_window):
		return
	revive_window = ReviveWindow.create(on_the_spot)
	_windows.add_child(revive_window)
	WindowPlacement.register(revive_window)
	var center: Callable = func() -> void:
		revive_window.position = ((_root.size - revive_window.size) / 2.0).floor()
	center.call()
	revive_window.town_pressed.connect(
		func() -> void:
			if exclusive_gate.begin(true):
				on_town.call()
				close_revive(),
	)


func close_revive() -> void:
	if is_instance_valid(revive_window):
		revive_window.queue_free()
	revive_window = null


## Shows [param text] in a modal [NoticeDialog] centered on the screen.
func show_notice(text: String) -> void:
	_show_modal(NoticeDialog.show_text(text))


## Shows the Cash Shop [param stage] centered over everything the field shows (the field's windows hide until
## [method close_cash_shop]).
func show_cash_shop(stage: CashShopStage) -> void:
	close_cash_shop()
	_cash_shop_hidden.clear()
	for item: CanvasItem in _get_layer_items():
		if item.visible:
			_cash_shop_hidden.append(item)
			item.visible = false
	cash_shop_stage = stage
	_windows.add_child(stage)
	_place_cash_shop()


## Takes the Cash Shop away and shows the field's windows again.
func close_cash_shop() -> void:
	if is_instance_valid(cash_shop_stage):
		cash_shop_stage.queue_free()
	cash_shop_stage = null
	for item: CanvasItem in _cash_shop_hidden:
		if is_instance_valid(item):
			item.visible = true
	_cash_shop_hidden.clear()


## Shows Cash Shop dialog [param dialog] centered over the stage, closing with Esc.
func show_cash_shop_dialog(dialog: Control) -> void:
	_windows.add_child(dialog)
	dialog.position = ((_root.size - dialog.size) / 2.0).floor()
	_escape_close[dialog] = dialog.queue_free
	_escape_stack.append(dialog)
	dialog.tree_exiting.connect(
		func() -> void:
			_escape_stack.erase(dialog)
			_escape_close.erase(dialog),
	)


func _place_cash_shop() -> void:
	if is_instance_valid(cash_shop_stage):
		cash_shop_stage.position = ((_root.size - CashShopStage.STAGE_SIZE) / 2.0).floor() + CashShopStage.STAGE_OFFSET


## Asks [param text] in a modal yes / no [NoticeDialog]; [param on_yes] runs on Yes, [param on_no] on No.
func ask_yes_no(text: String, on_yes: Callable, on_no: Callable = Callable()) -> void:
	var dialog := NoticeDialog.ask_yes_no(text)
	dialog.answered.connect(
		func(yes: bool) -> void:
			if yes:
				on_yes.call()
			elif on_no.is_valid():
				on_no.call(),
	)
	_show_modal(dialog)


## Shows an NPC script dialog over a screen-wide blocker (modal; one at a time: another arriving while one is open
## is ignored, npcs.md "Script dialogs" 1), letting go of a dragged item. Say / YesNo / Accept / Menu open where the
## last of them closed, kept on the screen; the rest centered at (W / 2 − ⌊w / 2⌋, H / 2 − ⌊h / 2⌋).
## [param on_answer] gets (type, answer).
func show_npc_dialog(dialog: NpcDialog, on_answer: Callable) -> void:
	if is_npc_dialog_open():
		dialog.free()
		return
	npc_dialog = dialog
	dialog.answered.connect(on_answer)
	dialog.notice_wanted.connect(show_notice)
	dialog.is_npc_chat_key = func(key: InputEventKey) -> bool:
		return key_router.is_bound_to(key, KeyMapData.Type.ACTION, KeyMapData.ACTION_NPC_CHAT)
	if item_window != null:
		item_window.release_held()
	if equipment_window != null:
		equipment_window.release_held()
	var blocker := Control.new()
	blocker.mouse_filter = Control.MOUSE_FILTER_STOP
	blocker.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal_layer.add_child(blocker)
	blocker.add_child(dialog)
	var screen: Vector2 = _root.size
	var centered: Vector2 = (screen / 2.0).floor() - (dialog.size / 2.0).floor()
	if NpcDialog.is_placed_by_save(dialog.type) and NpcDialog.saved_position != null:
		var saved: Vector2 = NpcDialog.saved_position
		dialog.position = Vector2(
			clampf(saved.x, 0.0, maxf(screen.x - dialog.size.x, 0.0)),
			clampf(saved.y, 0.0, maxf(screen.y - dialog.size.y, 0.0)),
		)
	else:
		dialog.position = centered
	dialog.tree_exited.connect(blocker.queue_free)


## Shows an NPC shop or storage window centered, in front of the other windows (not modal: the other windows still
## work, while the field locks the character's keys and clicks; ui-drawing.md "Shop behavior"), letting go of a
## dragged item; its prompts go to the number and yes / no dialogs, its notices to a notice dialog.
func show_trade_window(window: Control) -> void:
	close_trade_window()
	trade_window = window
	window.set(&"tool_tip_layer", _popups)
	window.connect(&"notice_wanted", show_notice)
	window.connect(&"number_wanted", ask_number)
	window.connect(
		&"confirm_wanted",
		func(text: String, on_yes: Callable) -> void:
			ask_yes_no(text, on_yes),
	)
	if item_window != null:
		item_window.release_held()
	if equipment_window != null:
		equipment_window.release_held()
	_windows.add_child(window)
	WindowPlacement.register(window)
	window.position = (_root.size / 2.0).floor() - (window.size / 2.0).floor()


## Shows a fading "Quest Complete!" notice for quest [param quest_name], above the ones already showing.
func show_quest_complete(quest_name: String) -> void:
	_notices.add_child(QuestCompleteNotice.create(quest_name, _root.size, _count_fade_notices()))
	# Every fading request notice plays Invite as it's made (quests.md 16; audio.md 11).
	Sfx.play(_root, "UI/Invite")


## Shows a request notice ([RequestNotice]) with [param first] and [param second] lines and [param icon], above the
## fade notices already showing, with the Invite sound unless [param silent] (the MapleChat invite; audio.md 11);
## connect to its [signal RequestNotice.answered].
func show_request_notice(
	first: String,
	second: String,
	icon: String,
	background: String = RequestNotice.BACKGROUND,
	buttons: bool = true,
	silent: bool = false,
) -> RequestNotice:
	var notice: RequestNotice = RequestNotice.create(
		first,
		second,
		icon,
		_root.size,
		_count_fade_notices(),
		background,
		buttons,
	)
	_notices.add_child(notice)
	if not silent:
		Sfx.play(_root, "UI/Invite")
	return notice


## How many fade notices (quest complete, requests) show now: each new one sits 5 px higher (ui.md 31d).
func _count_fade_notices() -> int:
	return _notices \
			.get_children() \
			.filter(
		func(node: Node) -> bool:
			return (node is QuestCompleteNotice or node is RequestNotice) and not node.is_queued_for_deletion(),
	) \
			.size()


func is_trade_window_open() -> bool:
	return is_instance_valid(trade_window) and not trade_window.is_queued_for_deletion()


## Whether an item dialog is open: the NPC shop or storage, a trade or a player shop (items.md 5 Portable Storage 2).
func is_item_dialog_open() -> bool:
	if is_trade_window_open():
		return true
	for room: Node in _escape_stack:
		if (room is TradeWindow or room is PlayerShopWindow) and not room.is_queued_for_deletion():
			return true
	return false


## Closes the shop or storage window (its Exit, Esc or a map change).
func close_trade_window() -> void:
	if is_instance_valid(trade_window):
		trade_window.queue_free()
	trade_window = null


## Whether a notice or Yes / No dialog is open (they run modally, so the field gets no keys).
## Shows the channel window for world [param world_id]'s [param channels] with [param current] marked (made on first
## use; Esc closes it).
func show_channel_window(world_id: int, channels: Array, current: int) -> ChannelWindow:
	if channel_window == null:
		channel_window = ChannelWindow.create()
		channel_window.visible = false
		_windows.add_child(channel_window)
		channel_window.close_requested.connect(close_channel_window)
		_track_escape(channel_window, close_channel_window)
	channel_window.visible = true
	channel_window.show_channels(world_id, channels, current)
	_windows.move_child(channel_window, -1)
	return channel_window


func close_channel_window() -> void:
	if channel_window != null and channel_window.visible:
		channel_window.visible = false


func is_modal_open() -> bool:
	for index: int in range(_modals.size() - 1, -1, -1):
		if not is_instance_valid(_modals[index]) or _modals[index].is_queued_for_deletion():
			_modals.remove_at(index)
	return not _modals.is_empty()


func is_npc_dialog_open() -> bool:
	return is_instance_valid(npc_dialog) and not npc_dialog.is_queued_for_deletion()


## Closes the NPC dialog without answering (a map change).
func close_npc_dialog() -> void:
	if is_instance_valid(npc_dialog):
		npc_dialog.queue_free()
	npc_dialog = null


## Plays a field effect screen ([param shown], Map/Effect.img) once at the screen center + (0, −40), under the buff
## icons (field.md "Field effects and KPQ" 1).
func play_screen_effect(shown: SpriteAnimationData) -> void:
	if shown == null:
		return
	var effect: OneShotEffect = OneShotEffect.play(
		_overlay_layer,
		shown,
		(_root.size / 2.0).floor() + SCREEN_EFFECT_SHIFT,
	)
	if effect != null:
		_overlay_layer.move_child(effect, buff_tray.get_index())


## Puts [param dialog] centered over a screen-wide blocker that takes the mouse until the dialog closes.
## Shows [param dialog] modal, centered over a click blocker.
func show_modal(dialog: Control) -> void:
	_show_modal(dialog)


func _show_modal(dialog: Control) -> void:
	# Any notice or Yes / No ends Picture Mode.
	set_picture_mode(false)
	# A notice or yes / no dialog plays DlgNotice (audio.md 11).
	if dialog is NoticeDialog:
		Sfx.play(_root, "UI/DlgNotice")
	var blocker := Control.new()
	blocker.mouse_filter = Control.MOUSE_FILTER_STOP
	blocker.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal_layer.add_child(blocker)
	_modals.append(blocker)
	blocker.add_child(dialog)
	var center: Callable = func() -> void:
		dialog.position = ((blocker.size - dialog.size) / 2.0).floor()
	blocker.resized.connect(center)
	center.call()
	dialog.tree_exited.connect(blocker.queue_free)


## Every child of the HUD's layers, and the Popups layer itself (what Picture Mode and the Cash Shop hide).
func _get_layer_items(with_popups: bool = false) -> Array[CanvasItem]:
	var items: Array[CanvasItem] = []
	for holder: Control in [_overlay_layer, _bar_layer, _windows, _notices, _modal_layer, _menus]:
		for child: Node in holder.get_children():
			var item := child as CanvasItem
			if item != null:
				items.append(item)
	if with_popups:
		items.append(_popups)
	return items


## Shows the field timer (one at a time), [param seconds] long on the clock [param get_now] (field ms).
func show_field_timer(seconds: int, get_now: Callable) -> void:
	remove_field_timer()
	field_timer = FieldTimer.create()
	field_timer.get_now = get_now
	_overlay_layer.add_child(field_timer)
	_overlay_layer.move_child(field_timer, 0)
	field_timer.start(seconds)


func remove_field_timer() -> void:
	if field_timer != null:
		field_timer.queue_free()
		field_timer = null


## Adds the quest helper (open, collapsed while empty).
func add_quest_helper(quests: ClientQuests) -> void:
	quest_helper = QuestHelper.create(quests)
	_windows.add_child(quest_helper)
	_track_placement(quest_helper, WindowPlacement.Id.QUEST_HELPER)
	quest_helper.message_posted.connect(
		func(text: String, type: int) -> void:
			chat_log.add_line(text, type),
	)
	quest_helper.detail_requested.connect(open_quest_detail)
	if quest_window != null:
		quest_window.in_helper = func(quest_id: int) -> bool:
			return quest_id in quest_helper.listed
		quest_window.can_add_to_helper = quest_helper.is_checkable
		quest_window.info_window.tool_tip_layer = _popups
		quest_helper.changed.connect(
			func() -> void:
				quest_window.redraw()
				quest_window.info_window.refresh_buttons(),
		)
		quest_window.helper_toggled.connect(
			func(quest_id: int) -> void:
				if quest_id in quest_helper.listed:
					quest_helper.remove_quest(quest_id)
				else:
					quest_helper.add_quest(quest_id, false),
		)
		quest_window.info_window.can_add_to_helper = quest_helper.can_add
		quest_window.info_window.helper_full = func() -> bool:
			return quest_helper.listed.size() >= QuestHelper.MAX_QUESTS
		quest_window.info_window.helper_requested.connect(
			func(quest_id: int) -> void:
				quest_helper.add_quest(quest_id, false),
		)


## Opens quest [param quest_id]'s detail in the quest window; when it already shows, closes the quest window.
func open_quest_detail(quest_id: int) -> void:
	if quest_window == null:
		return
	var info: QuestInfoWindow = quest_window.info_window
	if quest_window.visible and info.visible and info.quest != null and info.quest.id == quest_id:
		toggle_quest_window()
		return
	if not quest_window.visible:
		toggle_quest_window()
	quest_window.show_quest_detail(quest_id)


## Opens the world map on the current map's image (or closes it). A map on no image shows SP 170 instead
## (ui-windows.md "World map" 39); opening plays MenuUp and WorldmapOpen, closing MenuDown and WorldmapClose.
func toggle_world_map() -> void:
	if world_map != null and world_map.visible:
		world_map.visible = false
		Sfx.play(_root, "UI/WorldmapClose")
		return
	var image: String = WorldMapWindow.find_image(int(get_map_id.call()))
	if image.is_empty():
		show_notice(NOT_ON_WORLD_MAP)
		return
	if world_map == null:
		world_map = WorldMapWindow.create()
		# Made hidden, so its first open counts as one (MenuUp, the Esc stack; Phase 3 audit AUD-04).
		world_map.visible = false
		_windows.add_child(world_map)
		_track_escape(world_map, toggle_world_map)
		world_map.close_requested.connect(toggle_world_map)
		_track_placement(world_map, WindowPlacement.Id.WORLD_MAP)
	world_map.show_map(image, int(get_map_id.call()))
	# The Menu / Shortcut popups and tooltips stay above it (Phase 3 audit HLT-02): they're in a higher layer.
	_windows.move_child(world_map, -1)
	Sfx.play(_root, "UI/WorldmapOpen")


## An open world map follows a map change.
func refresh_world_map() -> void:
	if world_map == null or not world_map.visible:
		return
	var image: String = WorldMapWindow.find_image(int(get_map_id.call()))
	if image.is_empty():
		world_map.visible = false
	else:
		world_map.show_map(image, int(get_map_id.call()))


## Shows the Party HP window with [param rows] ([member PartyHpWindow.rows]), or hides it when empty.
func show_party_hp(rows: Array[Dictionary]) -> void:
	if rows.is_empty() or not show_party_hp_window:
		if party_hp_window != null:
			party_hp_window.visible = false
		return
	if party_hp_window == null:
		party_hp_window = PartyHpWindow.create()
		party_hp_window.name = &"PartyHP"
		_windows.add_child(party_hp_window)
		WindowPlacement.register(party_hp_window)
	party_hp_window.visible = true
	party_hp_window.set_rows(rows)


## The Buddy / Party keys and the Shortcut menu's Comm / Party entries (ui-windows.md 51): closed → open on
## [param tab]; open on another tab → that tab, in front; open on that tab → closed.
func toggle_user_list(tab: UserListWindow.Tab) -> void:
	if user_list_window == null:
		user_list_window = UserListWindow.create()
		user_list_window.visible = false
		user_list_window.party_client = party_client
		user_list_window.buddy_client = buddy_client
		var buddy_tab: BuddyTab = user_list_window.get_node(UserListWindow.BUDDY)
		var blacklist_tab: BlacklistTab = user_list_window.get_node(UserListWindow.BLACKLIST)
		buddy_tab.buddy_client = buddy_client
		buddy_tab.hud = self
		buddy_tab.get_map_name = get_map_name
		buddy_tab.whisper = whisper_to
		buddy_tab.invite = invite_to_party
		blacklist_tab.buddy_client = buddy_client
		blacklist_tab.hud = self
		user_list_window.own_id = get_character_id
		user_list_window.show_hp = show_party_hp_window
		user_list_window.position = USER_LIST_POSITION
		_windows.add_child(user_list_window)
		user_list_window.close_requested.connect(
			func() -> void:
				user_list_window.visible = false,
		)
		user_list_window.show_hp_toggled.connect(
			func(shown: bool) -> void:
				show_party_hp_window = shown
				party_view_changed.emit(),
		)
		_track_placement(user_list_window, WindowPlacement.Id.USER_LIST)
		_track_escape(
			user_list_window,
			func() -> void:
				user_list_window.visible = false,
		)
	if user_list_window.visible and user_list_window.tab == tab:
		user_list_window.visible = false
		return
	user_list_window.select_tab(tab)
	user_list_window.visible = true
	_windows.move_child(user_list_window, -1)


## Redraws the user list's party tab (the party changed).
func refresh_user_list() -> void:
	if user_list_window != null:
		user_list_window.refresh()


## Adds the minimap (its map set by the field on each map).
func add_minimap() -> void:
	minimap = MinimapWindow.create()
	_windows.add_child(minimap)
	_track_placement(minimap, WindowPlacement.Id.MINIMAP)


## Adds the quest list window (hidden), opened by the Quest key.
func add_quest_window(quests: ClientQuests) -> void:
	quest_window = QuestWindow.create(quests)
	quest_window.visible = false
	_windows.add_child(quest_window)
	quest_window.close_requested.connect(toggle_quest_window)
	_track_placement(quest_window, WindowPlacement.Id.QUEST)
	_track_escape(quest_window, toggle_quest_window)


## Shows or hides the quest window, in front of the other windows.
func toggle_quest_window() -> void:
	if quest_window == null:
		return
	quest_window.visible = not quest_window.visible
	if quest_window.visible:
		quest_window.refresh()
		_windows.move_child(quest_window, -1)


## Shows or hides the inventory window, in front of the other windows.
func toggle_item_window() -> void:
	if item_window == null:
		return
	item_window.visible = not item_window.visible
	if item_window.visible:
		item_window.refresh()
		_windows.move_child(item_window, -1)


## Closes every window that Esc would close, one after another (a map's "close all windows on entry" limit).
func close_all_windows() -> void:
	while not _escape_stack.is_empty():
		var top: Control = _escape_stack[-1]
		# MapleChat stays: its close asks before leaving the room (assumed). A trade ends with the map anyway.
		if not top is MapleChatWindow:
			_escape_close[top].call()
		_escape_stack.erase(top)


## Esc: a carried binding or skill goes back where it came from (live), then the most recently opened window still
## open closes the way its X does; false when none is open (Esc then runs its own binding).
func close_top_window() -> bool:
	# The shop or storage closes the way its Exit does.
	if is_trade_window_open():
		trade_window.emit_signal(&"close_requested")
		return true
	if key_binding_window != null:
		key_binding_window.put_back_held()
	if KeyDrag.is_carrying():
		KeyDrag.end()
	if _escape_stack.is_empty():
		# In the Cash Shop, Esc asks to leave (login-and-channels.md "Cash Shop" 5).
		if is_instance_valid(cash_shop_stage) and cash_shop_escape.is_valid() and _modals.is_empty():
			cash_shop_escape.call()
			return true
		return false
	_escape_close[_escape_stack[-1]].call()
	return true


## The controller (ui.md "Controller"): its buttons run through the key router; Confirm clicks over a window or
## with an item held, else confirms the open dialog; Cancel right-clicks a filled item slot; LB / RB cycle the top
## window's tabs.
func _add_controller() -> void:
	controller.name = "Controller"
	controller.key_router = key_router
	# A modal's full-screen blocker isn't a window: over it, Confirm confirms the dialog (audit P56-11).
	controller.is_over_window = func() -> bool:
		var hovered: Control = get_viewport().gui_get_hovered_control()
		return hovered != null and not hovered in _modals
	controller.is_holding_item = func() -> bool:
		return (
			KeyDrag.is_carrying() or (item_window != null and not item_window.get_held().is_empty())
			or (equipment_window != null and not equipment_window.get_held().is_empty())
		)
	controller.is_over_filled_slot = func() -> bool:
		var hovered: Control = get_viewport().gui_get_hovered_control()
		return (
			hovered != null and hovered.has_method(&"get_cursor_state")
			and int(hovered.call(&"get_cursor_state", hovered.get_local_mouse_position())) == GameCursor.ITEM_SLOT
		)
	controller.has_dialog = func() -> bool:
		return is_modal_open() or is_npc_dialog_open()
	controller.get_cursor_state = func() -> int:
		var scaler: ScreenScalerNode = ScreenScalerNode.of(self)
		var cursor: GameCursor = scaler.cursor if scaler != null else null
		return cursor.state if cursor != null else GameCursor.NORMAL
	# The top window's tabs: a modal's dialog first (the Options window opens as one; audit P56-11), else the Esc
	# stack's.
	controller.cycle_tab = func(step: int) -> bool:
		var top: Node = null
		if not _modals.is_empty() and is_instance_valid(_modals[-1]) and (_modals[-1] as Node).get_child_count() > 0:
			top = (_modals[-1] as Node).get_child(0)
		elif not _escape_stack.is_empty():
			top = _escape_stack[-1]
		if top == null or not top.has_method(&"cycle_tab"):
			return false
		top.call(&"cycle_tab", step)
		return true
	add_child(controller)
	controller.mode_changed.connect(
		func(_on: bool) -> void:
			_show_pad_style(),
	)
	controller.layer_changed.connect(
		func(_layer: int) -> void:
			_show_pad_style(),
	)
	# CW re-checks every update; a pad plugged in or out changes "Always Cross-Style" at once (audit OPT-10).
	Input.joy_connection_changed.connect(
		func(_device: int, _connected: bool) -> void:
			_show_pad_style(),
	)
	GameOptions.get_options().applied.connect(_show_pad_style)


## The quick slot's style (ui.md "Controller" 6): cross with a pad active (connected, Enable Controller Support on)
## and D-Pad Slots Always Cross-Style, or D-Pad Slots not Always Standard in controller mode; the trigger layer's
## bindings in it.
func _show_pad_style() -> void:
	if quick_slot == null:
		return
	var slots: int = GameOptions.get_options().get_value(GameOptions.DPAD_SLOTS)
	var active: bool = GameOptions.get_options().is_on(GameOptions.CONTROLLER) and controller.is_pad_connected()
	var cross: bool = active and (slots == DPAD_CROSS or (slots != DPAD_STANDARD and controller.controller_mode))
	quick_slot.show_pad(cross, controller.layer)


## Puts [param window] on Esc's stack each time it shows (closed by [param close]) and takes it off when it hides.
func _track_escape(window: Control, close: Callable) -> void:
	_escape_close[window] = close
	window.visibility_changed.connect(
		func() -> void:
			_escape_stack.erase(window)
			# Opening a window plays MenuUp, closing it MenuDown (audio.md 11).
			Sfx.play(_root, "UI/MenuUp" if window.visible else "UI/MenuDown")
			if window.visible:
				_escape_stack.append(window),
	)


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
			_toggle_mute()
		KeyMapData.MENU_CHAT_ALL, KeyMapData.MENU_CHAT_PARTY, KeyMapData.MENU_CHAT_BUDDY:
			# No prefix and no party or buddy check (ui-windows.md "Menu functions in detail").
			if status_bar != null:
				status_bar.chat_input.select_target(CHAT_TARGETS[id])
		KeyMapData.MENU_CHAT_WHISPER:
			whisper_wanted.emit()
		KeyMapData.MENU_CASH_SHOP:
			cash_shop_wanted.emit()
		KeyMapData.MENU_SCREENSHOT:
			screenshots.press(Time.get_ticks_msec())
		KeyMapData.MENU_ITEM:
			toggle_item_window()
		KeyMapData.MENU_EQUIP:
			toggle_equipment_window()
		KeyMapData.MENU_ABILITY:
			toggle_stat_window()
		KeyMapData.MENU_SKILL:
			toggle_skill_window()
		KeyMapData.MENU_SET_KEY:
			toggle_key_binding_window()
		KeyMapData.MENU_QUEST:
			toggle_quest_window()
		KeyMapData.MENU_CHANNEL:
			channel_window_wanted.emit()
		KeyMapData.MENU_BUDDY:
			toggle_user_list(UserListWindow.Tab.BUDDY)
		KeyMapData.MENU_PARTY:
			toggle_user_list(UserListWindow.Tab.PARTY)
		KeyMapData.MENU_MAPLE_CHAT:
			maple_chat_wanted.emit()
		KeyMapData.MENU_MAILBOX:
			mailbox_wanted.emit()
		KeyMapData.MENU_CRAFTING:
			crafting_wanted.emit()
		KeyMapData.MENU_WORLD_MAP:
			toggle_world_map()
		KeyMapData.MENU_MINIMAP:
			if minimap != null:
				minimap.cycle_state()
		KeyMapData.MENU_QUICK_SLOT:
			if quick_slot != null:
				quick_slot.toggle()
		KeyMapData.MENU_CHAT_EXPAND:
			if status_bar != null:
				status_bar.set_chat_expanded(not status_bar.chat_expanded)
		KeyMapData.MENU_KEYSET_1, KeyMapData.MENU_KEYSET_2, KeyMapData.MENU_KEYSET_3:
			preset_wanted.emit(id - KeyMapData.MENU_KEYSET_1)
		KeyMapData.MENU_SHORTCUT:
			if status_bar != null:
				status_bar.submenu.toggle("shortcut")
		KeyMapData.MENU_MENU:
			if status_bar != null:
				status_bar.submenu.toggle("menu")


## Starts or ends Picture Mode: starting it shows SP 4920 / 4921 in the chat log (M on where they show).
## Starts or ends Picture Mode: every window and bar hides (the world overlay's effects stay, being the field's),
## and starting it shows SP 4917 then 4918 as screen messages.
func set_picture_mode(on: bool) -> void:
	if on == picture_mode:
		return
	picture_mode = on
	GameCursor.hidden = on
	if on:
		_picture_hidden.clear()
		for item: CanvasItem in _get_layer_items(true):
			# The screen messages stay, quest progress notices included (they share CW's screen-message slots).
			if (
				item.visible and item != world_overlay and item != _screen_message
				and item != weather_view and item != quest_notices
			):
				item.visible = false
				_picture_hidden.append(item)
		show_screen_messages([PICTURE_MODE_RULES, PICTURE_MODE_END])
	else:
		for item: CanvasItem in _picture_hidden:
			if is_instance_valid(item):
				item.visible = true
		_picture_hidden.clear()
		# The lines end with it (M).
		_screen_queue.clear()
		_show_next_screen_message()
	picture_mode_changed.emit(on)


## The map's weather item [param item_id] starts (replacing any) with [param character_name]'s [param text]: the
## particles, the floating notice for [param seconds] and the chat line "name : text" (type 31); item 0 ends it.
func show_weather(item_id: int, character_name: String, text: String, seconds: int) -> void:
	if item_id == 0:
		weather_view.stop()
		float_notice.hide_notice()
		return
	var item: ItemData = Assets.item(item_id)
	weather_started_ms = Time.get_ticks_msec()
	weather_view.start(item)
	if item == null:
		return
	if seconds > 0:
		float_notice.show_text(
			WeatherItems.get_message(item, character_name, text),
			int(item.info.get("floatType", 0)),
			seconds,
			_root.size.x,
		)
	chat_log.add_line("%s : %s" % [character_name, text], ChatType.WEATHER)


## A map change drops the old map's weather at once.
func clear_weather() -> void:
	weather_view.start(null)
	float_notice.hide_notice()


## Shows [param lines] as screen messages, one after another.
func show_screen_messages(lines: Array[String]) -> void:
	var idle: bool = _screen_message.text.is_empty()
	_screen_queue.append_array(lines)
	if idle:
		_show_next_screen_message()


func _show_next_screen_message() -> void:
	_screen_serial += 1
	_screen_message.text = "" if _screen_queue.is_empty() else _screen_queue.pop_front()
	_screen_message.visible = not _screen_message.text.is_empty()
	if not _screen_message.visible:
		return
	# Loaded here: the HUD is made before the field picks its asset root.
	var font_size: int = SCREEN_MESSAGE_SMALL_SIZE if _root.size.x < SCREEN_MESSAGE_SMALL_WIDTH else SCREEN_MESSAGE_SIZE
	_screen_message.font = Assets.ui_font(font_size, true)
	_screen_message.font_size = font_size
	var font: Font = _screen_message.font
	var width: float = (
		font.get_string_size(_screen_message.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		if font != null
		else 0.0
	)
	_screen_message.size = Vector2(width, font_size)
	_place_screen_message()
	_notices.move_child(_screen_message, -1)
	_screen_message.modulate.a = 1.0
	var fade: Tween = _screen_message.create_tween()
	fade.tween_interval(SCREEN_MESSAGE_HOLD_MS / 1000.0)
	fade.tween_property(_screen_message, ^"modulate:a", 0.0, SCREEN_MESSAGE_FADE_MS / 1000.0)
	var serial: int = _screen_serial
	get_tree().create_timer(SCREEN_MESSAGE_MS / 1000.0).timeout.connect(
		func() -> void:
			if serial == _screen_serial:
				_show_next_screen_message(),
	)


## Centers the screen message across the screen, its glyph tops at [constant SCREEN_MESSAGE_TOP].
func _place_screen_message() -> void:
	_screen_message.position = Vector2(
		floorf((_root.size.x - _screen_message.size.x) / 2.0),
		SCREEN_MESSAGE_TOP - SCREEN_MESSAGE_GLYPH_TOP,
	)


## The Mute key: the master mute, saved; un-muting it while every channel stays muted says so (SP 5325).
func _toggle_mute() -> void:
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
		chat_log.add_line(ALL_MUTED, ChatType.SYSTEM)


## A click anywhere but a key target ends a skill carry (the carried item ends with its inventory hold).
func _input(event: InputEvent) -> void:
	# Picture Mode ignores the mouse (a click doesn't end it either).
	if picture_mode and event is InputEventMouseButton:
		get_viewport().set_input_as_handled()
		return
	var button := event as InputEventMouseButton
	if button != null and button.pressed and button.button_index == MOUSE_BUTTON_RIGHT:
		_hide_item_link()
	if button == null or not button.pressed or button.button_index != MOUSE_BUTTON_LEFT:
		return
	if not KeyDrag.is_carrying() or int(KeyDrag.binding[0]) != KeyMapData.Type.SKILL and not KeyDrag.from_key:
		return
	var hovered: Control = get_viewport().gui_get_hovered_control()
	for window: Control in [key_binding_window, quick_slot, skill_window]:
		if hovered != null and window != null and (window == hovered or window.is_ancestor_of(hovered)):
			return
	KeyDrag.end()


func _process(_delta: float) -> void:
	if not _link_tips.is_empty():
		var chat_shown: bool = status_bar != null and status_bar.is_visible_in_tree()
		if not chat_shown or _root.get_local_mouse_position().distance_to(_link_pressed_at) >= LINK_TIP_CLOSE_DISTANCE:
			_hide_item_link()
	var carrying_skill: bool = (
		KeyDrag.is_carrying() and (int(KeyDrag.binding[0]) == KeyMapData.Type.SKILL or KeyDrag.from_key)
	)
	_carried_icon.visible = carrying_skill
	if carrying_skill:
		_carried_icon.binding = KeyDrag.binding
		_carried_icon.position = _root.get_local_mouse_position() - KeySlot.SIZE / 2.0


## Places [member world_overlay] by this frame's world transform.
func _update_world_overlay() -> void:
	if get_world_transform.is_valid() and is_inside_tree():
		world_overlay.transform = _root.get_global_transform_with_canvas().affine_inverse() * get_world_transform.call()


# The overlay updates after every node's _process (the camera's too), right before drawing, so it follows this
# frame's camera (Phase 3 check VER-05).
func _enter_tree() -> void:
	if not RenderingServer.frame_pre_draw.is_connected(_update_world_overlay):
		RenderingServer.frame_pre_draw.connect(_update_world_overlay)


func _exit_tree() -> void:
	if RenderingServer.frame_pre_draw.is_connected(_update_world_overlay):
		RenderingServer.frame_pre_draw.disconnect(_update_world_overlay)


func _ready() -> void:
	_carried_icon.name = "CarriedIcon"
	_carried_icon.modulate.a = 0.5
	_carried_icon.visible = false
	_popups.add_child(_carried_icon)
	key_router.name = "KeyRouter"
	key_router.menu_handler = run_menu_function
	key_router.escape_handler = func() -> bool:
		# Esc ends Picture Mode, and nothing else happens.
		if picture_mode:
			set_picture_mode(false)
			return true
		return close_top_window()
	key_router.quiet = func() -> bool:
		return picture_mode
	add_child(key_router)
	screenshots.name = "Screenshots"
	screenshots.refused.connect(
		func(text: String) -> void:
			chat_log.add_line(text, ChatType.SYSTEM),
	)
	add_child(screenshots)
	_add_controller()
	get_viewport().size_changed.connect(_fit)
	# A UI Size change keeps the window's size (ui.md 14).
	var scaler: ScreenScalerNode = ScreenScalerNode.of(self)
	if scaler != null:
		scaler.resolution_changed.connect(_fit)
	_fit()
	# Every button sounds (audio.md 10); the hook stays after the login stage leaves.
	UiSounds.watch(get_tree())


## Gives [param node], when it's a button, the UI sounds (kept for field/house_selection_panel.gd; [UiSounds] hooks
## every button added to the tree).
static func add_button_sounds(node: Node) -> void:
	UiSounds.add_to(node)


## Saves [param window]'s position as window [param id]'s for each resolution when it closes (and on exit and
## before a resolution change), and puts it at the saved one when it is first shown at a resolution (after its own
## first placement; ui.md 10-11). Other windows snap to it.
func _track_placement(window: Control, id: int) -> void:
	_placement_ids[window] = id
	WindowPlacement.register(window)
	window.visibility_changed.connect(
		func() -> void:
			if not window.visible:
				_save_placement(window, _root.size)
			elif not _restored.has(window):
				_restore_placement.call_deferred(window),
	)
	if window.visible:
		_restore_placement.call_deferred(window)


## Puts [param window] at its saved position for the current resolution, if it has one (else it keeps its own).
func _restore_placement(window: Control) -> void:
	if not is_instance_valid(window) or _restored.has(window):
		return
	var saved: Variant = WindowPlacement.load_saved(_placement_ids[window], _root.size)
	var maple_window := window as MapleWindow
	if saved != null:
		# The window's own first placement must not run again over it.
		if maple_window != null:
			maple_window.placed = true
		window.position = saved
	# A window's saved option (the quest helper's collapsed state, uiOpt13; the minimap's state, uiOpt4).
	if maple_window != null:
		maple_window.apply_saved_option(WindowPlacement.load_option(_placement_ids[window], _root.size, null))
	_restored[window] = true


## Saves [param window]'s position for the [param screen] resolution as it closes (ui.md 10): every window shown at
## this resolution, except one still at its cascade default (rule 11's table).
func _save_placement(window: Control, screen: Vector2) -> void:
	if not is_instance_valid(window) or not _restored.has(window):
		return
	var id: int = _placement_ids[window]
	if window.position != WindowPlacement.get_cascade_default(id, screen):
		WindowPlacement.save(id, window.position, screen)


## The open windows' positions are saved when the game closes (the client writes them on exit).
func _notification(what: int) -> void:
	if what == NOTIFICATION_SCENE_INSTANTIATED:
		_take_layers()
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		# Logging out writes the quest helper once more, without its unfinished automatic entries.
		if is_instance_valid(quest_helper):
			quest_helper.save(true)
		for window: Control in _restored.keys():
			if is_instance_valid(window) and window.visible:
				_save_placement(window, _root.size)


## Sizes the HUD to the window at the UI scale and anchors the status bar bottom-center.
func _fit() -> void:
	var window_size := Vector2(get_viewport().get_visible_rect().size)
	var ui_scale: float = ScreenResolution.get_ui_scale(window_size)
	scale = Vector2(ui_scale, ui_scale)
	# "Default Ratio (Filter Applied)" stretches the frame smoothly, point-sampled at a whole multiple (ui-windows.md
	# 73d); "Default Ratio" draws it crisp.
	var filtered: bool = (
		ScreenResolution.ui_size == ScreenResolution.UiSize.DEFAULT_FILTERED
		and not is_equal_approx(ui_scale, roundf(ui_scale))
	)
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if filtered else CanvasItem.TEXTURE_FILTER_NEAREST
	var old_screen: Vector2 = _root.size
	# Open windows are saved for the old resolution before it changes (ui.md 10).
	if old_screen != window_size / ui_scale and old_screen != Vector2.ZERO:
		for window: Control in _restored.keys():
			if is_instance_valid(window) and window.visible:
				_save_placement(window, old_screen)
	_root.size = window_size / ui_scale
	buff_tray.size = _root.size
	weather_view.size = _root.size
	# The layers span the HUD (anchored), so tooltips placed in Popups can be kept on screen.
	var bar_top: float = _root.size.y - StatusBar.SIZE.y
	if status_bar != null:
		status_bar.update_resolution()
		status_bar.position = Vector2(floorf((_root.size.x - status_bar.size.x) / 2.0), bar_top)
		if quick_slot != null:
			quick_slot.place(status_bar.position)
	side_messages.position = _root.size - MESSAGES_FROM_CORNER
	_place_screen_message()
	_place_cash_shop()
	# A new resolution has positions of its own: shown windows take theirs now, hidden ones when next shown.
	if old_screen == _root.size:
		return
	var old_restored: Array[Control] = _restored.keys()
	_restored.clear()
	for window: Control in old_restored:
		if is_instance_valid(window) and window.visible:
			_restore_placement.call_deferred(window)
