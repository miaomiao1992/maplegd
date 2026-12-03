## The in-game HUD over the field: the status bar (bottom-center) and the side messages above its right end. It is
## laid out in the logical screen's pixels and drawn at the UI scale (decomp/spec/ui.md 13-14: 1.0, or 2.0 once the
## window is at least 1440 px tall), over the world view's rect and never into the letterbox bars.
##
## Its scene (hud.tscn, made with [method create]; canvas layer 10, above the world view and the field's own
## layers) holds fixed layers under Root, drawn in this order: FieldOverlay (the field timer, side messages, weather,
## field effect screens, buff icons, floating notice, quest progress lines and the world overlay), StatusBarSlot (the
## quick slot behind the status bar), Windows (the windows, rooms, the ticker, the Cash Shop), Notices (fade notices
## and the screen message), Modals (the modal dialogs' blockers), Menus (right-click menus) and Popups (the Menu /
## Shortcut submenus, tooltips and the carried icon). Within a layer the latest opened or raised draws on top.
class_name Hud
extends CanvasLayer

# The HUD's components (MenuActions, HudWindows) and the user list's tabs emit these.
@warning_ignore_start("unused_signal")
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
## Whisper [param name_text] (the buddy list's whisper, its double-click and menu).
signal whisper_requested(name_text: String)
## Invite [param name_text] to the party (the buddy menu's Party, Character Info's party button).
signal party_invite_requested(name_text: String)
## Character Info of [param character_id] (the buddy menu's INFO; the server answers for the same map).
signal info_requested(character_id: int)
## Esc in the Cash Shop with no dialog open: ask to leave (login-and-channels.md "Cash Shop" 5).
signal cash_shop_leave_requested
@warning_ignore_restore("unused_signal")

## Field effect screens play this far from the screen center.
const SCREEN_EFFECT_SHIFT := Vector2(0, -40)
## The side messages' strips: their top-left is this far from the screen's bottom-right corner (decomp/spec/ui.md 61:
## strip 0 at (W − 346, H − 235)).
const MESSAGES_FROM_CORNER := Vector2(346, 235)
## The saved scene with the HUD's layers.
const SCENE_PATH: String = "res://ui/hud.tscn"
## The scrolling notice's text ("" for none); kept across maps (the HUD is made again on each).
static var ticker_text: String = ""

# The HUD's own parts.
var status_bar: StatusBar
## Turns key presses into actions, menus, skills and items by the character's key map.
var key_router := KeyRouter.new()
## The chat log, kept from map to map.
var chat_log := ChatLog.new()
var side_messages := SideMessages.create()
## The buff icons (top-right, behind the windows).
var buff_tray := BuffTray.new()
## The map's item weather and its floating notice.
var weather_view := WeatherView.new()
var float_notice := FloatNotice.new()
## The quest progress lines over the field ("Maple Leaf 2 / 30").
var quest_notices := QuestProgressNotices.new()
## When the shown weather started (Time.get_ticks_msec; a new one waits 2000 ms).
var weather_started_ms: int = -WeatherItems.START_GAP_MS
## World-coordinate effects drawn over the whole world and the buff icons, under popups and windows: your own
## level-up (map-rendering.md 13b, raw z 0). Its transform follows [member get_world_transform].
var world_overlay := Node2D.new()
## The client's one exclusive request gate (the inventory and the revive window share it).
var exclusive_gate := ExclusiveGate.new()
## The screenshot key's shots.
var screenshots := Screenshots.new()
## The game controller (Options → controller).
var controller := ControllerInput.new()

# Set by the field.
## Whether the current map forces its resolution (the Options window then refuses a new one, SP 4691).
var is_resolution_locked: Callable = func() -> bool:
	return false
## The current map (for the world map), set by the field.
var get_map_id: Callable = func() -> int:
	return 0
## The current map's name (set by the field; the buddy list shows it).
var get_map_name: Callable = func() -> String:
	return ""
## The local character's id (set by the field).
var get_character_id: Callable = func() -> int:
	return 0
## The character's look (set by the field; the equipment window's Beauty tab names it).
var look_source: Callable = func() -> Array:
	return []
