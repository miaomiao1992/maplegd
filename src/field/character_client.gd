## The local character's state as the server sends it (characters.md, exp.md, buffs.md, items.md): stats and the
## whole character, appearance, skills and their cooldowns, key settings and presets, inventory changes and slot
## counts, buffs and diseases, the system messages (EXP, mesos, fame, pickups, SP), its own effects, death and
## revive in town, sitting, character info and fame; and the HUD requests that change them.
class_name CharacterClient
extends FieldClient

## The disease chat lines (StringPool 2062, 2070, 2063, 2065, 2069, 2071; Slow has none).
const DISEASE_LINES: Dictionary[int, String] = {
	TemporaryStats.SEAL: "You skill has been sealed up, making you unable to use it.",
	TemporaryStats.DARKNESS: "You have been cursed, so your attack misses.",
	TemporaryStats.WEAKNESS: "You've been weakened, making you unable to jump.",
	TemporaryStats.STUN: "You've been stunned and are temporarily unable to move.",
	TemporaryStats.CURSE: "You've been cursed, so the amount of EXP you'll receive will decrease.",
	TemporaryStats.POISON: "You have been poisoned, so your HP will slowly decrease.",
}
const EXP_LOST: String = "You have lost %d EXP for dying"
const EXP_LOST_HINT: String = (
	"You have died and lost EXP. You can purchase a Safety Charm from the Cash Shop to prevent EXP loss upon death."
)
const CHARM_SAVED: String = "The EXP did not drop after using %s item."
const SAFETY_CHARM_NAME: String = "Safety Charm"
const REVIVE_PENDING_MS: int = 2000
## System message texts (StringPool 191, 223, 234, 240, 2118).
const EXP_MESSAGE: String = "You received EXP (+%d)"
## A contribution gain (SP 6061).
const CONTRIBUTION_LINE: String = "You have gained %s Contribution (+%d)"
const FAME_RAISED: String = "You have raised '%s''s level of fame."
const FAME_DROPPED: String = "You have dropped '%s''s level of fame."
const FAME_BAD_NAME: String = "The user name is incorrectly entered."
const FAME_LOW_LEVEL: String = "Users under level %d are unable to raise or lower fame."
const FAME_TODAY: String = "You can't raise or drop a level of fame anymore for today."
const FAME_THIS_MONTH: String = "You can't raise or drop a level of fame of that character anymore for this month."
const FAME_WAS_RAISED: String = "'%s' has raised '%s''s level of fame."
const FAME_WAS_DROPPED: String = "'%s' has dropped '%s''s level of fame."
const FAME_ERROR: String = "The level of fame has neither been raised or dropped due to an unexpected error."
## The party bonus line (SP 2624, exp.md 4).
const PARTY_EXP_MESSAGE: String = "Bonus EXP for PARTY (+%d)"
## The SP gained message (decomp/spec/exp.md 16: CW always uses this text).
const SP_MESSAGE: String = "You have earned some Level (%d) Job Advancement SP! (+%d)"
const MESO_MESSAGE: String = "You have gained mesos (+%d)"
const ITEM_MESSAGE: String = "%s x%d earned."
const INVENTORY_FULL_MESSAGE: String = "You can't get anymore items."
const UNAVAILABLE_MESSAGE: String = "This item is unavailable for pick-up."
## A meso pickup refused at the meso cap (pickup result 5, SP 4791; drops.md 25).
const MESO_CAP_MESSAGE: String = "You can't pick up the mesos, because you've already reached your maximum amount."
## Quest gain lines (SP 223 / 228 mesos, 221 / 222 fame, 234 / 237 items, 26-29 tab names).
const MESO_GAINED: String = "You have gained mesos (+%d)"
const MESO_LOST: String = "You have lost mesos (%d)"
const FAME_GAINED: String = "You have gained fame. (+%d)"
const FAME_LOST: String = "You have lost fame (%d)"

