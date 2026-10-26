## A server-side NPC script: one file per NPC at res://server/scripts/npc/<template id, 7 digits>.gd extending this
## class and overriding [method talk]. Scripts run top to bottom, awaiting each dialog (decomp/spec/npcs.md "Script
## dialogs"): [code]if await ask_yes_no("…") == YES:[/code]. When the player closes a dialog the conversation
## ends: every later dialog call returns at once with [constant CLOSED] (or null), and the script should return.
## The client only shows the dialogs; every check and change (items, mesos, warps) happens here.
class_name NpcScript
extends RefCounted

## The player answered the open dialog (the server's [method receive_answer]).
signal replied(answer: Variant)

## Dialog types (CW numbering; npcs.md 3).
const SAY: int = 1
const YES_NO: int = 3
const ASK_TEXT: int = 4
const ASK_NUMBER: int = 5
const ASK_MENU: int = 6
const ACCEPT: int = 16
## The citizenship contract's result (its kinds are 67-71).
const CONTRACT_RESULT: int = 72
## The salon's style choice (the avatar dialog, CUtilDlgEx kind 18; "coupon", "kind", "styles"): the chosen style's
## full id, or null; and the result (UtilDlgEx_AvatarResult; "before", "after" looks): confirmed (1) or null.
const STYLE_CHOICE: int = 18
const STYLE_RESULT: int = 73
## Answers: Say 1 next / 0 prev, YesNo and Accept 1 / 0, everything −1 when closed.
const NEXT: int = 1
const PREV: int = 0
const YES: int = 1
const NO: int = 0
const CLOSED: int = -1
## The tag [method todo] puts on lines still missing their real text.
const TODO_DIALOG: String = "TODO_DIALOG"

var npc_id: int = 0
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
	session.send_to_client(Packet.npc_dialog(npc_id, CONTRACT_RESULT, "", { "success": success }))


## Sends a dialog and waits for its answer (null once the conversation has ended).
func _ask(type: int, text: String, extra: Dictionary = { }) -> Variant:
	if ended:
		return null
	pending_type = type
	session.send_to_client(Packet.npc_dialog(npc_id, type, text, extra))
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


## Advances the character to [param job] ([method CharacterGrowth.advance_job]), fully healed (the user's call), and
## tells the client (a job change plays the JobChanged effect and opens the skill window on the new book there).
func change_job(job: int) -> void:
	var stats: CharacterStats = session.character.stats
	var sp_before: int = int(stats.sp.get(job, 0))
	var changed: Array[String] = CharacterGrowth.advance_job(stats, job, server.random if server != null else null)
	# Healed to the new maxima (equipment and the new job's passives counted).
	stats.hp = session.character.get_max_hp()
	stats.mp = session.character.get_max_mp()
	changed.append_array(["hp", "mp"])
	session.send_to_client(Packet.stat_changed(session.character.get_stat_values(changed)))
	session.send_to_client(Packet.inc_sp(job, int(stats.sp.get(job, 0)) - sp_before))


## How many of [param item_id] the character holds.
func count_item(item_id: int) -> int:
	var held: int = 0
	for entry: Array in session.character.inventory.tabs.get(ItemData.get_tab(item_id), { }).values():
		if int(entry[0]) == item_id:
			held += int(entry[1])
	return held


## The character's HP and maximum HP.
func get_hp() -> int:
	return session.character.stats.hp


func get_max_hp() -> int:
	return session.character.get_max_hp()


## Changes the character's HP by [param amount] (kept between 0 and the maximum) and sends it.
func change_hp(amount: int) -> void:
	var character: ServerCharacter = session.character
	character.stats.hp = clampi(character.stats.hp + amount, 0, character.get_max_hp())
	session.send_to_client(Packet.stat_changed(character.get_stat_values(["hp"])))


## Gives [param amount] EXP with the quest-style gray chat line ("You received EXP (+n)").
func gain_exp(amount: int) -> void:
	var character: ServerCharacter = session.character
	var changed: Array[String] = character.gain_exp(amount, server.exp_table)
	session.send_to_client(Packet.stat_changed(character.get_stat_values(changed)))
	session.send_to_client(Packet.inc_exp(amount, true, true))


## Gives [param count] of [param item_id] like [method give_item], with the quest-style gray chat line
## ("X xN earned. (Tab)"); false when it doesn't fit.
func give_quest_item(item_id: int, count: int = 1) -> bool:
	if not give_item(item_id, count):
		return false
	session.send_to_client(Packet.quest_items_effect([[item_id, count]]))
	return true


## Gives (or, negative, takes) [param amount] mesos; false (and nothing changes) when the character can't pay.
func gain_mesos(amount: int) -> bool:
	var stats: CharacterStats = session.character.stats
	if stats.meso + amount < 0:
		return false
	stats.meso += amount
	session.send_to_client(Packet.stat_changed(session.character.get_stat_values(["meso"])))
	return true


## Quest [param quest_id]'s state for the character ([enum QuestRecords.State]).
func get_quest_state(quest_id: int) -> QuestRecords.State:
	return session.character.quests.get_state(quest_id)


## Gives [param count] of [param item_id] (equipment as new items); false when it doesn't fit.
func give_item(item_id: int, count: int = 1) -> bool:
	var item: ItemData = Assets.item(item_id)
	if item == null:
		return false
	var stats: Dictionary = EquipSlots.make_stats(item.info) if EquipSlots.get_slot(item_id) != 0 else { }
	var changed: Dictionary = session.character.inventory.add(item_id, count, item.get_slot_max(), stats)
	if changed.is_empty():
		return false
	session.send_to_client(Packet.inventory_operation(ItemData.get_tab(item_id), changed))
	return true


## Takes [param count] of [param item_id]; false (and nothing taken) when the character has fewer.
func take_item(item_id: int, count: int = 1) -> bool:
	var changed: Dictionary = session.character.inventory.take_item(item_id, count)
	if changed.is_empty():
		return false
	session.send_to_client(Packet.inventory_operation(ItemData.get_tab(item_id), changed))
	return true


## Shows field effect [param subtype] with [param fields] to everyone in the character's map.
func field_effect(subtype: int, fields: Dictionary = { }) -> void:
	if session.field != null:
		session.field.field_effect(subtype, fields)


## Sends the character to map [param map_id] (at portal [param portal_name], the map's spawn when empty).
func warp(map_id: int, portal_name: String = "") -> void:
	server.set_field(session, map_id, portal_name)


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
