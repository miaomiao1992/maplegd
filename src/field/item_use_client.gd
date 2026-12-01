## Using items from the inventory window (items.md): consumables, scrolls and their results, AP / SP reset scrolls,
## weather items, effect items, chairs, Portable Storage, direct cosmetic coupons, moving and dropping items and
## mesos, the script items and stamps, the item cooldowns, and what the window asks about the character and the map.
class_name ItemUseClient
extends FieldClient

## A direct cosmetic coupon's question (SP 1126).
const COSMETIC_QUESTION: String = "Would you like to use #b%s#k?"
## The reset scrolls' texts (items.md "Special consumables" 3): SP 2207, 3592, 3591, the questions 3583 / 3582, the
## results 3587 / 3588 (AP) and 3585 / 3586 (SP).
const AP_RESET_LEVEL_LOW: String = "Your level is too low to use the selected item."
const AP_RESET_NOTHING: String = "The scroll cannot be used because\nyou don't have any AP that can be reset."
const SP_RESET_NOTHING: String = "Unable to use scroll.\nYou have no SP to reset."
const AP_RESET_ASK: String = (
	"Do you wish to use the AP Reset Scroll to\nreset all of your AP?\n(Your default 4 AP will not be reset.)"
)
const SP_RESET_ASK: String = (
	"Would you like to use the SP Reset Scroll\nto reset all your SP?\n(Beginner skills will not be reset.)"
)
const AP_RESET_DONE: String = "You've used the AP Reset Scroll to\nreset all of your AP."
const AP_RESET_FAILED: String = "Failed to use AP Reset Scroll."
const SP_RESET_DONE: String = "The SP Reset Scroll has reset your SP!"
const SP_RESET_FAILED: String = "SP Reset Scroll failed."
## Portable Storage's request gap, SP 3999 and SP 132.
const PORTABLE_STORAGE_GAP_MS: int = 500
const PORTABLE_STORAGE_COOLING: String = "Currently on Cooldown. You can use it again after %s."
const BUSY_ELSEWHERE: String = "You cannot do that while doing something else."
## SP 6262 / 6263 (live 2026-10-25_17-50-00 / 17-50-23).
const PORTABLE_STORAGE_ASK: String = (
	"Once used, Portable Storage cannot be\nused again for 1 hour.\n"
	+ "Are you sure you want to use the\nPortable Storage?"
)
## An effect item turns on or off at most 2000 ms after the last turn-on.
const EFFECT_ITEM_GAP_MS: int = 2000
## SP 180 and SP 1114 (field.md "Weather" 1).
const WEATHER_RUNNING: String = "The effect is taking place right now.\nPlease try it later."
const WEATHER_PROMPT: String = "Please enter the attached message"
## The reset scrolls' request gaps.
const AP_RESET_GAP_MS: int = 500
const SP_RESET_GAP_MS: int = 200
## SP 4874: a weather template without the sender's text.
const WEATHER_CONFIRM: String = "Are you sure you want to use it?"
## Scroll result lines by result code: [named (both ids known), id-less] (SP 438 / 437, 440 / 439, 442 / 441,
## 3540 / 3539; items.md "Scrolling" 5).
const SCROLL_LINES: Dictionary = {
	Scrolls.Result.SUCCEEDED: [
		"The %s lights up, and its mysterious energies transfer to %s.",
		"The scroll lights up, and then its mysterious power has been transferred to the item.",
	],
	Scrolls.Result.FAILED: [
		"The %s lights up, but nothing happens to %s.",
		"The scroll lights up, but the item winds up as if nothing happened.",
	],
	Scrolls.Result.DESTROYED: [
		"The power of %s has destroyed %s.",
		"The item is destroyed due to the overwhelming power of the scroll.",
	],
	Scrolls.Result.CANNOT_USE: ["In %s, you cannot use %s.", "Cannot be used on this item."],
}
## A meso drop needs a foothold this far above the character's feet or lower.
const MESO_DROP_FLOOR_RISE: int = 10

## When the last effect item was turned on (Time.get_ticks_msec).
var _effect_item_on_ms: int = -EFFECT_ITEM_GAP_MS


func register(router: MessageRouter) -> void:
	router.on(Packet.SCROLL_RESULT, _show_scroll_result)
	router.on(Packet.STAT_RESET_RESULT, _on_stat_reset_result)
	router.on(Packet.ITEM_COOLDOWN, _on_item_cooldown)
	router.on(Packet.EFFECT_ITEM, _on_effect_item)