## The fame buttons' block (after a fame or "today"; lifted by a stage change) and the last character click.
var fame_blocked: bool = false
## Whether [member player_skill_keys] were bound already.
var _debug_keys_sent: bool = false
var _revive_pending_until_ms: int = 0


func register(router: MessageRouter) -> void:
	router.on(Packet.STAT_CHANGED, _on_stat_changed)
	router.on(Packet.KEY_MAP, _apply_key_map)
	router.on(Packet.KEY_PRESET, _on_key_preset)
	router.on(Packet.SKILL_CHANGED, _on_skill_changed)
	router.on(Packet.INVENTORY_OPERATION, _on_inventory_operation)
	router.on(Packet.INVENTORY_SLOTS, _on_inventory_slots)
	router.on(Packet.MESSAGE, _show_system_message)
	router.on(Packet.DEATH_DIALOG, _on_death_dialog)
	router.on(Packet.APPEARANCE, _on_appearance)
	router.on(Packet.CHARACTER_DATA, _on_character_data)
	router.on(Packet.EXP_CHANGED, _on_exp_changed)
	router.on(Packet.SAFETY_CHARM_USED, _on_safety_charm_used)
	router.on(Packet.TEMPORARY_STAT_SET, _set_temporary_stats)
	router.on(Packet.TEMPORARY_STAT_RESET, _on_temporary_stat_reset)
	router.on(Packet.USER_EFFECT, _on_user_effect)
	router.on(Packet.SKILL_COOLDOWN, _on_skill_cooldown)
	router.on(Packet.SIT_RESULT, _on_sit_result)
	router.on(Packet.CHARACTER_INFO, _on_character_info)
	router.on(Packet.FAME_RESULT, _show_fame_result)


## The character's own requests from the HUD: fame, key and quick slot changes, presets, SP and AP, buff
## cancels, and the stat window's weapon and ammunition.
func bind_hud() -> void:
	hud.fame_wanted.connect(
		func(character_id: int, up: bool) -> void:
			send(FamePackets.fame(character_id, up)),
	)
	hud.buff_tray.cancel_requested.connect(
		func(skill_id: int) -> void:
			send(SkillPackets.skill_cancel(skill_id)),
	)
	hud.quick_slot.bindings_dropped.connect(
		func(changes: Dictionary) -> void:
			send(KeyMapPackets.change_key_map(hud.key_router.settings.active, changes)),
	)
	hud.quick_slot.pad_bindings_dropped.connect(
		func(changes: Dictionary) -> void:
			send(KeyMapPackets.change_key_map(KeySettingsData.CONTROLLER_PRESET, changes)),
	)
	hud.key_binding_window.changes_confirmed.connect(
		func(preset: int, changes: Dictionary) -> void:
			send(KeyMapPackets.change_key_map(preset, changes)),
	)
	hud.key_binding_window.preset_wanted.connect(
		func(preset: int) -> void:
			send(KeyMapPackets.select_key_preset(preset)),
	)
	var send_quick_slot_keys: Callable = func(keys: Array[int]) -> void:
		hud.refresh_quick_slot()
		send(KeyMapPackets.change_quick_slot_keys(keys))
	hud.quick_slot_keys_changed.connect(send_quick_slot_keys)
	hud.key_binding_window.quick_slot_keys_confirmed.connect(send_quick_slot_keys)
	hud.preset_wanted.connect(
		func(preset: int) -> void:
			send(KeyMapPackets.select_key_preset(preset)),
	)
	hud.skill_window.sp_requested.connect(
		func(skill_id: int, count: int) -> void:
			send(SkillPackets.skill_up(skill_id, count)),
	)
	hud.stat_window.get_weapon_id = func() -> int:
		return field.player.weapon.id if field.player != null and field.player.weapon != null else 0
	hud.stat_window.get_projectile_attack = func() -> int:
		var found: Array = field.player.find_bullet(1) if field.player != null else []
		var ammo: BulletData = field.player.get_bullet(found) if field.player != null else null
		return ammo.get_attack() if ammo != null else 0
	hud.stat_window.ap_requested.connect(
		func(stat: String, amount: int) -> void:
			send(CharacterPackets.ability_up(stat, amount)),
	)


