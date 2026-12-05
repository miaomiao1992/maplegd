## Saves converted UI window images as editable scenes (res://ui/<client>/<name>.tscn, see
## [method UiSceneBuilder.get_scene_path]), each built by [UiSceneBuilder] under its window's script. A window that
## already has a scene is kept, since it may have been edited, unless --force is given. A window script's
## [code]build_extras()[/code] then adds the nodes the image doesn't have (tabs, slots, texts …), saved with the rest.
## A name without a converted image (e.g. NumberDialog) is built by its script alone. Every run first saves the
## client's theme (res://ui/<client>/theme/theme.tres, see [UiTheme]).
##
## Run with: godot --headless --path <project> --script res://importer/import_ui_scene.gd -- <asset root>
##     <ui name>... [--force]
extends SceneTree

## The script each window's root runs, by UI image name (other images get a plain [Control]).
const WINDOW_SCRIPTS: Dictionary = {
	"StatusBar": "res://ui/status_bar.gd",
	"Item": "res://ui/item_window.gd",
	"NumberDialog": "res://ui/number_dialog.gd",
	"NoticeDialog": "res://ui/notice_dialog.gd",
	"Revive": "res://ui/revive_window.gd",
	"CharacterStat": "res://ui/stat_window.gd",
	"TextToolTip": "res://ui/ui_tool_tip.gd",
	"Skill": "res://ui/skill_window.gd",
	"SkillToolTip": "res://ui/skill_tool_tip.gd",
	"KeyBindings": "res://ui/key_binding_window.gd",
	"QuickSlot": "res://ui/quick_slot_window.gd",
	"DefaultKeySetting": "res://ui/default_key_dialog.gd",
	"QuickSlotKeys": "res://ui/quick_slot_keys_dialog.gd",
	"Equipment": "res://ui/equipment_window.gd",
	"NpcDialog": "res://ui/npc_dialog.gd",
	"UIShop": "res://ui/shop_window.gd",
	"Storage": "res://ui/storage_window.gd",
	"LoginFrame": "res://login/login_frame.gd",
	"LoginTitle": "res://login/title_window.gd",
	"LoginServerSelect": "res://login/server_select_window.gd",
	"LoginCharSelect": "res://login/char_select_window.gd",
	"LoginNewChar": "res://login/new_char_window.gd",
	"LoginNotice": "res://login/login_notice.gd",
	"LoginStatusDialog": "res://login/login_status_dialog.gd",
	"LoginWaitNotice": "res://login/login_wait_notice.gd",
	"ReportWindow": "res://ui/report_window.gd",
	"DevTools": "res://ui/dev_tools_window.gd",
	"NoticeTicker": "res://ui/notice_ticker.gd",
	"PartyHpWindow": "res://ui/party_hp_window.gd",
	"CharacterInfoWindow": "res://ui/character_info_window.gd",
	"CharacterItemList": "res://ui/character_item_list.gd",
	"TradeWindow": "res://ui/trade_window.gd",
	"MapleChatWindow": "res://ui/maple_chat_window.gd",
	"MailboxWindow": "res://ui/mailbox_window.gd",
	"MinigameWindow": "res://ui/minigame_window.gd",
	"MinigameCreateDialog": "res://ui/minigame_create_dialog.gd",
	"PlayerShopWindow": "res://ui/player_shop_window.gd",
	"PlayerShopSellDialog": "res://ui/player_shop_sell_dialog.gd",
	"PlayerShopSoldWindow": "res://ui/player_shop_sold_window.gd",
	"BuddyDialog": "res://ui/buddy_dialog.gd",
	"BuddyGroupPanel": "res://ui/buddy_group_panel.gd",
	"MinimapWindow": "res://ui/minimap_window.gd",
	"FieldTimer": "res://ui/field_timer.gd",
	"QuestCompleteNotice": "res://ui/quest_complete_notice.gd",
	"WorldMapWindow": "res://ui/world_map_window.gd",
	"QuestHelper": "res://ui/quest_helper.gd",
	"QuestWindow": "res://ui/quest_window.gd",
	"QuestInfoWindow": "res://ui/quest_info_window.gd",
	"ChannelWindow": "res://ui/channel_window.gd",
	"RequestNotice": "res://ui/request_notice.gd",
	"UserListWindow": "res://ui/user_list_window.gd",
	"NamePromptDialog": "res://ui/name_prompt_dialog.gd",
	"MegaphoneDialog": "res://ui/megaphone_dialog.gd",
	"ItemMegaphoneDialog": "res://ui/item_megaphone_dialog.gd",
	"CraftingWindow": "res://ui/crafting_window.gd",
	"CraftingGauge": "res://ui/crafting_gauge.gd",
	"CitizenshipInfoWindow": "res://ui/citizenship_info_window.gd",
	"CitizenshipContractWindow": "res://ui/citizenship_contract_window.gd",
	"BeautyChoiceDialog": "res://ui/beauty_choice_dialog.gd",
	"PetPickDialog": "res://ui/pet_pick_dialog.gd",
	"BeautyResultDialog": "res://ui/beauty_result_dialog.gd",
	"BeautyPreviewDialog": "res://ui/beauty_result_dialog.gd",
	"BeautyAlbumWindow": "res://ui/beauty_album_window.gd",
	"EffectSettingsWindow": "res://ui/effect_settings_window.gd",
	"VisitNeighborsWindow": "res://ui/visit_neighbors_window.gd",
	"HousePasswordDialog": "res://ui/house_password_dialog.gd",
	"HousePasswordSetDialog": "res://ui/house_password_dialog.gd",
	"HomeManagementWindow": "res://ui/home_management_window.gd",
	"HomeDecorationWindow": "res://ui/home_decoration_window.gd",
	"PostBoxBalloon": "res://field/post_box_balloon.gd",
	"EditHomeBalloon": "res://field/edit_home_balloon.gd",
	"HouseSelectionPanel": "res://field/house_selection_panel.gd",
	"PetInfoPanel": "res://ui/pet_info_panel.gd",
	"CashShopUI": "res://ui/cash_shop_stage.gd",
	"CashShopEntry": "res://ui/cash_shop_entry.gd",
	"CashShopCheckout": "res://ui/cash_shop_checkout.gd",
	"CashShopPackageDialog": "res://ui/cash_shop_package_dialog.gd",
	"CashShopGuide": "res://ui/cash_shop_guide.gd",
	"CrateUseDialog": "res://ui/crate_use_dialog.gd",
	"CrateResultWindow": "res://ui/crate_result_window.gd",
	"PaletteResultWindow": "res://ui/palette_window.gd",
	"PaletteRestoreWindow": "res://ui/palette_window.gd",
	"PalettePickerWindow": "res://ui/palette_picker_window.gd",
	"PaletteConfirmWindow": "res://ui/palette_confirm_window.gd",
	"Options": "res://ui/options_window.gd",
	"SideMessages": "res://ui/side_messages.gd",
}