## Maps world canvas coordinates to window pixels (the camera, the world view's scale and its letterbox bars);
## set by the field.
var get_world_transform: Callable
## The party, for the user list (set by the field).
var party_client: PartyClient
## The buddy list and blacklist, for the user list (set by the field).
var buddy_client: BuddyClient
## The character's items and stats the link tooltip compares with (set by the field).
var inventory_view: Dictionary:
	get:
		return cursor_followers.inventory_view
	set(value):
		cursor_followers.inventory_view = value
var character_stats: CharacterStats:
	get:
		return cursor_followers.character_stats
	set(value):
		cursor_followers.character_stats = value

# The components (see each class).
## The windows: adding, toggling and raising them ([HudWindows]).
var windows: HudWindows
## The modal dialogs (notices, Yes / No, prompts, NPC dialogs) and the revive window.
var dialogs: DialogHost
## Esc's stack of open windows ([EscapeStack]).
var escape_stack: EscapeStack
## The windows' saved positions ([PlacementTracker]).
var placement: PlacementTracker
## The shop and storage window, the Cash Shop, the right-click menus and the dev tools ([RoomHost]).
var rooms: RoomHost
## The fade notices, the ticker and the field timer ([FadeNoticeStack]).
var fade_notices: FadeNoticeStack
## The menu functions, Picture Mode, Mute, screenshots and the controller ([MenuActions]).
var menu_actions: MenuActions
## The screen message lines ([ScreenMessages]).
var screen_messages: ScreenMessages
## The carried skill icon and the item link tooltip at the cursor ([CursorFollowers]).
var cursor_followers: CursorFollowers

# Read-only views of the components' windows and state.
var item_window: ItemWindow:
	get:
		return windows.item_window
var equipment_window: EquipmentWindow:
	get:
		return windows.equipment_window
var stat_window: StatWindow:
	get:
		return windows.stat_window
var skill_window: SkillWindow:
	get:
		return windows.skill_window
var key_binding_window: KeyBindingWindow:
	get:
		return windows.key_binding_window
var quick_slot: QuickSlotWindow:
	get:
		return windows.quick_slot
var quick_slot_keys_dialog: QuickSlotKeysDialog:
	get:
		return windows.quick_slot_keys_dialog
var quest_window: QuestWindow:
	get:
		return windows.quest_window
var quest_helper: QuestHelper:
	get:
		return windows.quest_helper
var minimap: MinimapWindow:
	get:
		return windows.minimap
var world_map: WorldMapWindow:
	get:
		return windows.world_map
var channel_window: ChannelWindow:
	get:
		return windows.channel_window
var options_window: OptionsWindow:
	get:
		return windows.options_window
## The Party HP window, shown while the character is in a party and Display HP is on (the default).
var party_hp_window: PartyHpWindow:
	get:
		return windows.party_hp_window
## The User List window (Buddy / Party / Blacklist tabs), made on first use.
var user_list_window: UserListWindow:
	get:
		return windows.user_list_window
## The Character Info window, made on first use.
var character_info_window: CharacterInfoWindow:
	get:
		return windows.character_info_window
## The citizenship window opened from Character Info (made on first use).
var citizenship_info_window: CitizenshipInfoWindow:
	get:
		return windows.citizenship_info_window
## Whether the Party HP window shows (the user list's Display HP box; saved as ShowPartyHP in CW).
var show_party_hp_window: bool:
	get:
		return windows.show_party_hp_window
## The NPC script dialog showing, if any.
var npc_dialog: NpcDialog:
	get:
		return dialogs.npc_dialog
## The revive window while it shows ([method show_revive]).
var revive_window: ReviveWindow:
	get:
		return dialogs.revive_window
## The open NPC shop or storage window, if any (one unique dialog at a time).
var trade_window: Control:
	get:
		return rooms.trade_window
## The Cash Shop stage while it shows ([method show_cash_shop]).
var cash_shop_stage: CashShopStage:
	get:
		return rooms.cash_shop_stage
## The field timer while one runs ([method show_field_timer]).
var field_timer: FieldTimer:
	get:
		return fade_notices.field_timer
