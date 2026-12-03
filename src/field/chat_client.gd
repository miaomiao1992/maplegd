## Chat on the field (social.md "Receiving map chat", "Group chat", "Megaphones and notices", "Slash commands"): the
## chat input (map chat, the party / buddy / whisper targets, slash commands tried in order: party, MapleChat, pet,
## whisper, the client's own /help and /trade, then the server's), map and group chat lines with their balloons,
## megaphones and item megaphones (sending one selects the chat log's All tab), and the server's notices, chat lines
## and ticker.
class_name ChatClient
extends FieldClient

## Map chat logs as "name : text" (decomp/spec/social.md "Receiving map chat").
const CHAT_LINE: String = "%s : %s"
## Chat balloon style users speak in: their balloon id's, "0" for a new character (decomp/spec/social.md); the dead
## speak in "dead".
const DEAD_BALLOON_STYLE: String = "dead"
## Another player's balloon (their Chat Ring isn't known yet: the plain style).
const DEFAULT_BALLOON_STYLE: String = "0"
## SP 2972: an item megaphone's message with its item's name.
## An item megaphone's linked item, drawn faux-bold in the chat log.
const ITEM_SPAN: String = "[%s]"
const ITEM_MEGAPHONE_GAP_MS: int = 500
## The chat input's buddy, group and party targets.
const BUDDY_TARGET: int = 1
const GROUP_TARGET: int = 2
const PARTY_TARGET: int = 3

## The balloon over the local character, replaced by its next line.
var player_balloon: ChatBalloon
## The open Item Megaphone dialog, if any.
var _item_megaphone: ItemMegaphoneDialog


func register(router: MessageRouter) -> void:
	router.on(Packet.USER_CHAT, _show_user_chat)
	router.on(Packet.GROUP_CHAT_LINE, _on_group_chat_line)
	router.on(Packet.MEGAPHONE_SENT, _on_megaphone_sent)
	router.on(Packet.MEGAPHONE_LINE, _on_megaphone_line)
	router.on(Packet.NOTICE_LINE, _on_notice_line)
	router.on(Packet.NOTICE, _on_notice)
	router.on(Packet.CHAT_LINE, _on_chat_line)
	router.on(Packet.NOTICE_TICKER, _on_notice_ticker)


## The chat input, the megaphone requests and the chat log's links and badges.
func bind_hud() -> void:
	var chat_input: ChatInput = hud.status_bar.chat_input
	chat_input.submitted.connect(_on_chat_submitted)
	field.whisper_client.partner_chosen.connect(
		func(partner: String) -> void:
			chat_input.whisper_name = partner
			chat_input.select_target(ChatInput.WHISPER_TARGET),
	)
	chat_input.is_target_enabled = func(candidate: int) -> bool:
		match candidate:
			PARTY_TARGET:
				return field.party_client.is_in_party()
			ChatInput.WHISPER_TARGET:
				return not field.whisper_client.partner.is_empty()
			GROUP_TARGET:
				return false
		return true
	chat_input.command_entered.connect(_on_command_entered)
	chat_input.group_submitted.connect(_on_group_chat_submitted)
	chat_input.notice_wanted.connect(hud.show_notice)
	hud.item_window.item_megaphone_requested.connect(_open_item_megaphone)
	hud.item_window.megaphone_requested.connect(_ask_megaphone)
	hud.status_bar.item_link_clicked.connect(hud.show_item_link)
	# A megaphone's whisper badge starts a whisper.
	hud.status_bar.badge_whisper_wanted.connect(
		func(sender: String) -> void:
			if field.player_stats != null and sender.nocasecmp_to(field.player_stats.character_name) != 0:
				field.whisper_client.ask_for(sender),
	)


## A slash command typed in the chat input, tried in order: party, MapleChat, pet, whisper, the client's own;
## the rest are the server's (ServerCommands).
func _on_command_entered(line: String) -> void:
	if (
		not field.party_client.run_command(line) and not field.maple_chat_client.run_command(line)
		and not field.pet_client.run_command(line)
		and not field.whisper_client.run_command(line) and not run_command(line)
	):
		send(ChatPackets.command(line))