## The inventory window's requests (items used, moved, dropped; scrolls, reset scrolls, weather, effect items,
## Portable Storage) and what it asks about the character and the map.
func bind_hud() -> void:
	hud.item_window.weather_requested.connect(_ask_weather)
	hud.item_window.stat_reset_requested.connect(_ask_stat_reset)
	hud.item_window.effect_item_toggled.connect(_toggle_effect_item)
	hud.item_window.portable_storage_requested.connect(
		func(slot: int) -> void:
			hud.ask_yes_no(
				PORTABLE_STORAGE_ASK,
				func() -> void:
					_use_portable_storage(slot),
			),
	)
	hud.item_window.script_item_used.connect(
		func(tab: int, slot: int, item_id: int) -> void:
			if field.connection != null and hud.exclusive_gate.begin(field.player_stats.hp > 0):
				field.connection.send(InventoryPackets.script_item(tab, slot, item_id)),
	)
	hud.item_window.move_requested.connect(_on_item_move_requested)
	hud.item_window.meso_drop_requested.connect(_on_meso_drop_requested)
	hud.item_window.chair_requested.connect(
		func(item_id: int) -> void:
			if field.player != null:
				field.player.use_chair(item_id),
	)
	hud.item_window.scroll_requested.connect(
		func(scroll_slot: int, tab: int, equip_position: int) -> void:
			send(InventoryPackets.scroll(scroll_slot, tab, equip_position)),
	)
	hud.item_window.use_requested.connect(
		func(slot: int, item_id: int) -> void:
			if field.connection != null:
				Sfx.play_item_use(field, item_id)
				field.connection.send(InventoryPackets.use_item(slot, item_id)),
	)
	hud.item_window.message_wanted.connect(
		func(text: String) -> void:
			hud.chat_log.add_line(text, ChatType.SYSTEM),
	)
	hud.item_window.notice_wanted.connect(hud.show_notice)
	hud.item_window.arrange_requested.connect(
		func(tab: int, sorted: bool) -> void:
			send(InventoryPackets.arrange_items(Packet.SORT_ITEMS if sorted else Packet.GATHER_ITEMS, tab)),
	)
	hud.item_window.question_wanted.connect(hud.ask_yes_no)
	hud.item_window.cosmetic_preview_wanted.connect(_show_cosmetic_preview)
	hud.item_window.stamp_item_used.connect(
		func(slot: int, _item_id: int) -> void:
			field.connection.send(CashShopPackets.cash_shop(CashShopRules.Action.USE_STAMP_ITEM, { "slot": slot })),
	)
	# The first foothold at the character's x at least y − 10 high, at any depth (items.md 10).
	hud.item_window.has_floor_below = func() -> bool:
		return field.player != null and field.player.controller.space.find_foothold_below(
				int(field.player.controller.x),
				int(field.player.controller.y) - MESO_DROP_FLOOR_RISE,
			)[0] != null
	hud.item_window.get_field_limit = func() -> int:
		return field.player.controller.space.field_limit if field.player != null else 0
	hud.item_window.get_drop_refusal = func(item_id: int) -> String:
		return field.trade_client.get_drop_refusal(item_id) if field.trade_client != null else ""
	hud.item_window.get_map_id = func() -> int:
		return field.map_id
	# In the client's order: an attack or skill playing (SP 166), then already transformed or climbing (silent).
	hud.item_window.get_morph_refusal = func() -> int:
		if field.player == null:
			return ItemWindow.MORPH_SILENT
		if field.player.avatar.is_playing_once():
			return ItemWindow.MORPH_BUSY
		if field.player.is_morphed() or field.player.controller.ladder_rope != null:
			return ItemWindow.MORPH_SILENT
		return ItemWindow.MORPH_OK
	hud.item_window.get_map_info = func() -> MapInfoData:
		return field.player.map_info if field.player != null else null
	hud.item_window.can_use_cosmetic = func(item: ItemData) -> bool:
		var style: int = int(item.spec.get("cosmetic", 0))
		@warning_ignore("integer_division")
		var is_hair: bool = style / 10000 == 3
		var gender: int = Beauty.get_style_gender(style)
		if style <= 0 or field.player == null or (is_hair and gender != -1 and gender != field.player_stats.gender):
			return false
		for entry: Variant in field.player.look:
			if str((entry as Array)[0]) == ("Hair" if is_hair else "Face") and int((entry as Array)[1]) == style:
				return false
		return true
	hud.item_window.get_citizenship_town = func() -> int:
		return Citizenship.get_active_town(field.quests.records.ex.get(Citizenship.RECORD, ""))
	hud.item_window.is_in_house = func() -> bool:
		return field.housing_client != null and field.housing_client.is_in_house()
	hud.item_window.is_battle_locked = field.is_battle_locked
	hud.item_window.is_dead = func() -> bool:
		return field.player != null and MoveAction.get_action(field.player.controller.move_action) == MoveAction.DEAD


