## The HUD's windows: adding them to the Windows layer (the quick slot to the status bar's), opening, toggling and
## raising them, and the rooms shown centered on Esc's stack. Each window is tracked by the HUD's [EscapeStack] and,
## with a saved position, its [PlacementTracker].
class_name HudWindows
extends RefCounted

## The user list's first spot (ui.md 11: id 7's default table entry, M).
const USER_LIST_POSITION := Vector2(240, 240)
const BEAUTY_ALBUM_MARGIN := Vector2(2, 0)
## The Effects Settings window's right edge lies this far over the Equipment window's left edge (ui-windows.md 13a).
const EFFECT_SETTINGS_OVERLAP: float = 2.0
## StringPool 170.
const NOT_ON_WORLD_MAP: String = "This location can not be seen on the world map."

var stat_window: StatWindow
var skill_window: SkillWindow
var key_binding_window: KeyBindingWindow
var quick_slot: QuickSlotWindow
var quick_slot_keys_dialog: QuickSlotKeysDialog
var item_window: ItemWindow
var quest_window: QuestWindow
var minimap: MinimapWindow
var world_map: WorldMapWindow
var channel_window: ChannelWindow
var options_window: OptionsWindow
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
var equipment_window: EquipmentWindow

## The HUD (its status bar, key router, dialogs and the field's callbacks), the Windows and StatusBarSlot layers,
## the Popups layer (the windows' tooltips) and the HUD's root (the screen size).
var _hud: Hud
var _layer: Control
var _bar_layer: Control
var _popups: Control
var _root: Control


func _init(hud: Hud, window_layer: Control, bar_layer: Control, popups: Control, root: Control) -> void:
	_hud = hud
	_layer = window_layer
	_bar_layer = bar_layer
	_popups = popups
	_root = root


## Adds the inventory window (hidden) showing [param inventory] and the mesos of [param stats]; the status bar's
## Inven button, the Shortcut submenu's Item entry and the I key toggle it.
func add_item_window(inventory: Dictionary[int, Dictionary], stats: CharacterStats) -> void:
	item_window = ItemWindow.create()
	item_window.inventory = inventory
	item_window.gate = _hud.exclusive_gate
	item_window.stats = stats
	item_window.tool_tip_layer = _popups
	item_window.visible = false
	_layer.add_child(item_window)
	item_window.close_requested.connect(toggle_item_window)
	_hud.placement.track(item_window, WindowPlacement.Id.ITEM)
	_hud.escape_stack.track(item_window, toggle_item_window)
	item_window.number_wanted.connect(_hud.ask_number)


