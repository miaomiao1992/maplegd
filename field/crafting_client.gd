## The client's half of crafting (ui-windows.md 84 and its deep dive): the Crafting Journal opens from a tool (NPC
## 800010 + profession, on its tab, no NPC talk), the Crafting key / Shortcut menu (the last tab) or when a profession
## is learned (on its tab). A craft is checked first, in order: the 500 ms gate, the ingredients × count, the additive,
## the mesos × count, room for the result, the skill level and standing near the tool (90 px across, 50 up or down);
## a failure shows its notice. Each item plays the avatar's "craft" action with the profession's Crafting<Profession>
## sound (played again each time it ends while the craft runs) and a gauge over the character for the recipe's
## ProcessTimeMS, then asks the server to finish (200 ms gate);
## each finished item plays CraftingCompleted (no expression; live), the count box shows the
## items left, and the next one starts until the count is done. Cancel, closing the window or a server error stop it;
## an error shows its notice (SP 5993, 6021-6027, 6046). The character can't move while crafting: it finishes or
## cancels first (live).
class_name CraftingClient
extends FieldClient

const REQUEST_GAP_MS: int = 500
const FINISH_GAP_MS: int = 200
## The notices by reply code (SP 5993, 6021-6027, 6046).
const CODE_TEXTS: Dictionary[int, String] = {
	1: "An unknown error has occurred.",
	2: "An error occurred. Please try again.",
	3: "You do not have enough materials to craft this item.",
	4: "You do not have enough inventory space to craft this item.",
	5: "Crafting Process is already underway. Please wait until it's finished before crafting again.",
	6: "Your skill level is not high enough to craft this item.",
	7: "You do not have enough mesos to craft this item.",
	9: "Crafting is only available near crafting tools.",
	10: "This function is currently unavailable.",
}
## Crafting<Profession> sounds (Sound/Game.img; Arcforge's is spelled "Archforge").
const SOUNDS: Array[String] = [
	"Game/CraftingSmithing",
	"Game/CraftingWeaponcrafting",
	"Game/CraftingTailoring",
	"Game/CraftingWoodcrafting",
	"Game/CraftingLeatherworking",
	"Game/CraftingArchforge",
]
const COMPLETED_SOUND: String = "Game/CraftingCompleted"
## The craft sound repeats no faster than this (a sound without a known length).
const MIN_SOUND_REPEAT_MS: int = 500
const UNLOCK_EFFECT: String = "CraftingUnlock"
const UNLOCK_SOUND: String = "Game/CraftingUnlock"
const CRY: int = 4
const RESULT_EXPRESSION_MS: int = 2000

var _window: CraftingWindow
var _last_tab: int = 0
var _last_request_ms: int = -REQUEST_GAP_MS
var _last_finish_ms: int = -FINISH_GAP_MS
## The craft in progress: its recipe, the items left and when the current one finishes (field time).
var _recipe: Dictionary = { }
var _left: int = 0
var _finish_at_ms: int = -1
var _waiting: bool = false
## When the craft sound plays again (field time).
var _next_sound_ms: int = 0
var _gauge: CraftingGauge


func is_crafting() -> bool:
	return not _recipe.is_empty()


## A tool's click: the window on its profession's tab (true when [param npc_id] is a tool).
func open_tool(npc_id: int) -> bool:
	var profession: int = Crafting.get_profession_of_station(npc_id)
	if profession < 0:
		return false
	open(profession)
	return true


## The Crafting key / Shortcut menu entry: opens the window on the last tab, or closes it.
func toggle() -> void:
	if is_instance_valid(_window):
		_window.close_requested.emit()
	else:
		open(_last_tab)


func open(profession: int) -> void:
	_last_tab = profession
	if is_instance_valid(_window):
		if not is_crafting():
			_window.show_profession(profession)
		hud.raise_window(_window)
		return
	_window = CraftingWindow.create(profession)
	_feed_window()
	_window.craft_requested.connect(_on_craft_requested)
	_window.cancel_requested.connect(cancel)
	var window: CraftingWindow = _window
	_window.close_requested.connect(
		func() -> void:
			cancel()
			_last_tab = window.profession
			window.queue_free()
			if _window == window:
				_window = null,
	)
	hud.show_room(_window)


## Stops the craft in progress (Cancel, the window closing, a map change).
func cancel() -> void:
	if not is_crafting():
		return
	send(CraftPackets.craft(Crafting.CANCEL))
	_stop()


## The Crafting Journal key.
func bind_hud() -> void:
	hud.crafting_wanted.connect(toggle)


## The crafting messages from the server.
func register(router: MessageRouter) -> void:
	router.on(Packet.CRAFT_RESULT, _on_result)
	router.on(Packet.PROFESSION, _on_profession)


## A new profession skill (the skill-record change): the window opens on its tab (ui-windows.md 84).
func on_skills_changed(skills: Dictionary, previous: Dictionary) -> void:
	for skill_id: Variant in skills:
		var profession: int = Crafting.get_profession_of_skill(int(skill_id))
		if profession >= 0 and not previous.has(int(skill_id)):
			# Learning a profession plays Effect/BasicEff.img/CraftingUnlock with its sound (the user, 2026-10-28).
			if field.player != null:
				field.player.play_basic_effect(UNLOCK_EFFECT, UNLOCK_SOUND, true)
			open(profession)
	_refresh()