## Picture Mode (key function 48): all UI and the cursor hidden, only the field shows ([MenuActions]).
var picture_mode: bool:
	get:
		return menu_actions.picture_mode

## The HUD's root (sized to the window at the UI scale) and its layers (see the class doc).
var _root: Control
var _overlay_layer: Control
var _bar_layer: Control
var _window_layer: Control
var _notices: Control
var _modal_layer: Control
var _menus: Control
## The status bar's Menu / Shortcut popups and the tooltips, above every window (the Popups layer).
var _popups: Control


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
	_window_layer = _root.get_node(^"Windows")
	_notices = _root.get_node(^"Notices")
	_modal_layer = _root.get_node(^"Modals")
	_menus = _root.get_node(^"Menus")
	_popups = _root.get_node(^"Popups")
	escape_stack = EscapeStack.new(_root)
	placement = PlacementTracker.new(_root)
	windows = HudWindows.new(self, _window_layer, _bar_layer, _popups, _root)
	rooms = RoomHost.new(self, _window_layer, _menus, _popups, _root)
	rooms.holds_released.connect(_release_holds)
	fade_notices = FadeNoticeStack.new(_notices, _window_layer, _overlay_layer, _root)
	cursor_followers = CursorFollowers.new(self, _root, _popups)
	add_child(cursor_followers)
	menu_actions = MenuActions.new(self)
	dialogs = DialogHost.new(_modal_layer, _window_layer, _root)
	dialogs.key_router = key_router
	dialogs.exclusive_gate = exclusive_gate
	dialogs.opening.connect(set_picture_mode.bind(false))
	dialogs.holds_released.connect(_release_holds)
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
	screen_messages = ScreenMessages.new(_notices, _root)


## Adds the status bar for the current client (its saved scene, or built from the converted image).
func add_status_bar() -> void:
	status_bar = StatusBar.create()
	_bar_layer.add_child(status_bar)
	status_bar.chat_log = chat_log
	# The link tooltip closes when the chat log hides.
	status_bar.visibility_changed.connect(cursor_followers.queue_refresh)
	status_bar.submenu.use_layer(_popups)
	menu_actions.connect_status_bar(status_bar)
	if is_inside_tree():
		_fit()


## Adds the inventory window (hidden) showing [param inventory] and the mesos of [param stats]; the status bar's
## Inven button, the Shortcut submenu's Item entry and the I key toggle it.
func add_item_window(inventory: Dictionary[int, Dictionary], stats: CharacterStats) -> void:
	windows.add_item_window(inventory, stats)


## Adds the equipment window (hidden), opened by the Equip key and the Shortcut menu's Equip entry; it and the
## inventory hand held items to each other.
func add_equipment_window(inventory: Dictionary[int, Dictionary]) -> void:
	windows.add_equipment_window(inventory)


## Shows or hides the equipment window, in front of the other windows.
func toggle_equipment_window() -> void:
	windows.toggle_equipment_window()


## Adds the stat window (hidden), opened by the bar's Stat button, the Shortcut menu's Stat entry and the Stat key.
func add_stat_window(stats: CharacterStats, exp_table: ExpTableData) -> void:
	windows.add_stat_window(stats, exp_table)


## Adds the skill window (hidden), opened by the bar's Skill button, the Shortcut menu's Skill entry and the
## Skill key.
func add_skill_window(stats: CharacterStats) -> void:
	windows.add_skill_window(stats)


## Adds the key binding window (hidden), opened by the Set Key function. It edits [member key_router]'s settings.
func add_key_binding_window(inventory: Dictionary[int, Dictionary], stats: CharacterStats) -> void:
	windows.add_key_binding_window(inventory, stats)


## Adds the quick slot behind the status bar ([method HudWindows.add_quick_slot]).
func add_quick_slot(
	inventory: Dictionary[int, Dictionary],
	stats: CharacterStats,
	cooldowns: Dictionary[int, Array] = { },
) -> void:
	windows.add_quick_slot(inventory, stats, cooldowns)
	if is_inside_tree():
		_fit()


