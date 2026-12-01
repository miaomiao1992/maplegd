## Effects Settings (avatar.md 33a; build note 2026-11-18 "Effects Settings" 1.1-1.2): a character's five effect
## flags ([EffectOptions]). The server keeps them in QuestEx 90013 (the record the character's own client reads them
## from, so it is sent on every change), carries them in the character's look ([method ServerCharacter.get_look]) and
## tells everyone in the map when they change.
class_name ServerEffectOptions
extends RefCounted


## The request ([constant Packet.EFFECT_OPTIONS_CHANGE]: "flags", five 0 / 1 values). Refused while dead or with
## anything but five 0 / 1 values. The sender is answered every time, a refusal with its unchanged flags: the answer
## ends the client's exclusive request.
static func change(session: ClientSession, message: Dictionary) -> void:
	var character: ServerCharacter = session.character
	var flags: Variant = message.get("flags")
	var old_options: int = character.get_effect_options()
	var options: int = old_options
	if character.stats.hp > 0 and EffectOptions.are_valid_values(flags):
		options = EffectOptions.from_values(flags)
	var answer: Dictionary = UserPackets.effect_options(character.id, EffectOptions.to_values(options))
	if options == old_options:
		session.send_to_client(answer)
		return
	character.quests.ex[EffectOptions.RECORD] = EffectOptions.to_record(options)
	# The record first: the client's look rebuilds read it.
	session.send_to_client(QuestPackets.quest_ex(EffectOptions.RECORD, character.quests.ex[EffectOptions.RECORD]))
	session.send_to_client(answer)
	if session.field != null:
		session.field.broadcast_others(session, answer)