## The inventory or mesos changed: the counts and buttons follow.
func refresh() -> void:
	_refresh()


## Steps the craft on the field's clock: plays the action and sends the finish when the item's time is up.
func tick(now_ms: int) -> void:
	if not is_crafting() or _is_instant():
		return
	var player: Player = field.player
	if player != null and not player.avatar.is_playing_once():
		player.avatar.play_once(&"craft", MoveAction.is_facing_left(player.controller.move_action))
	# The profession's sound plays again each time it ends, as long as the craft runs (the user, 2026-10-28).
	if player != null and now_ms >= _next_sound_ms:
		_play_craft_sound(now_ms)
	if _gauge != null and is_instance_valid(_gauge):
		_gauge.progress = 1.0 - clampf(
			float(_finish_at_ms - now_ms) / maxf(float(_recipe["process_ms"]), 1.0),
			0.0,
			1.0,
		)
	if not _waiting and now_ms >= _finish_at_ms and now_ms - _last_finish_ms >= FINISH_GAP_MS:
		_last_finish_ms = now_ms
		_waiting = true
		send(CraftPackets.craft(Crafting.FINISH))


func _on_craft_requested(profession: int, key: int, additive: bool, count: int) -> void:
	var now: int = Time.get_ticks_msec()
	if is_crafting() or now - _last_request_ms < REQUEST_GAP_MS:
		return
	var recipe: Dictionary = Crafting.get_recipe(key)
	if recipe.is_empty():
		return
	var notice: String = _check(recipe, additive, count)
	if not notice.is_empty():
		# "Not near a tool" (SP 6027) is a chat line; CheckCanCraft's other failures are notices (audit P56-12).
		if notice == CODE_TEXTS[Crafting.NOT_NEAR]:
			hud.chat_log.add_line(notice, ChatType.SYSTEM)
		else:
			hud.show_notice(notice)
		return
	_last_request_ms = now
	send(
		CraftPackets.craft(
			Crafting.START,
			{ "profession": profession, "key": key, "additive": additive, "count": count },
		)
	)


## The client's checks before sending, in the client's order; the notice of the first failing one, "" when all pass.
func _check(recipe: Dictionary, additive: bool, count: int) -> String:
	var stats: CharacterStats = field.player_stats
	var wanted: int = maxi(count, 1)
	for ingredient: Array in recipe["ingredients"]:
		if _count_item(int(ingredient[0])) < int(ingredient[1]) * wanted:
			return CODE_TEXTS[Crafting.MATERIALS]
	if additive and _count_item(int(recipe["additive"])) < int(recipe["additive_count"]) * wanted:
		return CODE_TEXTS[Crafting.MATERIALS]
	if stats.meso < int(recipe["meso"]) * wanted:
		return CODE_TEXTS[Crafting.MESOS]
	if not _has_room(int(recipe["result"])):
		return CODE_TEXTS[Crafting.INVENTORY]
	if int(stats.skills.get(int(recipe["skill"]), 0)) < int(recipe["skill_level"]):
		return CODE_TEXTS[Crafting.SKILL_LEVEL]
	if not _is_near_tool(int(recipe["profession"])):
		return CODE_TEXTS[Crafting.NOT_NEAR]
	return ""


func _on_result(message: Dictionary) -> void:
	var code: int = int(message.get("code", Crafting.UNKNOWN))
	if code != Crafting.SUCCESS:
		var crafting: bool = is_crafting()
		_stop()
		# The server's refusals go to chat (type 11: OnCraftResult → ShowResultMessage(…, 0); audit P56-12); only
		# the client's own pre-checks are modal.
		hud.chat_log.add_line(CODE_TEXTS.get(code, CODE_TEXTS[Crafting.UNKNOWN]), ChatType.SYSTEM)
		if crafting:
			_set_expression(CRY)
		return
	match int(message.get("action", -1)):
		Crafting.START:
			_recipe = Crafting.get_recipe(int(message.get("key", 0)))
			_left = int(message.get("count", 1))
			_begin_item()
		Crafting.FINISH:
			_waiting = false
			var player: Player = field.player
			# Instant crafts (dev tools) all finish in one go: one completion sound for the run.
			if player != null and (not _is_instant() or int(message.get("left", 0)) <= 0):
				Sfx.play(player, COMPLETED_SOUND)
			# No expression on a finished item (live, the user 2026-10-28).
			_left = int(message.get("left", 0))
			if is_instance_valid(_window):
				# The box shows total − done, so "0" once the run ends (OnCraftResult; audit CIV-7).
				_window.set_count(_left)
			if _left > 0:
				_begin_item()
			else:
				_stop(true)


