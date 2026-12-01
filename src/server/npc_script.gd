## A server-side NPC script: one file per NPC at res://server/scripts/npc/<template id, 7 digits>.gd extending this
## class and overriding [method talk]. Scripts run top to bottom, awaiting each dialog (decomp/spec/npcs.md "Script
## dialogs"): [code]if await ask_yes_no("…") == YES:[/code]. When the player closes a dialog the conversation
## ends: every later dialog call returns at once with [constant CLOSED] (or null), and the script should return.
## The client only shows the dialogs; every check and change (items, mesos, warps) happens here.
class_name NpcScript
extends RefCounted

## The player answered the open dialog (the server's [method receive_answer]).
signal replied(answer: Variant)

## The dialog types and answers by their short names for the scripts ([NpcDialogs]).
const SAY: int = NpcDialogs.SAY
const YES_NO: int = NpcDialogs.YES_NO
const ASK_TEXT: int = NpcDialogs.ASK_TEXT
const ASK_NUMBER: int = NpcDialogs.ASK_NUMBER
const ASK_MENU: int = NpcDialogs.ASK_MENU
const ACCEPT: int = NpcDialogs.ACCEPT
const CONTRACT_RESULT: int = NpcDialogs.CONTRACT_RESULT
const STYLE_CHOICE: int = NpcDialogs.STYLE_CHOICE
const STYLE_RESULT: int = NpcDialogs.STYLE_RESULT
const NEXT: int = NpcDialogs.NEXT
const PREV: int = NpcDialogs.PREV
const YES: int = NpcDialogs.YES
const NO: int = NpcDialogs.NO
const CLOSED: int = NpcDialogs.CLOSED
## The tag [method todo] puts on lines still missing their real text.
const TODO_DIALOG: String = "TODO_DIALOG"

var npc_id: int = 0
## Param bits every dialog of the conversation carries ([constant NpcDialogs.PARAM_PLAYER_LEFT]: the player speaks).
var param: int = 0
var session: ClientSession
var server: GameServer
## True once the player closed a dialog (or the conversation was cut short).
var ended: bool = false
## The dialog waiting for an answer (its type), 0 for none.
var pending_type: int = 0


## The conversation; override it.
func talk() -> void:
	pass


## Shows [param text] with Prev / Next buttons as asked (OK when there is no Next). Returns [constant NEXT],
## [constant PREV] or [constant CLOSED].
func say(text: String, has_prev: bool = false, has_next: bool = false) -> int:
	var answer: Variant = await _ask(SAY, text, { "prev": has_prev, "next": has_next })
	return int(answer) if answer != null else CLOSED


## Shows [param pages] in turn, Back going to the one before (the first has none) and Next to the one after; Next on
## the last returns [constant NEXT], [constant CLOSED] when the player closes one. With [param first_prev] the first
## page has Back too, returning [constant PREV]. Without [param last_next] the last page has OK instead of Next.
func say_pages(pages: Array, first_prev: bool = false, last_next: bool = true) -> int:
	var index: int = 0
	while index < pages.size():
		var has_next: bool = last_next or index < pages.size() - 1
		var answer: int = await say(str(pages[index]), index > 0 or first_prev, has_next)
		if answer == CLOSED:
			return CLOSED
		if answer == PREV:
			if index == 0:
				return PREV
			index -= 1
		else:
			index += 1
	return NEXT


## A yes / no question: [constant YES], [constant NO] or [constant CLOSED].
func ask_yes_no(text: String) -> int:
	var answer: Variant = await _ask(YES_NO, text)
	return int(answer) if answer != null else CLOSED


## A quest-style Accept / Decline question: [constant YES], [constant NO] or [constant CLOSED].
func ask_accept(text: String) -> int:
	var answer: Variant = await _ask(ACCEPT, text)
	return int(answer) if answer != null else CLOSED


## A menu: [param text] with "#L<n>#…#l" items. Returns the chosen n, or [constant CLOSED].
func ask_menu(text: String) -> int:
	var answer: Variant = await _ask(ASK_MENU, text)
	return int(answer) if answer != null else CLOSED


## A number between [param low] and [param high] (offered [param default]); null when closed.
func ask_number(text: String, default: int, low: int, high: int) -> Variant:
	var answer: Variant = await _ask(ASK_NUMBER, text, { "default": default, "min": low, "max": high })
	if answer == null:
		return null
	return clampi(int(answer), low, high)


