## The client's whispers (social.md "Whispers and find", "Slash commands"): the whisper partner and history (up to
## 10 names, newest first, filled by the name prompt, /w <name> and received whispers), sending (one at a time; no
## local echo: the sent line shows on the server's success), received lines, and GM find.
class_name WhisperClient
extends RefCounted

## The chat target should switch to whispering [param partner].
signal partner_chosen(partner: String)

## Chat lines (StringPool ids in social.md): sent / received at chat type 1, the refusals at type 11.
const SENT_LINE: String = "%s<< %s"
const RECEIVED_LINE: String = "%s>> %s"
const RECEIVED_OTHER_CHANNEL: String = "%s[%s]>> %s"
const OTHER_CHANNEL: String = "Other Channel"
const NOT_FOUND: String = "Could not find %s."
const BLOCKED: String = "'%s' have currently disabled whispers."
const TRY_AGAIN: String = "Please try again."
const NO_PARTNER: String = "There is no one to whisper to."
const INVISIBLE: String = "You cannot use the View Location function while you are using an Invisible Login."
const PROMPT: String = "Please enter the person you want to whisper to."
const INCORRECT_ID: String = "Incorrect ID."
const SELF: String = "You can't whisper to yourself."
## SP 1917 (chat type 8), after whispering out with one's own Whispers option off.
const OWN_BLOCKED: String = "Since the character has the whispers blocked at this point, you may not receive an answer."
const OWN_BLOCKED_TYPE: int = 8
const FOUND_IN_MAP: String = "'%s' is currently at '%s'."
const FOUND_OTHER_CHANNEL: String = "'%s' is at '%s'."
const FOUND_CASH_SHOP: String = "'%s' is at the Cash Shop."
const HISTORY_SIZE: int = 10
const NAME_MIN: int = 4
const NAME_MAX: int = 12

## The current whisper partner (empty for none).
var partner: String = ""
## Names, newest first.
var history: Array[String] = []
## Whether the character appears offline (whispers are refused then).
var invisible: bool = false
var _pending: bool = false
var _pending_text: String = ""
var _hud: Hud
var _send: Callable
var _get_character_name: Callable
var _is_gm: Callable


func _init(hud: Hud, send: Callable, get_character_name: Callable, is_gm: Callable) -> void:
	_hud = hud
	_send = send
	_get_character_name = get_character_name
	_is_gm = is_gm


## Runs a whisper slash command; false when [param line] isn't one.
func run_command(line: String) -> bool:
	var words: PackedStringArray = line.strip_edges().split(" ", false, 1)
	var rest: String = words[1].strip_edges() if words.size() > 1 else ""
	match words[0].to_lower():
		"/reply", "/r":
			if history.is_empty():
				_line(NO_PARTNER)
			else:
				choose(history[0])
		"/whisper", "/w", "/t":
			if rest.is_empty():
				_hud.ask_name(PROMPT, choose)
			else:
				# The whole rest is the name ("/w Name text" fails the name check).
				choose(rest)
		"/find":
			# Open to everyone (the user's call; CW keeps it for GMs, players use the buddy list).
			if not rest.is_empty():
				_send.call(Packet.find(rest))
		_:
			return false
	return true


## A megaphone's whisper badge: [param name_text] goes to the top of the history and the name prompt opens
## (SP 1104; social.md "Item megaphone details", the link 3).
func ask_for(name_text: String) -> void:
	_remember(name_text)
	# The prompt starts with it (M: CW's combo pre-selection).
	NamePromptDialog.last_name = name_text
	_hud.ask_name(PROMPT, choose)


## Makes [param name_text] the partner after the name checks, puts it first in the history and switches the target.
func choose(name_text: String) -> void:
	name_text = name_text.strip_edges()
	if not _is_valid_name(name_text):
		_hud.show_notice(INCORRECT_ID)
		return
	if name_text.nocasecmp_to(str(_get_character_name.call())) == 0:
		_hud.show_notice(SELF)
		return
	_remember(name_text)
	partner = name_text
	partner_chosen.emit(partner)


