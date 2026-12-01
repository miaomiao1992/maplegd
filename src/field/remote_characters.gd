## The other players in the map (remote-players.md; field.md "Other players entering and leaving"): entering and
## leaving, their relayed moves, attacks, hits, effects, buffs, emotions, chairs and looks, the room balloons over
## characters, clicking characters (Character Info by double-click, the user menu by right-click), the party view
## (overhead HP bars, the Party HP window, party skills' masks) and the minimap's markers.
## [member Field.remote_characters] forwards to its list; [method Field._on_tick] ticks it ([method tick]).
class_name RemoteCharacters
extends FieldClient

## Character info by double-click (assumed half width of the click box), and the fame lines (StringPool 248-259).
const CHARACTER_CLICK_HALF_WIDTH: float = 20.0
## The user menu's Friend on a buddy (SP 1016).
const ALREADY_BUDDY: String = "That character is already registered as your buddy."

## The other players in the map, by character id.
var characters: Dictionary[int, RemoteCharacter] = { }
## The room balloons over owners, by character id.
var _room_balloons: Dictionary[int, RoomBalloon] = { }
var _character_clicks := DoubleClick.new()
## Party members' HP from the server, by character id: [hp, max hp] (the overhead bars).
var _party_hp: Dictionary[int, Array] = { }


func register(router: MessageRouter) -> void:
	router.on(Packet.MINI_ROOM_BALLOON, _on_mini_room_balloon)
	router.on(Packet.USER_ENTER, _add_remote_character)
	router.on(Packet.USER_LEAVE, _on_user_leave)
	router.on(Packet.USER_MOVED, _on_user_moved)
	router.on(Packet.USER_EFFECT_REMOTE, _on_user_effect_remote)
	router.on(Packet.USER_TEMPORARY_SET, _on_user_temporary_set)
	router.on(Packet.USER_TEMPORARY_RESET, _on_user_temporary_reset)
	router.on(Packet.USER_ATTACK, _on_user_attack)
	router.on(Packet.USER_HURT, _on_user_hurt)
	router.on(Packet.USER_EMOTION, _on_user_emotion)
	router.on(Packet.USER_CHAIR, _on_user_chair)
	router.on(Packet.USER_LOOK, _on_user_look)


## The party view (overhead bars, the Party HP window), character info requests, the chat senders' user menu and
## the minimap's other players.
func bind_hud() -> void:
	hud.info_requested.connect(
		func(character_id: int) -> void:
			send(FamePackets.character_info_request(character_id)),
	)
	field.party_client.changed.connect(refresh_party_bars)
	field.party_client.changed.connect(hud.refresh_user_list)
	hud.party_view_changed.connect(refresh_party_hp_window)
	field.party_client.hp_changed.connect(
		func(character_id: int, hp: int, max_hp: int) -> void:
			_party_hp[character_id] = [hp, max_hp]
			refresh_party_bars(),
	)
	# A chat line's sender: the user menu by right-click; a megaphone's whisper badge starts a whisper.
	# The chat sender's menu is the user menu's mode 1: no Trade, nothing greyed, for senders anywhere.
	hud.status_bar.sender_menu_wanted.connect(
		func(sender: String, at: Vector2) -> void:
			if field.player_stats != null and sender.nocasecmp_to(field.player_stats.character_name) != 0:
				var items: Array[Array] = _get_user_menu_items(0, sender).filter(
					func(entry: Array) -> bool:
						return entry[0] != "BtTrade",
				)
				hud.show_user_menu(items, at),
	)
	hud.minimap.get_others = _get_minimap_others


## A map change: the room balloons go, and the party members' HP comes again on entering the next map.
func on_map_left() -> void:
	_room_balloons.clear()
	_party_hp.clear()


## Advances the other players' animations and movement by [param elapsed_ms] (one field tick).
func tick(elapsed_ms: int) -> void:
	for remote_character: RemoteCharacter in characters.values():
		remote_character.tick(elapsed_ms)


## The local character when [param character_id] is its id, else the other player with that id in the map (null
## when there is none).
func get_character(character_id: int) -> CharacterView:
	if field.is_own(character_id):
		return field.player
	return characters.get(character_id)


## The other player in the map named [param character_name] (any case), or null.
func find_by_name(character_name: String) -> RemoteCharacter:
	for remote_character: RemoteCharacter in characters.values():
		if remote_character.character_name.nocasecmp_to(character_name) == 0:
			return remote_character
	return null


func _on_mini_room_balloon(message: Dictionary) -> void:
	_set_room_balloon(int(message["character_id"]), message.get("balloon", { }))