## Puts the character's own quick slot settings in place (Enable 3 Rows, hidden), once its options are loaded.
func apply_character_options() -> void:
	windows.apply_character_options()


## Shows the quick slot's bindings again (after a key map change or an inventory change).
func refresh_quick_slot() -> void:
	windows.refresh_quick_slot()


## Opens the key binding window in front of the other windows (on the router's current settings), or closes it the
## way its X does (asking to save changes).
func toggle_key_binding_window() -> void:
	windows.toggle_key_binding_window()


## A job change opens the skill window on the new job's book (ui-drawing.md "Skills": on stat flag 0x20), in
## front of the other windows.
func open_skill_window_on_job() -> void:
	windows.open_skill_window_on_job()


## Shows or hides the skill window, in front of the other windows.
func toggle_skill_window() -> void:
	windows.toggle_skill_window()


## Shows or hides the stat window, in front of the other windows.
func toggle_stat_window() -> void:
	windows.toggle_stat_window()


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
	dialogs.ask_number(prompt, default, low, high, on_value, digits)


## Opens the megaphone dialog (the super's with its whisper box); [param on_text] gets the text and the whisper
## choice.
func ask_megaphone(is_super: bool, on_text: Callable) -> void:
	dialogs.ask_megaphone(is_super, on_text)


## The megaphone sent: its dialog closes (a refused send keeps it open).
func close_megaphone_dialog() -> void:
	dialogs.close_megaphone_dialog()


## Shows the Beauty Album beside the Equipment window (its subWndMargin (2, 0) to the right; items.md 10, M).
func show_beauty_album(window: BeautyAlbumWindow) -> void:
	windows.show_beauty_album(window)


## Shows the Effects Settings window left of the Equipment window ([method HudWindows.show_effect_settings]).
func show_effect_settings(window: EffectSettingsWindow, close: Callable) -> void:
	windows.show_effect_settings(window, close)


## Opens the buddy add dialog, with [param name_text] filled in (the user menu's Friend).
func open_buddy_add(name_text: String = "") -> void:
	windows.open_buddy_add(name_text)


## Opens the blacklist add dialog, with [param name_text] filled in (the user menu's Blacklist).
func open_blacklist_add(name_text: String = "") -> void:
	windows.open_blacklist_add(name_text)


## Shows the linked item of a pressed item megaphone row at the cursor ([method CursorFollowers.show_item_link]).
func show_item_link(link: Dictionary) -> void:
	cursor_followers.show_item_link(link)


## Shows room [param window] centered, on Esc's stack until it closes ([method HudWindows.show_room]).
func show_room(window: Control, on_escape: Callable = Callable()) -> void:
	windows.show_room(window, on_escape)


## Brings [param window] to the front.
func raise_window(window: Control) -> void:
	windows.raise_window(window)


## Whether a window's text edit (MapleChat's input, the Report details) has the keyboard.
func is_text_input_focused() -> bool:
	var focused: Control = _root.get_viewport().gui_get_focus_owner()
	return focused is LineEdit or focused is TextEdit


## Adds the admin dev tools [param window] (hidden; Esc closes it through [param close]).
func add_dev_tools_window(window: Control, close: Callable) -> void:
	rooms.add_dev_tools_window(window, close)


## Shows the scrolling notice [param text] above the windows ("" hides it).
func show_ticker(text: String) -> void:
	ticker_text = text
	fade_notices.show_ticker(text)


## Adds [param overlay] over the HUD's windows (the dev tools' debug readout), passing the mouse through.
func add_overlay(overlay: Control) -> void:
	rooms.add_overlay(overlay)


## Shows the Character Info window for [param info] (made on first use; Esc closes it).
func show_character_info(info: Dictionary, own: bool, fame_blocked: bool, can_invite: bool) -> void:
	windows.show_character_info(info, own, fame_blocked, can_invite)


## Shortcut's Character Info entry ([method HudWindows.toggle_own_character_info]).
func toggle_own_character_info() -> void:
	windows.toggle_own_character_info()


## An open Character Info window of [param character_id] shows its new [param fame].
func update_character_info_fame(character_id: int, fame: int) -> void:
	windows.update_character_info_fame(character_id, fame)