func _on_stat_changed(message: Dictionary) -> void:
	if (message["stats"] as Dictionary).has("meso"):
		field.player_shop_client.set_mesos.call_deferred(int(message["stats"]["meso"]))
		if field.crafting_client != null:
			field.crafting_client.refresh.call_deferred()
	# The Party HP window shows the character's own HP (once the change is applied).
	if field.party_client.is_in_party() and (message["stats"] as Dictionary).has("hp"):
		field.remotes.refresh_party_hp_window.call_deferred()
	# Only a real job change opens the skill window (entering a map resends every stat).
	if message["stats"].has("job") and int(message["stats"]["job"]) != field.player_stats.job:
		hud.open_skill_window_on_job()
	var old_level: int = field.player_stats.level
	if field.player != null:
		field.player.apply_stat_change(message["stats"])
	else:
		for key: String in message["stats"]:
			field.player_stats.set(key, message["stats"][key])
	# The quest helper opens on reaching level 2.
	if int(message["stats"].get("level", 0)) == 2 and old_level < 2 and hud.quest_helper != null:
		hud.quest_helper.visible = true
	if message["stats"].has("level") or message["stats"].has("job"):
		field.quest_client.refresh()
	if message["stats"].has("character_name") and field.player_tag != null:
		field.player_tag.lines = NameTag.character_lines(field.player_stats.character_name)
	if message["stats"].has("meso"):
		hud.item_window.refresh()
		field.npc_client.refresh_trade_window()
	refresh_stat_window()
	refresh_skill_window()
	# Stats decide which worn items are usable (the wearDisabled overlay).
	if hud.equipment_window != null and hud.equipment_window.visible:
		hud.equipment_window.refresh()
	field.announce_stats_changed((message["stats"] as Dictionary).keys())
	if message.get("exclusive", false):
		hud.exclusive_gate.clear()


## Takes the server's key settings. The first time, the scene's debug [member player_skill_keys] are bound on top
## in the active preset (and sent to the server like any key change).
func _apply_key_map(message: Dictionary) -> void:
	var settings: KeySettingsData = KeySettingsData.from_data(message["settings"])
	if not _debug_keys_sent and not field.player_skill_keys.is_empty():
		_debug_keys_sent = true
		var changes: Dictionary = { }
		for key: Key in field.player_skill_keys:
			for scan: int in ScanCodes.KEYS:
				if ScanCodes.KEYS[scan][0] == key and ScanCodes.KEYS[scan][1] == KEY_LOCATION_UNSPECIFIED:
					changes[scan] = [KeyMapData.Type.SKILL, field.player_skill_keys[key]]
					settings.get_active().bindings[scan] = changes[scan]
		send(KeyMapPackets.change_key_map(settings.active, changes))
	hud.key_router.settings = settings
	if hud.equipment_window != null:
		hud.equipment_window.pet_potions = settings.pet_potions.duplicate()
		hud.equipment_window.refresh()


func _on_key_preset(message: Dictionary) -> void:
	hud.key_router.select_preset(int(message["preset"]))
	if hud.key_binding_window != null:
		hud.key_binding_window.show_preset(int(message["preset"]))


func _on_skill_changed(message: Dictionary) -> void:
	var previous: Dictionary = field.player_stats.skills.duplicate()
	for skill_id: int in message["skills"]:
		field.player_stats.skills[skill_id] = int(message["skills"][skill_id])
	if field.crafting_client != null:
		field.crafting_client.on_skills_changed(message["skills"], previous)
	if field.player != null:
		field.player.apply_stat_change({ })
	refresh_skill_window()
	# CW redraws the stat window from the live stats every frame (passives change its totals).
	refresh_stat_window()
	if message.get("exclusive", false):
		hud.exclusive_gate.clear()