## Portable Storage after its Yes (items.md "Portable Storage"): busy, dead or within 500 ms → SP 246; cooling down
## → SP 3999 with the time left; under its reqLevel → SP 2207; an item window open → SP 132 (chat).
func _use_portable_storage(slot: int) -> void:
	var item: ItemData = Assets.item(StorageRules.PORTABLE_STORAGE)
	if field.connection == null or item == null:
		return
	if not hud.exclusive_gate.can_send(field.player_stats.hp > 0, PORTABLE_STORAGE_GAP_MS):
		hud.show_notice(PetClient.BUSY)
		return
	var left_ms: int = hud.item_window.get_cooldown_left(item)
	if left_ms > 0:
		hud.show_notice(PORTABLE_STORAGE_COOLING % _format_wait(left_ms))
		return
	if field.player_stats.level < int(item.info.get("reqLevel", 0)):
		hud.show_notice(AP_RESET_LEVEL_LOW)
		return
	# Any item dialog open refuses it (chat SP 132; items.md 5 Portable Storage 2).
	if hud.is_item_dialog_open():
		hud.chat_log.add_line(BUSY_ELSEWHERE, ChatType.SYSTEM)
		return
	hud.exclusive_gate.begin(field.player_stats.hp > 0, PORTABLE_STORAGE_GAP_MS)
	field.connection.send(InventoryPackets.portable_storage(slot))


## [param ms] as the cooldown text (M: CW's time format isn't pinned): "N min" or, under a minute, "N sec".
static func _format_wait(ms: int) -> String:
	@warning_ignore("integer_division")
	var seconds: int = ceili(ms / 1000.0)
	@warning_ignore("integer_division")
	return "%d min" % ceili(seconds / 60.0) if seconds >= 60 else "%d sec" % seconds


## An effect item (ui-windows.md item keys, 501): pressing the one that is on turns it off; refused while
## transformed (the transform notice) and, silently, within 2000 ms of the last turn-on. Shown at once.
func _toggle_effect_item(item_id: int, slot: int) -> void:
	if field.player == null or field.player.refuse_while_morphed():
		return
	var now: int = Time.get_ticks_msec()
	if now - _effect_item_on_ms < EFFECT_ITEM_GAP_MS:
		return
	var shown: int = 0 if field.player.effect_item_id == item_id else item_id
	if shown != 0:
		_effect_item_on_ms = now
	field.player.set_effect_item(shown)
	send(InventoryPackets.effect_item_use(shown, slot))


## A reset scroll: the client's checks (AP: level 10, something to reset; SP: a job skill learned), then its
## Yes / No and the request through the exclusive gate, 500 ms apart for AP and 200 ms for SP (silent; items.md
## "Special consumables" 3).
func _ask_stat_reset(slot: int, item_id: int) -> void:
	if field.player_stats == null or field.player_stats.hp <= 0:
		return
	var ap: bool = item_id == StatReset.AP_RESET
	if ap and field.player_stats.level < StatReset.AP_RESET_LEVEL:
		hud.show_notice(AP_RESET_LEVEL_LOW)
		return
	if not StatReset.can_use(field.player_stats, item_id):
		hud.show_notice(AP_RESET_NOTHING if ap else SP_RESET_NOTHING)
		return
	hud.ask_yes_no(
		AP_RESET_ASK if ap else SP_RESET_ASK,
		func() -> void:
			var gap_ms: int = AP_RESET_GAP_MS if ap else SP_RESET_GAP_MS
			if field.connection != null and hud.exclusive_gate.begin(field.player_stats.hp > 0, gap_ms):
				field.connection.send(InventoryPackets.stat_reset(slot, item_id)),
	)


## A weather item: refused within 2000 ms of the last weather (SP 180) and on field-limit bit 14 maps (SP 182);
## then the attached message (SP 1114; empty cancels), or "Are you sure you want to use it?" (SP 4874) for a
## template without "%s", goes with the use; a request within 500 ms of the last says SP 246, and a sent one plays
## UseShopItem (field.md "Weather" 1). The chat ban's Yes / No (SP 1338) isn't there: the clone has no chat bans.
func _ask_weather(slot: int, item_id: int) -> void:
	if Time.get_ticks_msec() - hud.weather_started_ms < WeatherItems.START_GAP_MS:
		hud.show_notice(WEATHER_RUNNING)
		return
	if hud.item_window.get_field_limit.call() & MapInfoData.FieldLimit.NO_WEATHER:
		hud.show_notice(ItemWindow.NOT_ON_THIS_MAP)
		return
	var send_use: Callable = func(text: String) -> void:
		if field.connection == null:
			return
		if not hud.exclusive_gate.begin(field.player_stats.hp > 0):
			hud.show_notice(PetClient.BUSY)
			return
		field.connection.send(InventoryPackets.weather_use(slot, item_id, text))
		Sfx.play(field, "Game/UseShopItem")
	var item: ItemData = Assets.item(item_id)
	if item != null and not item.message.contains("%s"):
		hud.ask_yes_no(
			WEATHER_CONFIRM,
			func() -> void:
				send_use.call(""),
		)
		return
	hud.ask_text(
		WEATHER_PROMPT,
		WeatherItems.MAX_LENGTH,
		func(text: String) -> void:
			if not text.is_empty():
				send_use.call(text),
	)