## Adds the equipment window (hidden), opened by the Equip key and the Shortcut menu's Equip entry; it and the
## inventory hand held items to each other.
func add_equipment_window(inventory: Dictionary[int, Dictionary]) -> void:
	equipment_window = EquipmentWindow.create()
	equipment_window.inventory = inventory
	equipment_window.tool_tip_layer = _popups
	equipment_window.get_look = func() -> Array:
		return _hud.look_source.call()
	if item_window != null:
		equipment_window.stats = item_window.stats
	equipment_window.visible = false
	_layer.add_child(equipment_window)
	equipment_window.close_requested.connect(toggle_equipment_window)
	_hud.placement.track(equipment_window, WindowPlacement.Id.EQUIPMENT)
	_hud.escape_stack.track(equipment_window, toggle_equipment_window)
	equipment_window.move_requested.connect(
		func(tab: int, source: int, destination: int) -> void:
			# Taking equipment off waits out the battle lock too.
			if item_window != null and bool(item_window.is_battle_locked.call()):
				return
			if _hud.exclusive_gate.begin(true):
				item_window.move_requested.emit(tab, source, destination, 1),
	)
	if item_window != null:
		equipment_window.inventory_held = item_window.get_held
		equipment_window.release_inventory_held = item_window.release_held
		equipment_window.equip_requested.connect(
			func(_tab: int, slot: int, destination: int) -> void:
				# Cash equipment (rings, cash clothes) comes from the Deco tab.
				if _tab == ItemData.Tab.EQUIP or _tab == ItemData.Tab.DECO:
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


## Shows or hides the equipment window, in front of the other windows.
func toggle_equipment_window() -> void:
	_toggle(equipment_window)


## Adds the stat window (hidden), opened by the bar's Stat button, the Shortcut menu's Stat entry and the Stat key.
func add_stat_window(stats: CharacterStats, exp_table: ExpTableData) -> void:
	stat_window = StatWindow.create()
	stat_window.stats = stats
	stat_window.exp_table = exp_table
	stat_window.gate = _hud.exclusive_gate
	stat_window.tool_tip_layer = _popups
	stat_window.visible = false
	_layer.add_child(stat_window)
	stat_window.close_requested.connect(toggle_stat_window)
	_hud.placement.track(stat_window, WindowPlacement.Id.STATS)
	_hud.escape_stack.track(stat_window, toggle_stat_window)
	stat_window.number_wanted.connect(_hud.ask_number)


## Adds the skill window (hidden), opened by the bar's Skill button, the Shortcut menu's Skill entry and the
## Skill key.
func add_skill_window(stats: CharacterStats) -> void:
	skill_window = SkillWindow.create()
	skill_window.stats = stats
	skill_window.gate = _hud.exclusive_gate
	skill_window.tool_tip_layer = _popups
	skill_window.visible = false
	_layer.add_child(skill_window)
	skill_window.close_requested.connect(toggle_skill_window)
	_hud.placement.track(skill_window, WindowPlacement.Id.SKILLS)
	_hud.escape_stack.track(skill_window, toggle_skill_window)
	skill_window.number_wanted.connect(_hud.ask_number)


## Adds the key binding window (hidden), opened by the Set Key function. It edits [member Hud.key_router]'s settings.
func add_key_binding_window(inventory: Dictionary[int, Dictionary], stats: CharacterStats) -> void:
	key_binding_window = KeyBindingWindow.create()
	key_binding_window.inventory = inventory
	key_binding_window.stats = stats
	key_binding_window.visible = false
	_layer.add_child(key_binding_window)
	key_binding_window.close_requested.connect(
		func() -> void:
			key_binding_window.visible = false,
	)
	_hud.placement.track(key_binding_window, WindowPlacement.Id.KEY_BINDINGS)
	_hud.escape_stack.track(key_binding_window, key_binding_window.ask_close)
	key_binding_window.question_wanted.connect(_hud.ask_yes_no)
	key_binding_window.bindings_changed.connect(_hud.key_router.apply_actions)
	key_binding_window.bindings_changed.connect(refresh_quick_slot)
	key_binding_window.default_wanted.connect(
		func() -> void:
			var dialog := DefaultKeyDialog.create()
			dialog.chosen.connect(key_binding_window.apply_default)
			_hud.dialogs.show_modal(dialog),
	)
	key_binding_window.quick_slot_keys_wanted.connect(open_quick_slot_keys)


## Adds the quick slot behind the status bar, showing [member Hud.key_router]'s settings; the Quick Slot function and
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
	quick_slot.tool_tip_layer = _popups
	if item_window != null:
		quick_slot.item_cooldowns = item_window.cooldowns
	_bar_layer.add_child(quick_slot)
	if _hud.status_bar != null:
		_bar_layer.move_child(quick_slot, _hud.status_bar.get_index())
		_hud.status_bar.button_clicked.connect(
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
			_hud.key_router.apply_actions(),
	)
	_show_quick_slot_buttons(quick_slot.shown)
	_hud.key_router.settings_changed.connect(refresh_quick_slot)
	# The first map loads the character's options before the HUD has its quick slot.
	if not GameOptions.get_options().character_name.is_empty():
		apply_character_options()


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
		quick_slot.settings = _hud.key_router.settings
		quick_slot.refresh()


## The bar shows QuickSlotD while the quick slot is out and QuickSlot while it is in.
func _show_quick_slot_buttons(is_shown: bool) -> void:
	if _hud.status_bar == null:
		return
	for entry: Array in [["button:QuickSlot", not is_shown], ["button:QuickSlotD", is_shown]]:
		var button: CanvasItem = _hud.status_bar.get_piece(entry[0])
		if button != null:
			button.visible = entry[1]


## Opens the Quick Slot Keys dialog on the current quick-slot keys and the quick slot's row option (only
## focusing it when open); its Confirm applies them.
func open_quick_slot_keys() -> void:
	if quick_slot_keys_dialog == null:
		quick_slot_keys_dialog = QuickSlotKeysDialog.create()
		quick_slot_keys_dialog.visible = false
		_layer.add_child(quick_slot_keys_dialog)
		quick_slot_keys_dialog.question_wanted.connect(_hud.ask_yes_no)
		quick_slot_keys_dialog.close_requested.connect(
			func() -> void:
				quick_slot_keys_dialog.visible = false,
		)
		_hud.escape_stack.track(quick_slot_keys_dialog, quick_slot_keys_dialog.ask_cancel)
		quick_slot_keys_dialog.confirmed.connect(
			func(keys: Array[int], keys_changed: bool, rows: bool) -> void:
				if keys_changed and _hud.key_router.settings != null:
					_hud.key_router.settings.quick_slot_keys = keys
					_hud.quick_slot_keys_changed.emit(keys)
				if quick_slot != null:
					quick_slot.three_rows = rows
				_save_character_option("quick_slot_3_rows", rows)
				refresh_quick_slot(),
		)
	if not quick_slot_keys_dialog.visible and _hud.key_router.settings != null:
		quick_slot_keys_dialog.open(
			_hud.key_router.settings.quick_slot_keys,
			quick_slot.three_rows if quick_slot != null else false,
		)
	_layer.move_child(quick_slot_keys_dialog, -1)


## Opens the key binding window in front of the other windows (on the router's current settings), or closes it the
## way its X does (asking to save changes).
func toggle_key_binding_window() -> void:
	if key_binding_window == null:
		return
	if key_binding_window.visible:
		key_binding_window.ask_close()
		return
	key_binding_window.settings = _hud.key_router.settings
	key_binding_window.visible = true
	_layer.move_child(key_binding_window, -1)


## A job change opens the skill window on the new job's book (ui-drawing.md "Skills": on stat flag 0x20), in
## front of the other windows.
func open_skill_window_on_job() -> void:
	if skill_window == null:
		return
	skill_window.book = -1
	skill_window.visible = true
	skill_window.refresh.call_deferred()
	_layer.move_child(skill_window, -1)


## Shows or hides the skill window, in front of the other windows.
func toggle_skill_window() -> void:
	_toggle(skill_window)


## Shows or hides the stat window, in front of the other windows.
func toggle_stat_window() -> void:
	_toggle(stat_window)


## Shows the Beauty Album beside the Equipment window (its subWndMargin (2, 0) to the right; items.md 10, M), as part
## of it, like the card's citizenship panel: it moves with it, and closing the Equipment window (Esc included, one
## press) closes it too.
func show_beauty_album(window: BeautyAlbumWindow) -> void:
	window.tool_tip_layer = _popups
	if equipment_window == null:
		show_room(window)
		return
	# The Equipment window drags it along: it has no drag of its own.
	window.drag_height = 0.0
	equipment_window.add_child(window)
	window.position = Vector2(equipment_window.size.x + BEAUTY_ALBUM_MARGIN.x, BEAUTY_ALBUM_MARGIN.y)
	if not equipment_window.visibility_changed.is_connected(_close_beauty_album):
		equipment_window.visibility_changed.connect(_close_beauty_album)


## Closes the Beauty Album when the Equipment window it belongs to closes.
func _close_beauty_album() -> void:
	if equipment_window.visible:
		return
	for child: Node in equipment_window.get_children():
		if child is BeautyAlbumWindow:
			(child as BeautyAlbumWindow).close_requested.emit()


## Shows the Effects Settings window (ui-windows.md 13a) left of the Equipment window, at its top: x = Equipment x −
## its width + 2; when that is left of the screen's edge the Equipment window moves right by the overflow. It is part
## of the Equipment window (it moves with it, and closes with it: M), and Esc closes it first ([param close]).
func show_effect_settings(window: EffectSettingsWindow, close: Callable) -> void:
	if equipment_window == null:
		show_room(window)
		return
	var left: float = window.size.x - EFFECT_SETTINGS_OVERLAP
	equipment_window.position.x = maxf(equipment_window.position.x, left)
	equipment_window.add_child(window)
	window.position = Vector2(-left, 0.0)
	_hud.escape_stack.push(window, close)
	if not equipment_window.visibility_changed.is_connected(_close_effect_settings):
		equipment_window.visibility_changed.connect(_close_effect_settings)


## Closes the Effects Settings window when the Equipment window it belongs to closes.
func _close_effect_settings() -> void:
	if equipment_window.visible:
		return
	for child: Node in equipment_window.get_children():
		if child is EffectSettingsWindow:
			(child as EffectSettingsWindow).close_requested.emit()


## Opens the buddy add dialog, with [param name_text] filled in (the user menu's Friend).
func open_buddy_add(name_text: String = "") -> void:
	var dialog := BuddyDialog.open(BuddyDialog.Kind.ADD, _hud.buddy_client.get_group_names(), name_text)
	dialog.confirmed.connect(
		func(entered: String, group: String) -> void:
			_hud.buddy_client.add(entered, group),
	)
	_hud.show_dialog(dialog)


## Opens the blacklist add dialog, with [param name_text] filled in (the user menu's Blacklist).
func open_blacklist_add(name_text: String = "") -> void:
	var dialog := BuddyDialog.open(BuddyDialog.Kind.BLACKLIST, [], name_text)
	dialog.confirmed.connect(
		func(entered: String, memo: String) -> void:
			if _hud.buddy_client.find_entry(entered).is_empty():
				_hud.buddy_client.request(BuddyPackets.BLACKLIST_ADD, { "name": entered, "memo": memo })
			else:
				_hud.show_notice(BuddyClient.ON_BUDDY_LIST % entered),
	)
	_hud.show_dialog(dialog)


## Shows room [param window] (MapleChat, a trade, a mini game or player shop, the Mailbox, the Crafting Journal, a
## housing window, the Item Megaphone dialog) centered, on Esc's stack until it closes. Esc runs [param on_escape]:
## by default the window's close_requested (or cancel_requested), the same path as its X.
func show_room(window: Control, on_escape: Callable = Callable()) -> void:
	if not on_escape.is_valid():
		on_escape = func() -> void:
			if window.has_signal(&"close_requested"):
				window.emit_signal(&"close_requested")
			elif window.has_signal(&"cancel_requested"):
				window.emit_signal(&"cancel_requested")
	if &"tool_tip_layer" in window:
		window.set(&"tool_tip_layer", _popups)
	_layer.add_child(window)
	window.position = ((_root.size - window.size) / 2.0).floor()
	WindowPlacement.register(window)
	_hud.escape_stack.push(window, on_escape)


## Brings [param window] to the front.
func raise_window(window: Control) -> void:
	window.get_parent().move_child(window, -1)


## Shows the Character Info window for [param info] (made on first use; Esc closes it).
func show_character_info(info: Dictionary, own: bool, fame_blocked: bool, can_invite: bool) -> void:
	if character_info_window == null:
		character_info_window = CharacterInfoWindow.create()
		character_info_window.tool_tip_layer = _popups
		if item_window != null:
			character_info_window.stats = item_window.stats
		character_info_window.visible = false
		_layer.add_child(character_info_window)
		character_info_window.fame_requested.connect(
			func(character_id: int, up: bool) -> void:
				_hud.fame_wanted.emit(character_id, up),
		)
		character_info_window.party_requested.connect(
			func(name_text: String) -> void:
				_hud.party_invite_requested.emit(name_text),
		)
		character_info_window.trade_requested.connect(
			func(character_id: int) -> void:
				_hud.trade_wanted.emit(character_id),
		)
		character_info_window.citizenship_requested.connect(show_citizenship_info)
		WindowPlacement.register(character_info_window)
		# Opening it plays no sound (live).
		_hud.escape_stack.track(
			character_info_window,
			func() -> void:
				character_info_window.visible = false,
			false,
		)
	character_info_window.fame_blocked = fame_blocked
	character_info_window.can_invite = can_invite
	character_info_window.show_info(info, own)
	if not character_info_window.visible:
		character_info_window.position = ((_root.size - character_info_window.size) / 2.0).floor()
		character_info_window.visible = true
	_layer.move_child(character_info_window, -1)
	# An open citizenship panel follows the card to its new character.
	if citizenship_info_window != null and citizenship_info_window.visible:
		if character_info_window.account_citizen:
			show_citizenship_info()
		else:
			citizenship_info_window.visible = false


## Shortcut's Character Info entry (ui-windows.md 71, v2.0.0): no info window open → it opens on the local
## character; open on the local character → it closes; open on someone else → it switches to the local character.
func toggle_own_character_info() -> void:
	if character_info_window != null and character_info_window.visible and character_info_window.own:
		character_info_window.visible = false
		return
	_hud.info_requested.emit(int(_hud.get_character_id.call()))


## Opens the citizenship window for the Character Info window's character: part of the card, 317 px right of it and
## top-aligned where the item list goes (measured; it moves with the card and replaces the item list).
## Esc closes the card with it, in one press.
func show_citizenship_info() -> void:
	if citizenship_info_window == null:
		citizenship_info_window = CitizenshipInfoWindow.create()
		citizenship_info_window.visible = false
		# The card drags it along: it has no drag of its own.
		citizenship_info_window.drag_height = 0.0
		character_info_window.attach_side_panel(citizenship_info_window)
		citizenship_info_window.close_requested.connect(
			func() -> void:
				citizenship_info_window.visible = false,
		)
	citizenship_info_window.set_records(character_info_window.get_citizenship_records(), character_info_window.level)
	citizenship_info_window.visible = true


## An open Character Info window of [param character_id] shows its new [param fame].
func update_character_info_fame(character_id: int, fame: int) -> void:
	if character_info_window != null and character_info_window.character_id == character_id:
		character_info_window.fame = fame
		character_info_window.refresh()


func set_fame_blocked(blocked: bool) -> void:
	if character_info_window != null:
		character_info_window.fame_blocked = blocked
		character_info_window.refresh()


## Opens the Options window (modal, centered; ui-windows.md 73d), one at a time.
func open_options_window() -> void:
	if is_instance_valid(options_window) and not options_window.is_queued_for_deletion():
		return
	options_window = OptionsWindow.create()
	options_window.is_resolution_locked = _hud.is_resolution_locked
	options_window.question_wanted.connect(
		func(text: String, on_yes: Callable, on_no: Callable) -> void:
			_hud.ask_yes_no(text, on_yes, on_no),
	)
	options_window.notice_wanted.connect(_hud.show_notice)
	_hud.dialogs.show_modal(options_window)


## Shows the channel window for world [param world_id]'s [param channels] with [param current] marked (made on first
## use; Esc closes it).
func show_channel_window(world_id: int, channels: Array, current: int) -> ChannelWindow:
	if channel_window == null:
		channel_window = ChannelWindow.create()
		channel_window.visible = false
		_layer.add_child(channel_window)
		channel_window.close_requested.connect(close_channel_window)
		_hud.escape_stack.track(channel_window, close_channel_window)
	channel_window.visible = true
	channel_window.show_channels(world_id, channels, current)
	_layer.move_child(channel_window, -1)
	return channel_window


func close_channel_window() -> void:
	if channel_window != null and channel_window.visible:
		channel_window.visible = false


## Adds the quest helper (open, collapsed while empty).
func add_quest_helper(quests: ClientQuests) -> void:
	quest_helper = QuestHelper.create(quests)
	_layer.add_child(quest_helper)
	_hud.placement.track(quest_helper, WindowPlacement.Id.QUEST_HELPER)
	quest_helper.message_posted.connect(
		func(text: String, type: int) -> void:
			_hud.chat_log.add_line(text, type),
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
	var image: String = WorldMapWindow.find_image(int(_hud.get_map_id.call()))
	if image.is_empty():
		_hud.show_notice(NOT_ON_WORLD_MAP)
		return
	if world_map == null:
		world_map = WorldMapWindow.create()
		# Made hidden, so its first open counts as one (MenuUp, the Esc stack; Phase 3 audit AUD-04).
		world_map.visible = false
		_layer.add_child(world_map)
		_hud.escape_stack.track(world_map, toggle_world_map)
		world_map.close_requested.connect(toggle_world_map)
		_hud.placement.track(world_map, WindowPlacement.Id.WORLD_MAP)
	world_map.show_map(image, int(_hud.get_map_id.call()))
	# The Menu / Shortcut popups and tooltips stay above it (Phase 3 audit HLT-02): they're in a higher layer.
	_layer.move_child(world_map, -1)
	Sfx.play(_root, "UI/WorldmapOpen")


## An open world map follows a map change.
func refresh_world_map() -> void:
	if world_map == null or not world_map.visible:
		return
	var image: String = WorldMapWindow.find_image(int(_hud.get_map_id.call()))
	if image.is_empty():
		world_map.visible = false
	else:
		world_map.show_map(image, int(_hud.get_map_id.call()))


## Shows the Party HP window with [param rows] ([member PartyHpWindow.rows]), or hides it when empty.
func show_party_hp(rows: Array[Dictionary]) -> void:
	if rows.is_empty() or not show_party_hp_window:
		if party_hp_window != null:
			party_hp_window.visible = false
		return
	if party_hp_window == null:
		party_hp_window = PartyHpWindow.create()
		party_hp_window.name = &"PartyHP"
		_layer.add_child(party_hp_window)
		WindowPlacement.register(party_hp_window)
	party_hp_window.visible = true
	party_hp_window.set_rows(rows)


## The Buddy / Party keys and the Shortcut menu's Comm / Party entries (ui-windows.md 51): closed → open on
## [param tab]; open on another tab → that tab, in front; open on that tab → closed.
func toggle_user_list(tab: UserListWindow.Tab) -> void:
	if user_list_window == null:
		user_list_window = UserListWindow.create()
		user_list_window.visible = false
		user_list_window.party_client = _hud.party_client
		user_list_window.buddy_client = _hud.buddy_client
		var buddy_tab: BuddyTab = user_list_window.get_node(UserListWindow.BUDDY)
		var blacklist_tab: BlacklistTab = user_list_window.get_node(UserListWindow.BLACKLIST)
		buddy_tab.buddy_client = _hud.buddy_client
		buddy_tab.get_map_name = _hud.get_map_name
		buddy_tab.whisper_wanted.connect(_hud.whisper_requested.emit)
		buddy_tab.party_invite_wanted.connect(_hud.party_invite_requested.emit)
		buddy_tab.info_wanted.connect(_hud.info_requested.emit)
		buddy_tab.context_menu_wanted.connect(_hud.show_context_menu)
		buddy_tab.notice_wanted.connect(_hud.show_notice)
		buddy_tab.question_wanted.connect(_hud.ask_yes_no)
		buddy_tab.dialog_wanted.connect(_hud.show_dialog)
		buddy_tab.add_wanted.connect(open_buddy_add)
		blacklist_tab.buddy_client = _hud.buddy_client
		blacklist_tab.context_menu_wanted.connect(_hud.show_context_menu)
		blacklist_tab.dialog_wanted.connect(_hud.show_dialog)
		blacklist_tab.add_wanted.connect(open_blacklist_add)
		user_list_window.own_id = _hud.get_character_id
		user_list_window.show_hp = show_party_hp_window
		user_list_window.position = USER_LIST_POSITION
		_layer.add_child(user_list_window)
		user_list_window.close_requested.connect(
			func() -> void:
				user_list_window.visible = false,
		)
		user_list_window.show_hp_toggled.connect(
			func(shown: bool) -> void:
				show_party_hp_window = shown
				_hud.party_view_changed.emit(),
		)
		_hud.placement.track(user_list_window, WindowPlacement.Id.USER_LIST)
		_hud.escape_stack.track(
			user_list_window,
			func() -> void:
				user_list_window.visible = false,
		)
	if user_list_window.visible and user_list_window.tab == tab:
		user_list_window.visible = false
		return
	user_list_window.select_tab(tab)
	user_list_window.visible = true
	_layer.move_child(user_list_window, -1)


## Redraws the user list's party tab (the party changed).
func refresh_user_list() -> void:
	if user_list_window != null:
		user_list_window.refresh()


## Adds the minimap (its map set by the field on each map).
func add_minimap() -> void:
	minimap = MinimapWindow.create()
	_layer.add_child(minimap)
	_hud.placement.track(minimap, WindowPlacement.Id.MINIMAP)


## Adds the quest list window (hidden), opened by the Quest key.
func add_quest_window(quests: ClientQuests) -> void:
	quest_window = QuestWindow.create(quests)
	quest_window.visible = false
	_layer.add_child(quest_window)
	quest_window.close_requested.connect(toggle_quest_window)
	_hud.placement.track(quest_window, WindowPlacement.Id.QUEST)
	_hud.escape_stack.track(quest_window, toggle_quest_window)


## Shows or hides the quest window, in front of the other windows.
func toggle_quest_window() -> void:
	_toggle(quest_window)


## Shows or hides the inventory window, in front of the other windows.
func toggle_item_window() -> void:
	_toggle(item_window)


## Shows or hides [param window] (refreshed, in front of the other windows when it opens).
func _toggle(window: Control) -> void:
	if window == null:
		return
	window.visible = not window.visible
	if window.visible:
		window.call(&"refresh")
		_layer.move_child(window, -1)