func _on_inventory_operation(message: Dictionary) -> void:
	var held_before: Dictionary[int, int] = field.quest_client.count_touched(int(message["tab"]), message["slots"])
	var tab_before: Dictionary = (field.inventory.get(int(message["tab"]), { }) as Dictionary).duplicate()
	Player.apply_inventory_change(field.inventory, int(message["tab"]), message["slots"])
	# The whole tab sent on entering a map (login included) is no gain.
	if not message.get("on_enter", false):
		hud.item_window.new_mark.note(
			int(message["tab"]),
			tab_before,
			field.inventory.get(int(message["tab"]), { }),
			(message["slots"] as Dictionary).keys(),
		)
	field.quest_client.show_item_progress(held_before)
	if field.crafting_client != null:
		field.crafting_client.refresh()
	if field.pet_client != null and int(message["tab"]) == ItemData.Tab.CASH:
		field.pet_client.on_cash_slots(message["slots"])
	elif field.pet_client != null and int(message["tab"]) == ItemData.Tab.DECO:
		field.pet_client.on_deco_slots()
	# A chair leaving the inventory stands the character up.
	if (
		field.player != null and field.player.chair_id != 0 and int(message["tab"]) == ItemData.Tab.SETUP
		and not (field.inventory.get(ItemData.Tab.SETUP, { }) as Dictionary)
		.values()
		.any(
			func(entry: Array) -> bool:
				return int(entry[0]) == field.player.chair_id,
		)
	):
		field.player.stand_up()
	if field.player != null and (message["slots"] as Dictionary).keys().any(
			func(slot: int) -> bool:
				return slot < 0,
		):
		field.player.refresh_equipment()
		field.player_tag.style = field.player.get_ring_value("nameTag")
	hud.item_window.refresh()
	if hud.equipment_window != null:
		hud.equipment_window.refresh()
	hud.refresh_quick_slot()
	field.npc_client.refresh_trade_window()
	field.quest_client.refresh()
	# Equipment and ammunition change the stat window's totals.
	refresh_stat_window()
	if message.get("exclusive", false):
		hud.exclusive_gate.clear()


func _on_inventory_slots(message: Dictionary) -> void:
	ItemWindow.slot_counts.clear()
	for tab: Variant in message["counts"]:
		ItemWindow.slot_counts[int(tab)] = int(message["counts"][tab])
	if hud.item_window != null:
		hud.item_window.refresh()


## Shows a system message (MESSAGE) as a side message: EXP gained, or a pickup's result.
func _show_system_message(message: Dictionary) -> void:
	if field.player == null:
		return
	var text: String = ""
	var color := Color.WHITE
	match int(message["type"]):
		MessagePackets.INC_EXP:
			# In chat (quest rewards): the base line goes to the chat log, gray (exp.md 4; Phase 3 audit QST-01).
			if bool(message.get("in_chat", false)):
				hud.chat_log.add_line(EXP_MESSAGE % int(message["exp"]), ChatType.GRAY)
				return
			text = EXP_MESSAGE % int(message["exp"])
			# Yellow unless the white flag is set (exp.md 4).
			if not bool(message.get("white", false)):
				color = SideMessages.EXP_COLOR
			# The party bonus follows in the EXP yellow (SP 2624), only when there is one.
			if int(message.get("party", 0)) > 0:
				hud.side_messages.add_line(text, color)
				text = PARTY_EXP_MESSAGE % int(message["party"])
				color = SideMessages.EXP_COLOR
		MessagePackets.INC_MESO:
			var mesos: int = int(message["amount"])
			hud.chat_log.add_line((MESO_GAINED % mesos) if mesos > 0 else (MESO_LOST % mesos), ChatType.GRAY)
		MessagePackets.INC_FAME:
			var fame: int = int(message["amount"])
			hud.chat_log.add_line((FAME_GAINED % fame) if fame > 0 else (FAME_LOST % fame), ChatType.GRAY)
		MessagePackets.DROP_PICKUP:
			match int(message["result"]):
				MessagePackets.PICKUP_MESOS:
					text = MESO_MESSAGE % int(message["count"])
				MessagePackets.PICKUP_ITEM:
					var item: ItemData = Assets.item(int(message["item_id"]))
					text = ITEM_MESSAGE % [
						item.item_name if item != null else str(message["item_id"]),
						int(message["count"]),
					]
				MessagePackets.PICKUP_INVENTORY_FULL:
					text = INVENTORY_FULL_MESSAGE
				MessagePackets.PICKUP_UNAVAILABLE:
					text = UNAVAILABLE_MESSAGE
				MessagePackets.PICKUP_MESO_CAP:
					text = MESO_CAP_MESSAGE
		MessagePackets.INC_SP:
			# The chat log, gray; the level is the job's grade (exp.md 16).
			hud.chat_log.add_line(SP_MESSAGE % [_get_job_grade(int(message["job"])), int(message["sp"])], ChatType.GRAY)
	if not text.is_empty():
		hud.side_messages.add_line(text, color)