## Another player entering the map (field.md "Other players entering and leaving"): ignored for the local
## character or one already shown; it stands in its foothold's layer, drawn as other players are.
func _add_remote_character(info: Dictionary) -> void:
	var character_id: int = int(info.get("character_id", 0))
	if (field.space == null or field.is_own(character_id) or characters.has(character_id)):
		return
	var remote_character: RemoteCharacter = RemoteCharacter.create(info, field.space)
	characters[character_id] = remote_character
	if field.report_client != null:
		field.report_client.on_user_entered(remote_character.character_name)
	remote_character.damage_shown.connect(field.show_damage)
	refresh_party_bars()
	var container: Node2D = field.get_life_container(remote_character.get_layer())
	container.add_child(remote_character)
	field.follow_layer(remote_character, remote_character.playback)
	LifeDrawOrder.sort(container)
	if field.pet_client != null:
		field.pet_client.show_remote(character_id, info.get("pet", { }))


func _on_user_leave(message: Dictionary) -> void:
	if field.pet_client != null:
		field.pet_client.on_remote_left(int(message["character_id"]))
	var leaving: RemoteCharacter = characters.get(int(message["character_id"]))
	if leaving != null:
		if field.report_client != null:
			field.report_client.on_user_left(leaving.character_name, Time.get_ticks_msec())
		characters.erase(leaving.character_id)
		_room_balloons.erase(leaving.character_id)
		leaving.queue_free()
		refresh_party_hp_window()


func _on_user_moved(message: Dictionary) -> void:
	var moving: RemoteCharacter = characters.get(int(message["character_id"]))
	if moving != null:
		moving.receive_move(message["path"])


func _on_user_effect_remote(message: Dictionary) -> void:
	var shown_on: RemoteCharacter = characters.get(int(message["character_id"]))
	if shown_on != null:
		match int(message["type"]):
			RemoteEffectPackets.LEVEL_UP:
				# Skipped while the UI is hidden (Picture Mode; remote-players.md 4).
				if not hud.picture_mode:
					shown_on.play_level_up(field.free_effect_layer)
			RemoteEffectPackets.JOB_CHANGED:
				shown_on.play_job_changed(int(message["job"]))
			RemoteEffectPackets.SKILL_USE:
				shown_on.play_skill_use(int(message["skill_id"]), int(message["skill_level"]))
			RemoteEffectPackets.AFFECTED:
				shown_on.play_affected(int(message["skill_id"]))


func _on_user_temporary_set(message: Dictionary) -> void:
	var buffed: RemoteCharacter = characters.get(int(message["character_id"]))
	if buffed != null:
		buffed.set_temporary_stats(message["stats"])


func _on_user_temporary_reset(message: Dictionary) -> void:
	var unbuffed: RemoteCharacter = characters.get(int(message["character_id"]))
	if unbuffed != null:
		unbuffed.reset_temporary_stats(message["stats"])


func _on_user_attack(message: Dictionary) -> void:
	var attacker: RemoteCharacter = characters.get(int(message["character_id"]))
	if attacker != null:
		attacker.play_attack(message, field.field_mobs.by_id, field.time_ms)


func _on_user_hurt(message: Dictionary) -> void:
	var hurt: RemoteCharacter = characters.get(int(message["character_id"]))
	if hurt != null:
		hurt.show_hurt(message, field.field_mobs.by_id.get(int(message["mob_id"])))


func _on_user_emotion(message: Dictionary) -> void:
	var emoting: RemoteCharacter = characters.get(int(message["character_id"]))
	if emoting != null:
		emoting.show_emotion(int(message["expression"]), int(message["duration_ms"]))


func _on_user_chair(message: Dictionary) -> void:
	var sitter: RemoteCharacter = characters.get(int(message["character_id"]))
	if sitter != null:
		sitter.set_seat(int(message["seat_id"]), int(message["chair_id"]))


func _on_user_look(message: Dictionary) -> void:
	var changed: RemoteCharacter = characters.get(int(message["character_id"]))
	if changed != null:
		changed.set_look(message["look"])
		if message.has("rings") and not (message["rings"] as Dictionary).is_empty():
			changed.set_rings(message["rings"])


## Shows, replaces or (an empty [param balloon]) removes the room balloon over character [param character_id].
func _set_room_balloon(character_id: int, balloon: Dictionary) -> void:
	var old: RoomBalloon = _room_balloons.get(character_id)
	if is_instance_valid(old):
		old.queue_free()
	_room_balloons.erase(character_id)
	if balloon.is_empty():
		return
	var holder: Node2D = get_character(character_id)
	if holder == null:
		return
	var node := RoomBalloon.new(balloon)
	holder.add_child(node)
	_room_balloons[character_id] = node


