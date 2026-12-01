## Quests' messages (quests.md "Actions", "Records", "Results"): the actions, the result codes and their
## builders.
## The ops stay in [Packet], the op registry.
class_name QuestPackets
extends RefCounted

## [constant Packet.QUEST_ACTION] actions.
const RESTORE_ITEM: int = 0
const START: int = 1
const COMPLETE: int = 2
const FORFEIT: int = 3
## A quest's start, end or fail script (quests.md 4-6).
const START_SCRIPT: int = 4
const END_SCRIPT: int = 5
const FAIL_SCRIPT: int = 6
const SUCCESS_ACK: int = 7
## [constant Packet.QUEST_RESULT] codes (CW numbering).
const TIMERS_STARTED: int = 8
const TIMERS_ENDED: int = 9
const SUCCESS: int = 12
const UNKNOWN_ERROR: int = 13
const INVENTORY_FULL: int = 14
const NO_MESOS: int = 15
const MESO_CAP: int = 16
const EXPIRED: int = 20


## A quest request: [param action] (the actions above) on [param quest_id] at NPC [param npc_id] ([param x],
## [param y] the character), [param selection] the chosen reward item (−1 for none).
static func quest_action(
	action: int,
	quest_id: int,
	npc_id: int = 0,
	x: int = 0,
	y: int = 0,
	selection: int = -1,
) -> Dictionary:
	return {
		"op": Packet.QUEST_ACTION,
		"action": action,
		"quest_id": quest_id,
		"npc_id": npc_id,
		"x": x,
		"y": y,
		"selection": selection,
	}


## Quest [param quest_id]'s record became [param state] ([enum QuestRecords.State]) with [param value].
static func quest_record(quest_id: int, state: int, value: Variant) -> Dictionary:
	return { "op": Packet.QUEST_RECORD, "quest_id": quest_id, "state": state, "value": value }


## A quest result [param code]; success carries the NPC and the next quest.
static func quest_result(code: int, quest_id: int = 0, npc_id: int = 0, next_quest: int = 0) -> Dictionary:
	return { "op": Packet.QUEST_RESULT, "code": code, "quest_id": quest_id, "npc_id": npc_id, "next_quest": next_quest }


## Every quest record: started (id → progress) and completed (id → time).
static func quest_records(
	started: Dictionary,
	completed: Dictionary,
	ex: Dictionary = { },
	journal_open: bool = false,
) -> Dictionary:
	return {
		"op": Packet.QUEST_RECORDS,
		"started": started.duplicate(),
		"completed": completed.duplicate(),
		"ex": ex.duplicate(),
		# The clone's own field: whether The Marks We Leave Behind is open to the character (beta accounts only).
		"journal_open": journal_open,
	}


static func quest_ex(quest_id: int, value: String) -> Dictionary:
	return { "op": Packet.QUEST_EX, "quest_id": quest_id, "value": value }