## A megaphone or super megaphone from Cash [param slot]: the text dialog, then the line goes out.
func _ask_megaphone(slot: int, item_id: int) -> void:
	hud.ask_megaphone(
		item_id % 10 == Megaphones.KIND_SUPER,
		func(text: String, whisper: bool) -> void:
			if field.connection != null and hud.exclusive_gate.begin(field.player_stats.hp > 0):
				# Sending plays UseShopItem (social.md "Megaphones and notices" 1).
				Sfx.play(field, "Game/UseShopItem")
				field.connection.send(ChatPackets.megaphone(slot, item_id, text, whisper))
				_select_all_tab(),
	)


## A megaphone request went out: the chat log shows the All tab at once, whatever the server answers (social.md
## "Chat tabs: All and Social" 7; the Social tab hides megaphone lines).
func _select_all_tab() -> void:
	hud.chat_log.select_tab(ChatLog.TAB_ALL)


## Sends a line typed in the chat input as map chat.
func _on_chat_submitted(text: String) -> void:
	send(ChatPackets.chat(text))
	# The line may be a command for the pet (it's still sent as chat; pets.md "Speech and actions" 1).
	if field.pet_client != null:
		field.pet_client.try_command(text)


## A chat line for a target other than All: whispers, buddy lines and party lines go out; the sender's own buddy
## or party line (and a party line's balloon) shows when the server sends it back (social.md "Group chat";
## [method _on_group_chat_line]). Group chat isn't built yet.
func _on_group_chat_submitted(to_target: int, text: String) -> void:
	if to_target == ChatInput.WHISPER_TARGET:
		field.whisper_client.send_line(text)
		return
	if to_target == BUDDY_TARGET:
		field.buddy_client.send_chat(text)
		return
	if to_target == PARTY_TARGET:
		field.party_client.send_chat(text)


## The client's own commands: /help (GM commands too for admins) and /trade <name> or /tr <name>, the user menu's
## Trade on that character (social.md "Slash commands"); without a name the trade commands do nothing.
func run_command(line: String) -> bool:
	var words: PackedStringArray = line.strip_edges().split(" ", false, 1)
	var rest: String = words[1].strip_edges() if words.size() > 1 else ""
	match words[0].to_lower():
		"/help":
			var gm: bool = field.dev_tools != null and field.dev_tools.admin
			hud.chat_log.add_line("Commands:", ChatType.SYSTEM)
			for entry: Array in ChatCommands.COMMANDS:
				if gm or not bool(entry[3]):
					hud.chat_log.add_line(
						"%s%s - %s" % ["[GM] " if bool(entry[3]) else "", entry[1], entry[2]],
						ChatType.SYSTEM,
					)
			return true
		"/trade", "/tr":
			if not rest.is_empty():
				field.trade_client.request_by_name(rest)
			return true
	return false


## A user's map chat (USER_CHAT): the log line, and the balloon over the speaker for 5 s. Only the local character
## is shown so far, so other users' lines are only logged.
func _show_user_chat(message: Dictionary) -> void:
	# A blacklisted user's chat is dropped (social.md Buddy 8).
	if field.buddy_client != null and field.buddy_client.is_blacklisted(str(message["name"])):
		return
	var flags: int = int(message["flags"])
	var line: String = CHAT_LINE % [message["name"], message["text"]]
	if flags & ChatPackets.LOG:
		hud.chat_log.add_chat_line(
			line,
			ChatType.ADMIN if message["admin"] else ChatType.NORMAL,
			str(message["name"]),
			str(message["text"]),
		)
	if flags & ChatPackets.BALLOON:
		show_balloon(int(message["character_id"]), line)