func set_fame_blocked(blocked: bool) -> void:
	windows.set_fame_blocked(blocked)


## Opens a right-click menu of [param items] ([art name, Callable] each) at the window point [param at].
func show_context_menu(items: Array[Array], at: Vector2) -> void:
	rooms.show_context_menu(items, at)


## Opens the user menu (a right-click on another character; ui.md 30) of [param items] at [param at] (the HUD
## window's pixels).
func show_user_menu(items: Array[Array], at: Vector2) -> void:
	rooms.show_user_menu(items, at)


## Opens the Options window (modal, centered; ui-windows.md 73d), one at a time.
func open_options_window() -> void:
	windows.open_options_window()


## Shows [param dialog] modal, centered.
func show_dialog(dialog: Control) -> void:
	dialogs.show_modal(dialog)


## Asks for a name with [param prompt] in a modal [NamePromptDialog]; [param on_name] gets the trimmed entry.
func ask_name(prompt: String, on_name: Callable) -> void:
	dialogs.ask_name(prompt, on_name)


## Asks [param prompt] for free text up to [param limit] characters (no name memory); [param on_text] gets it trimmed.
func ask_text(prompt: String, limit: int, on_text: Callable) -> void:
	dialogs.ask_text(prompt, limit, on_text)


## Opens the revive window (not modal), unless it is open; [param on_town] runs on its town button.
func show_revive(on_the_spot: bool, on_town: Callable) -> void:
	dialogs.show_revive(on_the_spot, on_town)


func close_revive() -> void:
	dialogs.close_revive()


## Shows [param text] in a modal [NoticeDialog] centered on the screen.
func show_notice(text: String) -> void:
	dialogs.show_notice(text)


## Shows the Cash Shop [param stage] centered over everything the field shows (the field's windows hide until
## [method close_cash_shop]).
func show_cash_shop(stage: CashShopStage) -> void:
	rooms.show_cash_shop(stage)


## Takes the Cash Shop away and shows the field's windows again.
func close_cash_shop() -> void:
	rooms.close_cash_shop()


## Shows Cash Shop dialog [param dialog] centered over the stage, closing with Esc.
func show_cash_shop_dialog(dialog: Control) -> void:
	rooms.show_cash_shop_dialog(dialog)


## Asks [param text] in a modal yes / no [NoticeDialog]; [param on_yes] runs on Yes, [param on_no] on No.
func ask_yes_no(text: String, on_yes: Callable, on_no: Callable = Callable()) -> void:
	dialogs.ask_yes_no(text, on_yes, on_no)


## Shows an NPC script dialog (modal, one at a time; [method DialogHost.show_npc_dialog]); [param on_answer] gets
## (type, answer).
func show_npc_dialog(dialog: NpcDialog, on_answer: Callable) -> void:
	dialogs.show_npc_dialog(dialog, on_answer)


## Shows an NPC shop or storage window centered, in front of the other windows (not modal: the other windows still
## work, while the field locks the character's keys and clicks; ui-drawing.md "Shop behavior"), letting go of a
## dragged item; its prompts go to the number and yes / no dialogs, its notices to a notice dialog.
func show_trade_window(window: Control) -> void:
	rooms.show_trade_window(window)


## Shows a fading "Quest Complete!" notice for quest [param quest_name], above the ones already showing.
func show_quest_complete(quest_name: String) -> void:
	fade_notices.show_quest_complete(quest_name)


## Shows a request notice ([method FadeNoticeStack.show_request_notice]); connect to its
## [signal RequestNotice.answered].
func show_request_notice(
	first: String,
	second: String,
	icon: String,
	background: String = RequestNotice.BACKGROUND,
	buttons: bool = true,
	silent: bool = false,
) -> RequestNotice:
	return fade_notices.show_request_notice(first, second, icon, background, buttons, silent)


func is_trade_window_open() -> bool:
	return rooms.is_trade_window_open()


## Whether an item dialog is open: the NPC shop or storage, a trade or a player shop (items.md 5 Portable Storage 2).
func is_item_dialog_open() -> bool:
	return rooms.is_item_dialog_open()


