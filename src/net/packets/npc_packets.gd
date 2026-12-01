## NPC talk's messages (npcs.md "Client and server", "Script dialogs").
## The ops stay in [Packet], the op registry.
class_name NpcPackets
extends RefCounted


static func npc_talk(npc_id: int, x: int, y: int) -> Dictionary:
	return { "op": Packet.NPC_TALK, "npc_id": npc_id, "x": x, "y": y }


## A script dialog of [param type] ([NpcScript] constants) from [param npc_id]: [param text] and [param extra]
## (Say: prev / next; AskNumber: default / min / max; AskText: default / min / max; param bits as "param").
static func npc_dialog(npc_id: int, type: int, text: String, extra: Dictionary = { }) -> Dictionary:
	var message: Dictionary = { "op": Packet.NPC_DIALOG, "npc_id": npc_id, "type": type, "text": text }
	message.merge(extra)
	return message


static func npc_dialog_reply(type: int, answer: Variant) -> Dictionary:
	return { "op": Packet.NPC_DIALOG_REPLY, "type": type, "answer": answer }