## A line of text, [param min_length]-[param max_length] long; null when closed.
func ask_text(text: String, default: String = "", min_length: int = 0, max_length: int = 12) -> Variant:
	var answer: Variant = await _ask(ASK_TEXT, text, { "default": default, "min": min_length, "max": max_length })
	if answer == null:
		return null
	var line: String = str(answer)
	if line.length() < min_length or line.length() > max_length:
		return null
	return line


## Shows the citizenship contract of [param kind] (67 oath … 71 grade update; [CitizenshipContractWindow]) with
## [param fields] ("town", "old_town", "grade", "fee"): [constant YES], [constant NO] or [constant CLOSED].
func contract(kind: int, fields: Dictionary) -> int:
	var answer: Variant = await _ask(kind, "", fields)
	return CLOSED if answer == null else int(answer)


## The contract's result (72): a success plays the stamp, a failure closes it.
func contract_result(success: bool) -> void:
	session.send_to_client(NpcPackets.npc_dialog(npc_id, CONTRACT_RESULT, "", { "success": success }))


## Sends a dialog and waits for its answer (null once the conversation has ended).
func _ask(type: int, text: String, extra: Dictionary = { }) -> Variant:
	if ended:
		return null
	pending_type = type
	if param != 0:
		extra = extra.duplicate()
		extra["param"] = int(extra.get("param", 0)) | param
	session.send_to_client(NpcPackets.npc_dialog(npc_id, type, text, extra))
	var answer: Variant = await replied
	pending_type = 0
	if answer == null:
		ended = true
	return answer


## The player's answer to the open dialog of [param type]: a closed dialog ends the conversation. Other types are
## ignored (a reply to something not asked).
func receive_answer(type: int, value: Variant) -> void:
	if pending_type == 0 or type != pending_type:
		return
	replied.emit(value)


## Ends the conversation without an answer (the player left the map or disconnected).
func stop() -> void:
	if pending_type != 0:
		replied.emit(null)
	ended = true


## A line whose real CW text isn't known yet (the server scripts aren't public): a red [constant TODO_DIALOG] tag
## before [param line], a stand-in (v83's line from Cosmic, or what the line should say). Search for TODO_DIALOG
## to find them all.
static func todo(line: String) -> String:
	return "#r[%s]#k %s" % [TODO_DIALOG, line]

# Actions (the server's own checks; npcs.md "Client and server").


func get_character() -> ServerCharacter:
	return session.character


func get_level() -> int:
	return session.character.stats.level


func get_job() -> int:
	return session.character.stats.job


func get_mesos() -> int:
	return session.character.stats.meso


## Advances the character to [param job] ([method CharacterGrowth.advance_job]), fully healed (by choice), and tells the
## client (a job change plays the JobChanged effect and opens the skill window on the new book there).
func change_job(job: int) -> void:
	var stats: CharacterStats = session.character.stats
	var sp_before: int = int(stats.sp.get(job, 0))
	var changed: Array[String] = CharacterGrowth.advance_job(stats, job, server.random if server != null else null)
	# Healed to the new maxima (equipment and the new job's passives counted).
	stats.hp = session.character.get_max_hp()
	stats.mp = session.character.get_max_mp()
	changed.append_array(["hp", "mp"])
	session.send_to_client(CharacterPackets.stat_changed(session.character.get_stat_values(changed)))
	session.send_to_client(MessagePackets.inc_sp(job, int(stats.sp.get(job, 0)) - sp_before))


## How many of [param item_id] the character holds (worn equipment counted).
func count_item(item_id: int) -> int:
	return Inventory.count_in(session.character.inventory.tabs, item_id, true)


## The character's HP and maximum HP.
func get_hp() -> int:
	return session.character.stats.hp


func get_max_hp() -> int:
	return session.character.get_max_hp()


## Changes the character's HP by [param amount] (kept between 0 and the maximum) and sends it.
func change_hp(amount: int) -> void:
	var character: ServerCharacter = session.character
	character.stats.hp = clampi(character.stats.hp + amount, 0, character.get_max_hp())
	session.send_to_client(CharacterPackets.stat_changed(character.get_stat_values(["hp"])))


## Gives [param amount] EXP with the quest-style gray chat line ("You received EXP (+n)").
func gain_exp(amount: int) -> void:
	var character: ServerCharacter = session.character
	var changed: Array[String] = character.gain_exp(amount, server.exp_table)
	session.send_to_client(CharacterPackets.stat_changed(character.get_stat_values(changed)))
	session.send_to_client(MessagePackets.inc_exp(amount, true, true))