## A direct cosmetic coupon's preview: the look before and with the coupon's style, then [param use] on Confirm.
func _show_cosmetic_preview(item_id: int, use: Callable) -> void:
	var item: ItemData = Assets.item(item_id)
	if field.player == null or item == null:
		return
	var style: int = int(item.spec.get("cosmetic", 0))
	@warning_ignore("integer_division")
	var kind: String = Beauty.HAIR if style / 10000 == 3 else Beauty.FACE
	var preview := BeautyResultDialog.create(
		0,
		COSMETIC_QUESTION % item.item_name,
		field.player.look,
		Beauty.swap_look(field.player.look, kind, style),
		true,
	)
	preview.answered.connect(
		func(confirmed: bool) -> void:
			if confirmed:
				use.call(),
	)
	hud.show_dialog(preview)


## Sends an inventory window's move or drop; a drop happens where the character stands.
func _on_item_move_requested(tab: int, source: int, destination: int, count: int) -> void:
	if field.connection == null:
		return
	var at := Vector2i.ZERO
	if field.player != null:
		at = Vector2i(int(field.player.controller.x), int(field.player.controller.y))
	field.connection.send(InventoryPackets.item_move(tab, source, destination, count, at.x, at.y))


## Sends a meso drop (the window checked the foothold: decomp/spec/items.md 10).
func _on_meso_drop_requested(amount: int) -> void:
	if field.connection == null or field.player == null:
		return
	field.connection.send(
		InventoryPackets.meso_drop(amount, int(field.player.controller.x), int(field.player.controller.y))
	)


## A scroll result (SCROLL_RESULT; items.md "Scrolling" 4-5), on arrival: the scrolling character plays
## Enchant/Success or Enchant/Failure (everyone sees it; only the local one hears it), and the local character gets
## the light-red line, naming both items when both ids are known (the 3540 form names the equip, then the scroll).
func _show_scroll_result(message: Dictionary) -> void:
	var result: int = int(message["result"])
	# Everyone in the map sees a scroll result (remote-players.md 6); only the user hears it and reads the line.
	if field.connection == null or int(message["character_id"]) != field.connection.character_id:
		var scrolled: RemoteCharacter = field.remote_characters.get(int(message["character_id"]))
		if scrolled != null and result != Scrolls.Result.CANNOT_USE:
			scrolled.play_scroll_result(result == Scrolls.Result.SUCCEEDED, false)
		return
	if field.player != null:
		field.player.play_scroll_result(result == Scrolls.Result.SUCCEEDED, true)
	var scroll: ItemData = Assets.item(int(message["scroll_id"]))
	var equip: ItemData = Assets.item(int(message["equip_id"]))
	var lines: Array = SCROLL_LINES.get(result, SCROLL_LINES[Scrolls.Result.CANNOT_USE])
	if scroll == null or equip == null:
		hud.chat_log.add_line(lines[1], ChatType.SYSTEM)
	elif result == Scrolls.Result.CANNOT_USE:
		hud.chat_log.add_line(lines[0] % [equip.item_name, scroll.item_name], ChatType.SYSTEM)
	else:
		hud.chat_log.add_line(lines[0] % [scroll.item_name, equip.item_name], ChatType.SYSTEM)


func _on_stat_reset_result(message: Dictionary) -> void:
	var ap_result: bool = int(message["item_id"]) == StatReset.AP_RESET
	if message["success"]:
		hud.show_notice(AP_RESET_DONE if ap_result else SP_RESET_DONE)
	else:
		hud.show_notice(AP_RESET_FAILED if ap_result else SP_RESET_FAILED)


func _on_item_cooldown(message: Dictionary) -> void:
	hud.item_window.set_cooldown(int(message["item_id"]), bool(message["removed"]), int(message["duration_ms"]))


func _on_effect_item(message: Dictionary) -> void:
	var shown_on: CharacterView = field.get_character(int(message["character_id"]))
	if shown_on != null and shown_on.effect_item_id != int(message["item_id"]):
		shown_on.set_effect_item(int(message["item_id"]))