func _initialize() -> void:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	var force: bool = arguments.has("--force")
	var names: Array[String] = []
	for argument: String in arguments.slice(1):
		if not argument.begins_with("--"):
			names.append(argument)
	if arguments.is_empty() or names.is_empty():
		printerr("Usage: -- <asset root> <ui name>... [--force]")
		quit(1)
		return
	Assets.root = arguments[0]
	# The scenes reference the client's theme file, so it's saved (again) first.
	var theme_error: Error = UiTheme.save_client_theme()
	if theme_error != OK:
		printerr("Couldn't save the UI theme: %s" % error_string(theme_error))
		quit(1)
		return
	var failed: bool = false
	for ui_name: String in names:
		failed = not _import(ui_name, force) or failed
	quit(1 if failed else 0)


func _import(ui_name: String, force: bool) -> bool:
	var layout: UiLayoutData = (
		Assets.ui_layout(ui_name)
		if ResourceLoader.exists("%s/ui/%s.tres" % [Assets.root, ui_name])
		else null
	)
	if layout == null and not WINDOW_SCRIPTS.has(ui_name):
		printerr("UI %s has not been converted." % ui_name)
		return false
	var path: String = UiSceneBuilder.get_scene_path(Assets.root, ui_name)
	if ResourceLoader.exists(path) and not force:
		print("Kept %s: %s exists (--force replaces it)." % [ui_name, path])
		return true
	var window := Control.new()
	if WINDOW_SCRIPTS.has(ui_name):
		window.set_script(load(WINDOW_SCRIPTS[ui_name]))
		window.set(&"layout", layout)
	window.name = ui_name
	if layout != null:
		UiSceneBuilder.build(layout, window)
	if window.has_method(&"build_extras"):
		window.call(&"build_extras")
	UiSceneBuilder.own_all(window)
	var scene := PackedScene.new()
	var error: Error = scene.pack(window)
	if error == OK:
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		error = ResourceSaver.save(scene, path)
	window.free()
	if error != OK:
		printerr("Couldn't save %s: %s" % [path, error_string(error)])
		return false
	print("Saved %s: %s" % [ui_name, path])
	return true