## Shows [param line] in a balloon over the character [param character_id] (the local one or another player in the
## map), replacing its last one.
func show_balloon(character_id: int, line: String) -> void:
	var own: bool = field.is_own(character_id)
	# Another player's line shows over it.
	var speaker: RemoteCharacter = field.remote_characters.get(character_id)
	if not own and speaker != null:
		if speaker.has_meta(&"balloon") and is_instance_valid(speaker.get_meta(&"balloon")):
			(speaker.get_meta(&"balloon") as Node).queue_free()
		# Their Chat Ring's style, or the dead balloon (audit P56-09), as for the character's own.
		var remote_style: String = (
			DEAD_BALLOON_STYLE
			if speaker.is_dead()
			else str(int(speaker.rings.get("chatBalloon", 0)))
		)
		if Assets.has_chat_balloon(remote_style):
			speaker.set_meta(
				&"balloon",
				ChatBalloon.show_over(
					field.chat_balloon_layer,
					Assets.chat_balloon(remote_style),
					line,
					speaker,
					Vector2i.ZERO,
					ChatBalloon.DEFAULT_DURATION_MS,
					speaker.avatar,
				),
			)
		return
	if own and field.player != null:
		if is_instance_valid(player_balloon):
			player_balloon.queue_free()
		# A worn Chat Ring's style; a style without art shows no balloon at all (social.md "Balloon styles").
		var style: String = (
			DEAD_BALLOON_STYLE
			if field.player.controller.dead
			else str(field.player.get_ring_value("chatBalloon"))
		)
		if not Assets.has_chat_balloon(style):
			return
		player_balloon = ChatBalloon.show_over(
			field.chat_balloon_layer,
			Assets.chat_balloon(style),
			line,
			field.player,
			Vector2i.ZERO,
			ChatBalloon.DEFAULT_DURATION_MS,
			field.player.avatar,
		)


## A megaphone line's sender and words ("Name : text").
static func _megaphone_sender(message: Dictionary) -> String:
	return str(message["text"]).get_slice(" : ", 0)


static func _megaphone_said(message: Dictionary) -> String:
	var text: String = str(message["text"])
	var cut: int = text.find(" : ")
	return text.substr(cut + 3) if cut >= 0 else text


## An item megaphone's line(s) (social.md "Item megaphone details"): type 15 (37 for the Double Item Megaphone),
## each with the channel badge; the server's "Name : text" gets the item's own name wrapped round the message part
## (SP 2972 "[%s] %s": "Name : [Item] text"); a press on the row shows the item.
func _show_item_megaphone(message: Dictionary) -> void:
	var type: int = ChatType.DOUBLE_ITEM_MEGAPHONE if message.get("double", false) else ChatType.ITEM_MEGAPHONE
	for line: Dictionary in message.get("lines", []):
		var text: String = str(line["text"])
		if field.buddy_client.is_blacklisted(text.get_slice(" : ", 0)):
			return
		var link: Dictionary = line.get("item", { })
		var item: ItemData = Assets.item(int(link.get("item_id", 0))) if not link.is_empty() else null
		var cut: int = text.find(" : ")
		var span: String = ""
		if item != null and cut >= 0:
			span = ITEM_SPAN % item.item_name
			text = text.left(cut + 3) + span + " " + text.substr(cut + 3)
		hud.chat_log.add_line(
			text,
			type,
			{ "channel": int(message["channel"]), "whisper": bool(message["whisper"]), "item": link, "span": span },
		)


## The Item Megaphone dialog for the megaphone in Cash [param slot] (modeless; social.md "Megaphones and notices"
## 1): an inventory item held on the cursor drops into its slot(s); OK sends the line(s) and links.
func _open_item_megaphone(slot: int, item_id: int) -> void:
	if is_instance_valid(_item_megaphone):
		_item_megaphone.queue_free()
	var dialog := ItemMegaphoneDialog.create(item_id in Megaphones.DOUBLE_ITEM)
	dialog.inventory = field.inventory
	dialog.stats = field.player_stats
	# Inventory items (any tab) and worn equipment drop in.
	dialog.get_held = func() -> Array:
		var held: Array = hud.item_window.get_held()
		return held if not held.is_empty() else hud.equipment_window.get_held()
	dialog.release_held = func() -> void:
		hud.item_window.release_held()
		hud.equipment_window.release_held()
	dialog.notice_wanted.connect(hud.show_notice)
	dialog.question_wanted.connect(
		func(text: String, on_yes: Callable) -> void:
			hud.ask_yes_no(text, on_yes),
	)
	dialog.confirmed.connect(
		func(lines: PackedStringArray, links: Array, whisper: bool) -> void:
			if field.connection == null:
				return
			# A request within 500 ms: SP 246.
			if not hud.exclusive_gate.can_send(field.player_stats.hp > 0, ITEM_MEGAPHONE_GAP_MS):
				hud.show_notice(PetClient.BUSY)
				return
			hud.exclusive_gate.begin(field.player_stats.hp > 0, ITEM_MEGAPHONE_GAP_MS)
			Sfx.play(field, "Game/UseShopItem")
			# The dialog closes when the line goes out (MEGAPHONE_SENT).
			field.connection.send(ChatPackets.item_megaphone(slot, item_id, lines, links, whisper))
			_select_all_tab(),
	)
	hud.show_room(dialog, dialog.queue_free)
	_item_megaphone = dialog