## Closes the shop or storage window (its Exit, Esc or a map change).
func close_trade_window() -> void:
	rooms.close_trade_window()


## Shows the channel window ([method HudWindows.show_channel_window]).
func show_channel_window(world_id: int, channels: Array, current: int) -> ChannelWindow:
	return windows.show_channel_window(world_id, channels, current)


func close_channel_window() -> void:
	windows.close_channel_window()


## Whether a notice or Yes / No dialog is open (they run modally, so the field gets no keys).
func is_modal_open() -> bool:
	return dialogs.is_modal_open()


func is_npc_dialog_open() -> bool:
	return dialogs.is_npc_dialog_open()


## Closes the NPC dialog without answering (a map change).
func close_npc_dialog() -> void:
	dialogs.close_npc_dialog()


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


## Shows [param dialog] modal, centered over a click blocker.
func show_modal(dialog: Control) -> void:
	dialogs.show_modal(dialog)


## A dragged item goes back where it was (an NPC dialog, shop or storage opens).
func _release_holds() -> void:
	if item_window != null:
		item_window.release_held()
	if equipment_window != null:
		equipment_window.release_held()


## Every child of the HUD's layers, and the Popups layer itself (what Picture Mode and the Cash Shop hide).
func get_layer_items(with_popups: bool = false) -> Array[CanvasItem]:
	var items: Array[CanvasItem] = []
	for holder: Control in [_overlay_layer, _bar_layer, _window_layer, _notices, _modal_layer, _menus]:
		for child: Node in holder.get_children():
			var item := child as CanvasItem
			if item != null:
				items.append(item)
	if with_popups:
		items.append(_popups)
	return items


## Shows the field timer (one at a time), [param seconds] long on the clock [param get_now] (field ms).
func show_field_timer(seconds: int, get_now: Callable) -> void:
	fade_notices.show_field_timer(seconds, get_now)


func remove_field_timer() -> void:
	fade_notices.remove_field_timer()


## Adds the quest helper (open, collapsed while empty).
func add_quest_helper(quests: ClientQuests) -> void:
	windows.add_quest_helper(quests)


## Opens the world map on the current map's image (or closes it). A map on no image shows SP 170 instead
## (ui-windows.md "World map" 39); opening plays MenuUp and WorldmapOpen, closing MenuDown and WorldmapClose.
func toggle_world_map() -> void:
	windows.toggle_world_map()


## An open world map follows a map change.
func refresh_world_map() -> void:
	windows.refresh_world_map()


## Shows the Party HP window with [param rows] ([member PartyHpWindow.rows]), or hides it when empty.
func show_party_hp(rows: Array[Dictionary]) -> void:
	windows.show_party_hp(rows)


## The Buddy / Party keys and the Shortcut menu's Comm / Party entries (ui-windows.md 51): closed → open on
## [param tab]; open on another tab → that tab, in front; open on that tab → closed.
func toggle_user_list(tab: UserListWindow.Tab) -> void:
	windows.toggle_user_list(tab)


## Redraws the user list's party tab (the party changed).
func refresh_user_list() -> void:
	windows.refresh_user_list()


## Adds the minimap (its map set by the field on each map).
func add_minimap() -> void:
	windows.add_minimap()


## Adds the quest list window (hidden), opened by the Quest key.
func add_quest_window(quests: ClientQuests) -> void:
	windows.add_quest_window(quests)


## Shows or hides the quest window, in front of the other windows.
func toggle_quest_window() -> void:
	windows.toggle_quest_window()


## Shows or hides the inventory window, in front of the other windows.
func toggle_item_window() -> void:
	windows.toggle_item_window()


## Closes every window that Esc would close, one after another (a map's "close all windows on entry" limit).
func close_all_windows() -> void:
	escape_stack.close_all()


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
	if escape_stack.is_empty():
		# In the Cash Shop, Esc asks to leave (login-and-channels.md "Cash Shop" 5).
		var leaving: bool = not cash_shop_leave_requested.get_connections().is_empty()
		if is_instance_valid(cash_shop_stage) and leaving and not dialogs.has_modals():
			cash_shop_leave_requested.emit()
			return true
		return false
	return escape_stack.close_top()