## A job's grade for the SP message: 0 for a Beginner, 1 for a 1st job, then the 2nd job onward.
static func _get_job_grade(job: int) -> int:
	if job % 1000 == 0:
		return 0
	return 1 if job % 100 == 0 else job % 10 + 2


func _on_death_dialog(message: Dictionary) -> void:
	# Ignored while alive, or while a revive request is pending.
	if field.player != null and field.player.stats.hp <= 0 and field.time_ms >= _revive_pending_until_ms:
		hud.show_revive(bool(message["on_the_spot"]), _revive_in_town)


## Revive in town: the request goes out (the gate already let it) and blocks a new death dialog for a while.
func _revive_in_town() -> void:
	_revive_pending_until_ms = field.time_ms + REVIVE_PENDING_MS
	send(TransferPackets.revive_in_town())


func _on_appearance(message: Dictionary) -> void:
	if field.player != null:
		field.player.set_appearance(message["appearance"])
		field.beauty_album_client.refresh()


func _on_character_data(message: Dictionary) -> void:
	field.channel = int(message.get("channel", field.channel))
	# The whole character on the first stage: a loaded one replaces the scene's starting stats.
	field.player_stats.apply_data(message["stats"])
	if field.player != null and not (message.get("appearance", { }) as Dictionary).is_empty():
		field.player.set_appearance(message["appearance"])
	if field.player != null:
		field.player.apply_stat_change({ })
	if field.player_tag != null:
		field.player_tag.lines = NameTag.character_lines(field.player_stats.character_name)
	field.announce_stats_changed((message["stats"] as Dictionary).keys())


func _on_exp_changed(message: Dictionary) -> void:
	if int(message["delta"]) < 0:
		hud.chat_log.add_line(EXP_LOST % -int(message["delta"]), ChatType.GRAY)
		hud.chat_log.add_line(EXP_LOST_HINT, ChatType.SYSTEM)


func _on_safety_charm_used(message: Dictionary) -> void:
	var charm: ItemData = Assets.item(int(message["item_id"]))
	hud.chat_log.add_line(CHARM_SAVED % (charm.item_name if charm != null else SAFETY_CHARM_NAME), ChatType.SYSTEM)