## A profession's new level and EXP: a level-up plays CraftingLevelUp.
func _on_profession(message: Dictionary) -> void:
	var stats: CharacterStats = field.player_stats
	var skill_id: int = int(message["skill_id"])
	stats.skills[skill_id] = int(message["level"])
	stats.profession_exp[skill_id] = int(message["exp"])
	var player: Player = field.player
	if bool(message.get("leveled", false)) and player != null:
		player.play_basic_effect("CraftingLevelUp", "Game/CraftingLevelUp", true)
	_refresh()


func _begin_item() -> void:
	var player: Player = field.player
	var now: int = field.time_ms
	_finish_at_ms = now + int(_recipe["process_ms"])
	_waiting = false
	if _is_instant():
		# The server finishes every item on its own: no gauge, animation or craft sound.
		_waiting = true
	elif player != null:
		# The next item doesn't restart a sound still playing.
		if now >= _next_sound_ms:
			_play_craft_sound(now)
		player.avatar.play_once(&"craft", MoveAction.is_facing_left(player.controller.move_action))
		if _gauge == null or not is_instance_valid(_gauge):
			_gauge = CraftingGauge.create()
			player.add_child(_gauge)
		_gauge.position = Vector2(0, -player.avatar.get_height())
		_gauge.progress = 0.0
	if is_instance_valid(_window):
		_window.crafting = true
		_window.refresh()


## The dev tools' instant crafts (admins only; the server finishes every item at once).
func _is_instant() -> bool:
	return (
		field.dev_tools != null and field.dev_tools.admin and bool(field.dev_tools.settings.get("instant_craft", false))
	)


## Plays the profession's craft sound at [param now_ms] and times its next play for when it ends.
func _play_craft_sound(now_ms: int) -> void:
	var sound: String = SOUNDS[int(_recipe["profession"])]
	Sfx.play(field.player, sound)
	var stream: AudioStream = Assets.sound(sound)
	var length_ms: int = int(stream.get_length() * 1000.0) if stream != null else 0
	_next_sound_ms = now_ms + maxi(length_ms, MIN_SOUND_REPEAT_MS)


## A map change: the craft ends here without telling the server (it has already stopped).
func on_map_left() -> void:
	if is_crafting():
		_stop()


## Ends the craft: a [param completed] one plays the gauge's end, otherwise it goes at once.
func _stop(completed: bool = false) -> void:
	_next_sound_ms = 0
	_recipe = { }
	_left = 0
	_waiting = false
	if _gauge != null and is_instance_valid(_gauge):
		if completed:
			_gauge.finish()
		else:
			_gauge.queue_free()
	_gauge = null
	if is_instance_valid(_window):
		_window.crafting = false
		_window.refresh()


func _set_expression(expression: int) -> void:
	var player: Player = field.player
	if player != null:
		player.avatar.set_expression(expression, RESULT_EXPRESSION_MS)


func _feed_window() -> void:
	if not is_instance_valid(_window):
		return
	var stats: CharacterStats = field.player_stats
	_window.levels = { }
	_window.exps = { }
	for profession: int in Crafting.PROFESSION_NAMES.size():
		var skill_id: int = Crafting.get_skill(profession)
		if stats.skills.has(skill_id):
			_window.levels[skill_id] = int(stats.skills[skill_id])
			_window.exps[skill_id] = int(stats.profession_exp.get(skill_id, 0))
	_window.mesos = stats.meso
	_window.stats = stats
	_window.count_of = _count_item


func _refresh() -> void:
	_feed_window()
	if is_instance_valid(_window):
		_window.refresh()


func _count_item(item_id: int) -> int:
	var inventory: Dictionary = field.inventory
	var total: int = 0
	var slots: Dictionary = inventory.get(ItemData.get_tab(item_id), { })
	for slot: Variant in slots:
		if int(slot) > 0 and int((slots[slot] as Array)[0]) == item_id:
			total += int((slots[slot] as Array)[1])
	return total


## Whether the result's tab has a free slot or a stack of it with room (assumed: one result's worth).
func _has_room(item_id: int) -> bool:
	var inventory: Dictionary = field.inventory
	var slots: Dictionary = inventory.get(ItemData.get_tab(item_id), { })
	var item: ItemData = Assets.item(item_id)
	var slot_max: int = item.get_slot_max() if item != null else 1
	for slot: int in range(1, ItemWindow.get_slot_count(ItemData.get_tab(item_id)) + 1):
		if not slots.has(slot):
			return true
		var entry: Array = slots[slot]
		if int(entry[0]) == item_id and int(entry[1]) < slot_max and ItemData.get_tab(item_id) != ItemData.Tab.EQUIP:
			return true
	return false


func _is_near_tool(profession: int) -> bool:
	var player: Player = field.player
	if player == null:
		return false
	# The dev tools' "craft anywhere" switch (the server checks it too).
	if field.dev_tools != null and field.dev_tools.admin and bool(field.dev_tools.settings.get("craft_anywhere", false)):
		return true
	var at := Vector2(player.controller.x, player.controller.y)
	for npc: Npc in field.npcs:
		if (
			is_instance_valid(npc) and npc.template_id == Crafting.get_station(profession)
			and npc.visible and Crafting.is_near(at, npc.position)
		):
			return true
	return false