## [method give_item] (it shows the gray chat line already); kept for the quest scripts that call it.
func give_quest_item(item_id: int, count: int = 1) -> bool:
	return give_item(item_id, count)


## Gives (or, negative, takes) [param amount] mesos, with the gray chat line "You have gained mesos (+N)" / "You
## have lost mesos (-N)" (live, 2026-10-28: a cab fare shows it); false (and nothing changes) when the character can't
## pay or would pass the meso cap ([method ServerCharacter.add_mesos]).
func gain_mesos(amount: int) -> bool:
	if not session.character.add_mesos(amount):
		return false
	session.send_to_client(CharacterPackets.stat_changed(session.character.get_stat_values(["meso"])))
	if amount != 0:
		session.send_to_client(MessagePackets.inc_meso(amount))
	return true


## Quest [param quest_id]'s state for the character ([enum QuestRecords.State]).
func get_quest_state(quest_id: int) -> QuestRecords.State:
	return session.character.quests.get_state(quest_id)


## Gives [param count] of [param item_id] (equipment as new items), with the gray chat line "X xN earned. (Tab)"
## (live, 2026-10-28); false when it doesn't fit.
func give_item(item_id: int, count: int = 1) -> bool:
	if GameServer.give_item(session, item_id, count).is_empty():
		return false
	session.send_to_client(UserEffectPackets.quest_items_effect([[item_id, count]]))
	return true


## Takes [param count] of [param item_id], with the gray chat line "X xN has been lost. (Tab)" (live, 2026-10-28:
## handing items to an NPC shows it); false (and nothing taken) when the character has fewer.
func take_item(item_id: int, count: int = 1) -> bool:
	var changed: Dictionary = session.character.inventory.take_item(item_id, count)
	if changed.is_empty():
		return false
	session.send_to_client(InventoryPackets.inventory_operation(ItemData.get_tab(item_id), changed))
	session.send_to_client(UserEffectPackets.quest_items_effect([[item_id, -count]]))
	return true


## An NPC's crafting trade (Nexon's inventory.exchange): takes [param mesos] and [param materials] ([item, count]
## pairs) and gives [param count] of [param product]; false, with nothing changed, when the character lacks any of
## them or the product doesn't fit.
func exchange(mesos: int, materials: Array, product: int, count: int = 1) -> bool:
	if get_mesos() < mesos:
		return false
	for material: Array in materials:
		if count_item(int(material[0])) < int(material[1]):
			return false
	if not give_item(product, count):
		return false
	for material: Array in materials:
		take_item(int(material[0]), int(material[1]))
	gain_mesos(-mesos)
	return true


## Shows field effect [param subtype] with [param fields] to everyone in the character's map.
func field_effect(subtype: int, fields: Dictionary = { }) -> void:
	if session.field != null:
		session.field.field_effect(subtype, fields)


## The maps this script can carry the character to from map [param from_map] (the dev tools' map viewer,
## [MapGraph]); no gameplay reads it. A script that teleports lists its destinations; a cab between towns lists
## none, since a line from every town to every other says nothing about the world.
static func get_teleports(_from_map: int) -> Array[int]:
	return []


## Sends the character to map [param map_id] (at portal [param portal_name], the map's spawn when empty).
func warp(map_id: int, portal_name: String = "") -> void:
	server.set_field(session, map_id, portal_name)


## Sends the character to map [param map_id], landing at [param spot] of it (a position teleport within the
## character's own map).
func warp_to_spot(map_id: int, spot: Vector2i) -> void:
	if session.field != null and session.field.map_id == map_id:
		session.send_to_client(TransferPackets.position_teleport(spot.x, spot.y))
	else:
		server.set_field(session, map_id, "", -1, spot)


## Sends the character into a free copy of instanced map [param base_map_id] ([method GameServer.allocate_instance]);
## false when every copy is taken.
func warp_to_instance(base_map_id: int) -> bool:
	var map_id: int = server.allocate_instance(base_map_id)
	if map_id == 0:
		return false
	warp(map_id)
	return true


## The current map's return map (info "returnMap"), or 0.
func get_return_map() -> int:
	var info: MapInfoData = session.field.data.info if session.field != null else null
	return info.return_map if info != null else 0
