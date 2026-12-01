## The client's half of Effects Settings (avatar.md 33a; build note 2026-11-18 "Effects Settings" 1.2, 1.4): the
## window (the Equipment window's EFFECTS button), the request with its client checks, the flags the server sends for
## any character in the map, and the local character's own flags, read from QuestEx 90013 whenever it arrives.
class_name EffectOptionsClient
extends FieldClient

## SP 6397 / SP 130, as chat lines: the request can't go out while dead / during another exclusive request.
const DEAD: String = "You can't change this option while dead."
const TRY_AGAIN: String = "Please try again."
## The exclusive gate's gap for the request.
const GATE_MS: int = 500

var _window: EffectSettingsWindow
## The local character's flags when the window opened: OK sends only a change from them.
var _opened_with: int = EffectOptions.ALL_ON


func bind_hud() -> void:
	if hud.equipment_window != null:
		hud.equipment_window.effects_wanted.connect(open)


func register(router: MessageRouter) -> void:
	router.on(Packet.EFFECT_OPTIONS, _on_effect_options)
	router.on(Packet.QUEST_EX, _on_quest_ex)
	router.on(Packet.QUEST_RECORDS, _on_quest_records)


## Opens the window on a copy of the local character's flags (nothing while it is open).
func open() -> void:
	if is_instance_valid(_window):
		return
	_opened_with = field.player.effect_options if field.player != null else EffectOptions.ALL_ON
	_window = EffectSettingsWindow.create()
	_window.options = _opened_with
	_window.confirmed.connect(_confirm)
	_window.close_requested.connect(close)
	hud.show_effect_settings(_window, close)


func close() -> void:
	if is_instance_valid(_window):
		_window.queue_free()
	_window = null


## The window, or null while it is closed.
func get_window() -> EffectSettingsWindow:
	return _window if is_instance_valid(_window) else null


## OK: the window closes either way; changed flags go out unless the character is dead or another exclusive request
## is pending or under 500 ms old, which each leave a chat line instead.
func _confirm(options: int) -> void:
	close()
	if options == _opened_with or field.connection == null:
		return
	var alive: bool = field.player_stats.hp > 0
	if not hud.exclusive_gate.begin(alive, GATE_MS):
		hud.chat_log.add_line(TRY_AGAIN if alive else DEAD, ChatType.SYSTEM)
		return
	send(UserPackets.effect_options_change(EffectOptions.to_values(options)))


## A character's flags. The local character's are the answer to its request (also a refused one): the exclusive
## request ends.
func _on_effect_options(message: Dictionary) -> void:
	var character_id: int = int(message["character_id"])
	var options: int = EffectOptions.from_values(message.get("flags", []))
	if field.is_own(character_id):
		hud.exclusive_gate.clear()
		if field.player != null:
			field.player.set_effect_options(options)
		return
	var changed: RemoteCharacter = field.remotes.characters.get(character_id) if field.remotes != null else null
	if changed != null and EffectOptions.get_from_look(changed.look) != options:
		changed.set_look(EffectOptions.put_in_look(changed.look, options))


func _on_quest_ex(message: Dictionary) -> void:
	if int(message["quest_id"]) == EffectOptions.RECORD:
		_apply_record(str(message["value"]))


func _on_quest_records(message: Dictionary) -> void:
	var ex: Dictionary = message.get("ex", { })
	for quest_id: Variant in ex:
		if int(quest_id) == EffectOptions.RECORD:
			_apply_record(str(ex[quest_id]))


func _apply_record(text: String) -> void:
	if field.player != null:
		field.player.set_effect_options(EffectOptions.from_record(text))