## The server set temporary stats (TEMPORARY_STAT_SET): each ends its remaining time from now.
func _set_temporary_stats(message: Dictionary) -> void:
	set_stats(field.player_stats.temporary, message)
	# A Final Attack proc plays its Use2 and effect (audio.md 13).
	if message["regular"].has(TemporaryStats.FINAL_ATTACK) and field.player != null:
		field.player.play_final_attack_ready(int(message["regular"][TemporaryStats.FINAL_ATTACK][0]))
	# Diseases: their art, and their chat line on the local player (buffs.md 9).
	for stat: int in message["regular"]:
		if stat in DISEASE_LINES or stat == TemporaryStats.SLOW:
			var reason: int = int(message["regular"][stat][1])
			if field.player != null:
				field.player.set_disease_art(reason, true)
			if DISEASE_LINES.has(stat):
				hud.chat_log.add_line(DISEASE_LINES[stat], ChatType.GRAY)
	var lengths: Dictionary[int, int] = { }
	for stat: int in message["regular"]:
		# Diseases have no tray icon (buffs.md 9; Phase 3 audit LIF-05).
		if stat in TemporaryStats.DISEASES.values() or stat == TemporaryStats.SLOW:
			continue
		var entry: Array = message["regular"][stat]
		lengths[int(entry[1])] = maxi(int(lengths.get(int(entry[1]), TemporaryStats.NO_END)), int(entry[2]))
	for stat: int in message["indie"]:
		for reason: int in message["indie"][stat]:
			lengths[reason] = maxi(
				int(lengths.get(reason, TemporaryStats.NO_END)),
				int(message["indie"][stat][reason][2]),
			)
	hud.buff_tray.note_set(lengths)
	_on_temporary_changed()


## Stores a set packet's stats in [param temporary], each ending its remaining time from now.
func set_stats(temporary: TemporaryStats, message: Dictionary) -> void:
	for stat: int in message["regular"]:
		var entry: Array = message["regular"][stat]
		var length: int = int(entry[2])
		temporary.set_stat(
			stat,
			int(entry[0]),
			int(entry[1]),
			TemporaryStats.NO_END if length == TemporaryStats.NO_END else field.time_ms + length,
			int(message["extras"].get(stat, 0)),
		)
	for stat: int in message["indie"]:
		for reason: int in message["indie"][stat]:
			var entry: Array = message["indie"][stat][reason]
			var length: int = int(entry[2])
			temporary.set_stat(
				stat,
				int(entry[0]),
				reason,
				TemporaryStats.NO_END if length == TemporaryStats.NO_END else field.time_ms + length - int(entry[1]),
			)


func _on_temporary_stat_reset(message: Dictionary) -> void:
	for stat: int in message["stats"]:
		for reason: int in message["stats"][stat]:
			field.player_stats.temporary.reset_stat(stat, reason)
			if field.player != null and stat in TemporaryStats.DISEASES.values():
				field.player.set_disease_art(reason, false)
	_on_temporary_changed()


func _on_temporary_changed() -> void:
	if field.player != null:
		field.player.apply_temporary_change()
	refresh_stat_window()


func _on_user_effect(message: Dictionary) -> void:
	if int(message["type"]) == UserEffectPackets.QUEST_ITEMS:
		if (message["entries"] as Array).is_empty():
			field.quest_client.show_quest_effect(str(message.get("message", "")), int(message.get("effect", -1)))
		else:
			field.quest_client.show_quest_items(message["entries"])
	if int(message["type"]) == UserEffectPackets.AFFECTED and field.player != null:
		field.player.play_affected(int(message["skill_id"]))
	if int(message["type"]) == UserEffectPackets.SKILL_USE and field.player != null:
		var skill: SkillData = Assets.skill(int(message["skill_id"]))
		if skill != null and skill.effect != null:
			field.player.play_skill_effect(skill.effect, not field.player.is_facing_left())
	if int(message["type"]) == UserEffectPackets.PORTAL_SOUND:
		Sfx.play(field, "Game/Portal")
	if int(message["type"]) == UserEffectPackets.QUEST_CLEAR and field.player != null:
		field.player.play_quest_clear()
	if int(message["type"]) in [UserEffectPackets.CITIZENSHIP_GET, UserEffectPackets.CITIZENSHIP_GRADE_UP]:
		_show_citizenship_effect(message)
	if int(message["type"]) == UserEffectPackets.HEAL and field.player != null:
		# A character's heal never takes the damage style.
		field.show_damage(
			int(message["amount"]),
			DamageNumber.Style.HEALED,
			field.player.get_damage_number_point(),
			false,
			false,
			0,
			false,
		)


