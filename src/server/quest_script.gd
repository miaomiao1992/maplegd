## A quest's server script (decomp/spec/quests.md 4-6: a `startscript`, `endscript` or `failscript`): one file per
## script name at res://server/scripts/quest/<name>.gd extending this class and overriding [method talk], run like
## an NPC conversation with the quest's NPC speaking. The quest only starts or completes when the script calls
## [method start_quest] / [method complete_quest] (the plain requests are refused for scripted quests).
class_name QuestScript
extends NpcScript

const SCRIPT_PATH: String = "res://server/scripts/quest/%s.gd"
## The id sent when the request names no NPC (selfStart quests); the player speaks those lines (param 0x10, RE
## 2026-10-28), so it isn't drawn.
const DEFAULT_SPEAKER: int = 9010000

var quest: QuestData
## The request that ran the script (its NPC and position).
var request: Dictionary = { }


## Starts the quest as an ordinary start would (its checks, Act/0 items and mesos).
func start_quest() -> bool:
	return ServerQuests.start(session, quest, request, true)


## Completes the quest as an ordinary completion would (its checks and Act/1), with reward choice [param selection].
func complete_quest(selection: int = -1) -> bool:
	var completion: Dictionary = request.duplicate()
	completion["selection"] = selection
	return ServerQuests.complete(server, session, quest, completion, true)