## Starts or ends Picture Mode ([method MenuActions.set_picture_mode]).
func set_picture_mode(on: bool) -> void:
	menu_actions.set_picture_mode(on)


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
	screen_messages.show_lines(lines)


## A click anywhere but a key target ends a skill carry (the carried item ends with its inventory hold).
func _input(event: InputEvent) -> void:
	# Picture Mode ignores the mouse (a click doesn't end it either).
	if picture_mode and event is InputEventMouseButton:
		get_viewport().set_input_as_handled()
		return
	var button := event as InputEventMouseButton
	if button == null or not button.pressed or button.button_index != MOUSE_BUTTON_LEFT:
		return
	if not KeyDrag.is_carrying() or int(KeyDrag.binding[0]) != KeyMapData.Type.SKILL and not KeyDrag.from_key:
		return
	var hovered: Control = get_viewport().gui_get_hovered_control()
	for window: Control in [key_binding_window, quick_slot, skill_window]:
		if hovered != null and window != null and (window == hovered or window.is_ancestor_of(hovered)):
			return
	KeyDrag.end()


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
	cursor_followers.add_icon()
	key_router.name = "KeyRouter"
	key_router.menu_handler = menu_actions.run_menu_function
	key_router.escape_handler = func() -> bool:
		# Esc ends Picture Mode, and nothing else happens.
		if picture_mode:
			set_picture_mode(false)
			return true
		return close_top_window()
	key_router.quiet = func() -> bool:
		return picture_mode
	add_child(key_router)
	menu_actions.add_screenshots()
	menu_actions.add_controller()
	get_viewport().size_changed.connect(_fit)
	# A UI Size change keeps the window's size (ui.md 14).
	var scaler: ScreenScalerNode = ScreenScalerNode.of(self)
	if scaler != null:
		scaler.resolution_changed.connect(_fit)
	_fit()
	# Every button sounds (audio.md 10); the hook stays after the login stage leaves.
	UiSounds.watch(get_tree())


## The open windows' positions are saved when the game closes (the client writes them on exit).
func _notification(what: int) -> void:
	if what == NOTIFICATION_SCENE_INSTANTIATED:
		_take_layers()
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		# Logging out writes the quest helper once more, without its unfinished automatic entries.
		if is_instance_valid(quest_helper):
			quest_helper.save(true)
		placement.save_shown(_root.size)


## Sizes the HUD to its logical screen at the UI scale and anchors the status bar bottom-center. The HUD sits in
## the world view's rect, so it never spills into the letterbox bars; Ideal Ratio lays it out over the whole
## window instead, since it rescales the UI alone (ui.md 13-14).
func _fit() -> void:
	var window_size := Vector2(get_viewport().get_visible_rect().size)
	var ui_scale: float = ScreenResolution.get_ui_scale(window_size)
	var view: Rect2i = ScreenResolution.get_ui_rect(Vector2i(window_size))
	var logical := Vector2(ScreenResolution.get_logical_size(Vector2i(window_size)))
	scale = Vector2(ui_scale, ui_scale)
	offset = Vector2(view.position)
	# "Default Ratio (Filter Applied)" stretches the frame smoothly, point-sampled at a whole multiple (ui-windows.md
	# 73d); "Default Ratio" draws it crisp.
	var filtered: bool = (
		ScreenResolution.ui_size == ScreenResolution.UiSize.DEFAULT_FILTERED
		and not is_equal_approx(ui_scale, roundf(ui_scale))
	)
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if filtered else CanvasItem.TEXTURE_FILTER_NEAREST
	var old_screen: Vector2 = _root.size
	# Open windows are saved for the old resolution before it changes (ui.md 10).
	if old_screen != logical and old_screen != Vector2.ZERO:
		placement.save_shown(old_screen)
	_root.size = logical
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
	screen_messages.place()
	rooms.place_cash_shop()
	# A new resolution has positions of its own: shown windows take theirs now, hidden ones when next shown.
	if old_screen != _root.size:
		placement.restore_for_new_resolution()