## Citizenship effects 83 / 84 (characters.md "Citizenship" 4): BasicEff's CitizenshipGet / CitizenshipGradeUp with
## their sounds at the character on joining or a promotion; a contribution gain (83 with an amount) only shows "You
## have gained %s Contribution (+%d)" (type 6; live: no effect for it).
func _show_citizenship_effect(message: Dictionary) -> void:
	var grade_up: bool = int(message["type"]) == UserEffectPackets.CITIZENSHIP_GRADE_UP
	var amount: int = int(message.get("amount", 0))
	# After a signed contract the effect waits for its window to close and the clerk's dialog to show (live).
	if field.npc_client != null and field.npc_client.is_contract_closing():
		await field.npc_client.wait_for_contract()
		# The clerk's dialog (held the same way) shows first.
		await field.get_tree().process_frame
	if field.player != null and (grade_up or amount <= 0):
		field.player.play_basic_effect(
			"CitizenshipGradeUp" if grade_up else "CitizenshipGet",
			"Game/CitizenshipGradeUp" if grade_up else "Game/CitizenshipGet",
		)
	if not grade_up and amount > 0:
		hud.chat_log.add_line(
			CONTRIBUTION_LINE % [Citizenship.TOWN_NAMES.get(int(message.get("town", 0)), ""), amount],
			ChatType.GRAY,
		)


func _on_skill_cooldown(message: Dictionary) -> void:
	var length: int = int(message["duration_ms"])
	if length > 0:
		field.skill_cooldowns[int(message["skill_id"])] = [Time.get_ticks_msec() + length, length]
	else:
		field.skill_cooldowns.erase(int(message["skill_id"]))
		if field.player != null:
			field.player.end_skill_cooldown(int(message["skill_id"]))
	hud.refresh_quick_slot()


func _on_sit_result(message: Dictionary) -> void:
	if field.player != null:
		field.player.apply_sit(int(message["seat_id"]), int(message["chair_id"]))


func _on_character_info(message: Dictionary) -> void:
	var own_info: bool = field.is_own(int(message["character_id"]))
	# The local character's home name comes from its own housing data: the record of its home town (characters.md
	# "Citizenship" 6, v2.0.0).
	if own_info and field.housing_client != null:
		message["home_names"] = Citizenship.get_home_names(
			field.housing_client.home_town,
			field.housing_client.home_name,
		)
	hud.show_character_info(
		message,
		own_info,
		fame_blocked,
		not field.party_client.is_in_party() or field.party_client.is_leader(),
	)


## A fame result (characters.md "Fame" 5): chat lines (type 11); a success or "today" blocks the buttons until the
## next stage change, and a success shows the new fame in an open info window of that character.
func _show_fame_result(message: Dictionary) -> void:
	var name_text: String = str(message.get("name", ""))
	var up: bool = bool(message.get("up", true))
	var text: String = FAME_ERROR
	match int(message["result"]):
		FamePackets.RESULT_GIVEN:
			text = (FAME_RAISED if up else FAME_DROPPED) % name_text
			fame_blocked = true
			hud.update_character_info_fame(int(message.get("character_id", 0)), int(message.get("fame", 0)))
		FamePackets.RESULT_BAD_NAME:
			text = FAME_BAD_NAME
		FamePackets.RESULT_LOW_LEVEL:
			text = FAME_LOW_LEVEL % Fame.MIN_LEVEL
		FamePackets.RESULT_TODAY:
			text = FAME_TODAY
			fame_blocked = true
		FamePackets.RESULT_THIS_MONTH:
			text = FAME_THIS_MONTH
		FamePackets.RESULT_RECEIVED:
			text = (FAME_WAS_RAISED if up else FAME_WAS_DROPPED) % [name_text, field.player_stats.character_name]
	hud.chat_log.add_line(text, ChatType.SYSTEM)
	hud.set_fame_blocked(fame_blocked)


## Shows the stats again in the stat window.
func refresh_stat_window() -> void:
	if hud.stat_window != null:
		hud.stat_window.refresh()


## Shows the skills and SP again in the skill window.
func refresh_skill_window() -> void:
	if hud.skill_window != null:
		hud.skill_window.refresh()