## A press on a balloon (field coordinates): a game room asks to enter (the password for a private one), an open shop
## too. True when a balloon took it.
func click_room_balloon(point: Vector2) -> bool:
	for character_id: int in _room_balloons:
		var node: RoomBalloon = _room_balloons[character_id]
		if not is_instance_valid(node) or not node.is_clickable() or character_id == field.connection.character_id:
			continue
		var holder: Node2D = node.get_parent()
		if not node.get_click_rect().has_point(point - holder.position):
			continue
		if field.player_stats.hp <= 0:
			return true
		if node.is_shop():
			field.player_shop_client.enter(node.balloon)
		else:
			field.mini_room_client.enter(node.balloon)
		return true
	return false


## A double-click on a character (the local one or another player) asks for its Character Info (ui-windows.md 35;
## assumed: the box is the avatar's width around its feet and its height up).
func check_double_click(point: Vector2) -> void:
	var target_id: int = 0
	var character: Node2D = _get_character_at(point, true)
	if character != null:
		target_id = int(character.get(&"character_id")) if character != field.player else field.connection.character_id
	# A pet opens its owner's info with the pet panel (pets.md "The pet panel").
	var pet_owner: int = field.pet_client.get_owner_at(point) if character == null and field.pet_client != null else 0
	if pet_owner != 0:
		target_id = pet_owner
	# The same character twice within the double-click time (no character: never a double-click).
	var click_target: Variant = null
	if target_id != 0:
		click_target = target_id
	if _character_clicks.press(click_target, Time.get_ticks_msec()):
		field.connection.send(FamePackets.character_info_request(target_id, pet_owner != 0))


## The character (another player, or the local one when [param with_self]) whose box holds [param point], or null.
func _get_character_at(point: Vector2, with_self: bool) -> Node2D:
	var candidates: Array[Node2D] = []
	candidates.append_array(characters.values())
	if field.player != null and with_self:
		candidates.append(field.player)
	for character: Node2D in candidates:
		var avatar: Avatar = character.get(&"avatar")
		var height: float = float(avatar.get_height()) if avatar != null else 60.0
		if Rect2(
			character.position + Vector2(-CHARACTER_CLICK_HALF_WIDTH, -height),
			Vector2(CHARACTER_CLICK_HALF_WIDTH * 2.0, height),
		).has_point(point):
			return character
	return null


## A right-click on another character opens the user menu (ui.md 30): Info, Save, Trade, Whisper, MapleChat,
## Friend, Party (when not in a party or its leader), Blacklist, Claim. Yourself opens nothing.
func open_user_menu(point: Vector2) -> void:
	var character: Node2D = _get_character_at(point, false)
	if character == null:
		return
	hud.show_user_menu(
		_get_user_menu_items(int(character.get(&"character_id")), str(character.get(&"character_name"))),
		field.get_world_transform() * point,
	)


## The user menu's entries (ui.md 30) for [param target_name] ([param target_id] its character, 0 when it isn't in
## the map: Info and Trade then look it up by name when used).
func _get_user_menu_items(target_id: int, target_name: String) -> Array[Array]:
	var find_id: Callable = func() -> int:
		if target_id != 0:
			return target_id
		var found: RemoteCharacter = find_by_name(target_name)
		return found.character_id if found != null else 0
	var items: Array[Array] = [
		[
			"BtInfo",
			func() -> void:
				if find_id.call() != 0:
					field.connection.send(FamePackets.character_info_request(find_id.call())),
		],
		[
			"BtSave",
			func() -> void:
				DisplayServer.clipboard_set(target_name),
		],
		[
			"BtTrade",
			func() -> void:
				if find_id.call() != 0:
					field.trade_client.request(find_id.call()),
		],
		[
			"BtWhisper",
			func() -> void:
				field.whisper_client.choose(target_name),
		],
		[
			"BtMapleChat",
			func() -> void:
				field.maple_chat_client.invite_name(target_name),
		],
		[
			"BtFriend",
			func() -> void:
				if not field.buddy_client.find_entry(target_name).is_empty():
					hud.show_notice(ALREADY_BUDDY)
				else:
					hud.open_buddy_add(target_name),
		],
	]
	if not field.party_client.is_in_party() or field.party_client.is_leader():
		items.append(
			[
				"BtParty",
				func() -> void:
					field.party_client.invite(target_name),
			]
		)
	items.append(
		[
			"BtBlackList",
			func() -> void:
				hud.open_blacklist_add(target_name),
		]
	)
	items.append(
		[
			"BtClaim",
			func() -> void:
				field.report_client.open(hud.chat_log.records, target_name),
		]
	)
	return items