func _on_megaphone_sent(_message: Dictionary) -> void:
	hud.close_megaphone_dialog()
	if is_instance_valid(_item_megaphone):
		_item_megaphone.queue_free()


func _on_megaphone_line(message: Dictionary) -> void:
	# Megaphone lines (social.md "Megaphones and notices" 2): type 12 on the channel, the super's type 13 with
	# the sender's channel badge. A blacklisted sender's are dropped.
	# Item megaphones check each line's sender themselves. None reaches a non-GM on an event map
	# (090000000-099999999; social.md "Megaphones and notices" 3).
	if (
		field.map_id >= Megaphones.EVENT_MAP_FIRST and field.map_id <= Megaphones.EVENT_MAP_LAST
		and (field.player_stats == null or not field.player_stats.is_gm())
	):
		return
	if int(message["kind"]) == Megaphones.KIND_ITEM:
		_show_item_megaphone(message)
		return
	if field.buddy_client.is_blacklisted(str(message["text"]).get_slice(" : ", 0)):
		return
	if int(message["kind"]) == Megaphones.KIND_SUPER:
		hud.chat_log.add_chat_line(
			str(message["text"]),
			ChatType.SUPER_MEGAPHONE,
			_megaphone_sender(message),
			_megaphone_said(message),
			{ "channel": int(message["channel"]), "whisper": bool(message["whisper"]) },
		)
	else:
		hud.chat_log.add_chat_line(
			str(message["text"]),
			ChatType.MEGAPHONE,
			_megaphone_sender(message),
			_megaphone_said(message),
		)


func _on_group_chat_line(message: Dictionary) -> void:
	# A party line: logged in the party color, with a balloon over the sender when it's in the map; a buddy
	# line in the buddy color, without one. The character's own line comes back from the server like the others'
	# and is the only place it is logged; it skips the blacklist and option checks (social.md "Group chat").
	var own: bool = field.is_own(int(message["character_id"]))
	# A blacklisted sender's are dropped.
	if not own and field.buddy_client.is_blacklisted(str(message["name"])):
		return
	# Friend Chat off drops the others' buddy lines silently (ui-windows.md 73b).
	if (
		int(message["kind"]) == ChatPackets.GROUP_BUDDY
		and (own or GameOptions.get_options().is_on(GameOptions.FRIEND_CHAT))
	):
		hud.chat_log.add_chat_line(
			BuddyClient.CHAT_LINE % [message["name"], message["text"]],
			ChatType.BUDDY,
			str(message["name"]),
			str(message["text"]),
		)
	if int(message["kind"]) == ChatPackets.GROUP_PARTY:
		var line: String = PartyClient.CHAT_LINE % [message["name"], message["text"]]
		hud.chat_log.add_chat_line(line, ChatType.PARTY, str(message["name"]), str(message["text"]))
		show_balloon(int(message["character_id"]), line)


func _on_notice_line(message: Dictionary) -> void:
	hud.chat_log.add_line(str(message["text"]), ChatType.NOTICE)


func _on_notice(message: Dictionary) -> void:
	hud.show_notice(str(message["text"]))


func _on_chat_line(message: Dictionary) -> void:
	hud.chat_log.add_line(str(message["text"]), int(message["type"]))


func _on_notice_ticker(message: Dictionary) -> void:
	hud.show_ticker(str(message.get("text", "")))
