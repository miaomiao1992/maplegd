## Effect items (cash 501xxxx; decomp/spec/ui-windows.md item keys, "501xxxx effects"): the client turns one on or
## off (item 0) and shows it at once; the server checks the item is in the Cash tab, keeps the active id in QuestEx
## 27038 "itemid" (shown again after a login while the item is still held) and tells the others in the map, who also
## get it with the character's enter data.
class_name ServerEffectItems
extends RefCounted

## Aliases of [EffectItems] kept for the tests and files being edited elsewhere.
const RECORD: int = EffectItems.RECORD
const KEY: String = EffectItems.KEY


## The request ([constant Packet.EFFECT_ITEM_USE]: "item_id", 0 to turn it off).
static func use(session: ClientSession, message: Dictionary) -> void:
	var character: ServerCharacter = session.character
	var item_id: int = int(message.get("item_id", 0))
	if (
		item_id != 0
		and (
			not EffectItems.is_effect_item(item_id) or character.inventory.count_item(item_id) == 0
			or character.stats.temporary.has_stat(TemporaryStats.MORPH)
		)
	):
		item_id = 0
	_set_active(session, item_id)


## At a stage entry: the saved effect comes back while its item is held, else it's dropped.
static func restore(session: ClientSession) -> void:
	var character: ServerCharacter = session.character
	var saved: int = int(QuestRecords.parse_ex(str(character.quests.ex.get(EffectItems.RECORD, ""))).get(
			EffectItems.KEY,
			0,
		))
	if saved != 0 and character.inventory.count_item(saved) == 0:
		saved = 0
	character.effect_item = saved
	if saved != 0:
		session.send_to_client(Packet.effect_item(character.id, saved))
	elif character.quests.ex.has(EffectItems.RECORD):
		_set_active(session, 0)


static func _set_active(session: ClientSession, item_id: int) -> void:
	var character: ServerCharacter = session.character
	character.effect_item = item_id
	character.quests.ex[EffectItems.RECORD] = QuestRecords.format_ex({ EffectItems.KEY: item_id }) if item_id != 0 else ""
	session.send_to_client(Packet.quest_ex(EffectItems.RECORD, character.quests.ex[EffectItems.RECORD]))
	if session.field != null:
		session.field.broadcast_others(session, Packet.effect_item(character.id, item_id))