## The other characters for the minimap: the party leader, party members and online buddies classed (that priority),
## the rest "another".
func _get_minimap_others() -> Array:
	var party_ids: Dictionary[int, bool] = { }
	var leader_id: int = 0
	if field.party_client != null and field.party_client.is_in_party():
		leader_id = int(field.party_client.party.get("leader_id", 0))
		for member: Variant in field.party_client.get_members():
			party_ids[int((member as Dictionary)["character_id"])] = true
	var buddy_ids: Dictionary[int, bool] = { }
	if field.buddy_client != null:
		for entry: Dictionary in field.buddy_client.entries:
			if field.buddy_client.is_online(entry):
				buddy_ids[int(entry["id"])] = true
	var others: Array = []
	for character_id: int in characters:
		var remote_character: RemoteCharacter = characters[character_id]
		var marker: String = MinimapWindow.OTHER_MARKER
		if character_id == leader_id:
			marker = "partymaster"
		elif party_ids.has(character_id):
			marker = "party"
		elif buddy_ids.has(character_id):
			marker = "friend"
		others.append([marker, Vector2i(int(remote_character.playback.x), int(remote_character.playback.y))])
	return others


## A party skill's mask (skills.md 19): 0x80 without a party; else bit 5 − slot for the character itself and for
## each member in the map, not dead, inside the skill level's box from the character (half-open, mirrored when
## facing right).
func get_party_mask(skill: SkillData, skill_level: int) -> int:
	var members: Array = field.party_client.get_members()
	if members.is_empty() or field.player == null:
		return PartyPackets.NO_PARTY_MASK
	var level: Dictionary = (
		skill.levels[clampi(skill_level, 1, skill.levels.size()) - 1] if not skill.levels.is_empty() else { }
	)
	var box := Rect2i()
	if level.get("lt") is Vector2i and level.get("rb") is Vector2i:
		box = Rect2i(level["lt"], (level["rb"] as Vector2i) - (level["lt"] as Vector2i))
		if not MoveAction.is_facing_left(field.player.controller.move_action):
			box = Rect2i(-box.end.x, box.position.y, box.size.x, box.size.y)
	var at := Vector2i(int(field.player.controller.x), int(field.player.controller.y))
	var mask: int = 0
	for slot: int in members.size():
		var member_id: int = int(members[slot]["character_id"])
		var bit: int = 1 << (PartyPackets.SLOT_BITS - 1 - slot)
		if field.is_own(member_id):
			mask |= bit
			continue
		var remote_character: RemoteCharacter = characters.get(member_id)
		if remote_character == null or MoveAction.get_action(remote_character.playback.move_action) == MoveAction.DEAD:
			continue
		if Rect2i(box.position + at, box.size).has_point(
			Vector2i(int(remote_character.playback.x), int(remote_character.playback.y))
		):
			mask |= bit
	return mask


## Puts the party HP bar over every other player in the map who is in the character's party (none over the character
## itself), filled from the last HP the server sent (empty before any).
func refresh_party_bars() -> void:
	var member_ids: Array = field.party_client.get_members().map(
		func(member: Dictionary) -> int:
			return int(member["character_id"]),
	)
	for remote_character: RemoteCharacter in characters.values():
		remote_character.set_party_member(remote_character.character_id in member_ids)
		if remote_character.party_bar != null and _party_hp.has(remote_character.character_id):
			var hp: Array = _party_hp[remote_character.character_id]
			remote_character.party_bar.set_hp(int(hp[0]), int(hp[1]))
	refresh_party_hp_window()


## The Party HP window's rows (ui-windows.md 55): each member in slot order, in the map when it is the character or
## another player here, its gauge from the character's own stats or the member's last HP.
func refresh_party_hp_window() -> void:
	var rows: Array[Dictionary] = []
	var own_id: int = field.get_own_character_id()
	for member: Dictionary in field.party_client.get_members():
		var member_id: int = int(member["character_id"])
		var own: bool = member_id == own_id
		var in_map: bool = own or characters.has(member_id)
		var fill: int = 0
		if own:
			fill = PartyHpWindow.get_fill(field.player_stats.hp, field.player_stats.total_max_hp, true)
		elif in_map and _party_hp.has(member_id):
			fill = PartyHpWindow.get_fill(int(_party_hp[member_id][0]), int(_party_hp[member_id][1]), false)
		rows.append(
			{
				"character_id": member_id,
				"name": str(member["name"]),
				"leader": member_id == int(field.party_client.party["leader_id"]),
				"online": int(member["channel"]) != Parties.OFFLINE,
				"in_map": in_map,
				"fill": fill,
			}
		)
	hud.show_party_hp(rows)