## Whispers [param text] to the partner.
func send_line(text: String) -> void:
	if partner.is_empty():
		_line(NO_PARTNER)
		return
	if invisible:
		_line(INVISIBLE)
		return
	if _pending:
		_line(TRY_AGAIN)
		return
	_pending = true
	_pending_text = text
	_send.call(Packet.whisper(partner, text))
	if not GameOptions.get_options().is_on(GameOptions.WHISPER):
		_hud.chat_log.add_line(OWN_BLOCKED, OWN_BLOCKED_TYPE)


## The whisper and find messages.
func register(router: MessageRouter) -> void:
	router.on(Packet.WHISPER_RESULT, _on_whisper_result)
	router.on(Packet.WHISPER_IN, _on_whisper_in)
	router.on(Packet.FIND_RESULT, _show_find)


func _on_whisper_result(message: Dictionary) -> void:
	_pending = false
	var target: String = str(message["target"])
	if bool(message.get("found", false)):
		_hud.chat_log.add_line(SENT_LINE % [target, _pending_text], ChatType.WHISPER)
	elif bool(message.get("blocked", false)):
		_hud.chat_log.add_line(BLOCKED % target, ChatType.WHISPER)
	else:
		# A failed whisper still echoes the line, then SP 133.
		_hud.chat_log.add_line(SENT_LINE % [target, _pending_text], ChatType.WHISPER)
		_line(NOT_FOUND % target)


func _on_whisper_in(message: Dictionary) -> void:
	var sender: String = str(message["name"])
	# Whispers off: dropped and the sender told (ui-windows.md 73b); a GM's still arrives.
	if not GameOptions.get_options().is_on(GameOptions.WHISPER) and not bool(message.get("gm", false)):
		_send.call(Packet.whisper_block(sender))
		return
	_remember(sender)
	var shown: String = (
		RECEIVED_LINE % [sender, message["text"]]
		if bool(message.get("same_channel", true))
		else RECEIVED_OTHER_CHANNEL % [sender, _channel_name(message), message["text"]]
	)
	_hud.chat_log.add_line(shown, ChatType.WHISPER)


func _show_find(message: Dictionary) -> void:
	var target: String = str(message["target"])
	match int(message["kind"]):
		Packet.FIND_MAP:
			var data: MapData = (
				Assets.map_data(int(message["map_id"])) if Assets.has_map(int(message["map_id"])) else null
			)
			var where: String = (
				"%s : %s" % [data.street_name, data.map_name]
				if data != null
				else str(message["map_id"])
			)
			if _is_gm.call():
				where += " (%d)" % int(message["map_id"])
			_hud.chat_log.add_line(FOUND_IN_MAP % [target, where], ChatType.GRAY)
		Packet.FIND_OTHER_CHANNEL:
			_line(FOUND_OTHER_CHANNEL % [target, _channel_name(message)])
		Packet.FIND_CASH_SHOP:
			_line(FOUND_CASH_SHOP % target)
		_:
			_line(NOT_FOUND % target)


## A channel's name from the message, else "Other Channel" (SP 3808).
func _channel_name(message: Dictionary) -> String:
	var shown: String = str(message.get("channel_name", ""))
	return shown if not shown.is_empty() else OTHER_CHANNEL


func _remember(name_text: String) -> void:
	for index: int in range(history.size() - 1, -1, -1):
		if history[index].nocasecmp_to(name_text) == 0:
			history.remove_at(index)
	history.push_front(name_text)
	if history.size() > HISTORY_SIZE:
		history.resize(HISTORY_SIZE)


## 4-12 letters or digits (ui.md 8a).
static func _is_valid_name(name_text: String) -> bool:
	if name_text.length() < NAME_MIN or name_text.length() > NAME_MAX:
		return false
	for character: String in name_text:
		var code: int = character.unicode_at(0)
		if not ((code >= 48 and code <= 57) or (code >= 65 and code <= 90) or (code >= 97 and code <= 122)):
			return false
	return true


func _line(text: String) -> void:
	_hud.chat_log.add_line(text, ChatType.SYSTEM)
