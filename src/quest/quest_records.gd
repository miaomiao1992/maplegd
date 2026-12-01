## A character's quest records (decomp/spec/quests.md "Records"): the started quests with their progress strings,
## the completed ones with when they were completed (Unix seconds; CW keeps a FILETIME), and the quest-ex records.
## The server owns the real copy; the client keeps the one the server's updates build.
class_name QuestRecords
extends RefCounted

## Record states (quests.md "Records" 5).
enum State {
	NOT_STARTED = 0,
	STARTED = 1,
	COMPLETED = 2,
}

## Quest id → progress string (3 digits per mob of its complete check).
var started: Dictionary[int, String] = { }
## Quest id → completion time (Unix seconds).
var completed: Dictionary[int, int] = { }
## Quest id → "key=value;…" string.
var ex: Dictionary[int, String] = { }


func get_state(quest_id: int) -> State:
	if started.has(quest_id):
		return State.STARTED
	if completed.has(quest_id):
		return State.COMPLETED
	return State.NOT_STARTED


## Applies a record update: [param state] with [param value] (the progress string for STARTED, the completion time
## for COMPLETED, whether to also drop the completed record for NOT_STARTED).
func apply(quest_id: int, state: State, value: Variant) -> void:
	match state:
		State.NOT_STARTED:
			started.erase(quest_id)
			if value:
				completed.erase(quest_id)
		State.STARTED:
			started[quest_id] = str(value)
		State.COMPLETED:
			started.erase(quest_id)
			completed[quest_id] = int(value)


## How many of mob entry [param index] were killed, from [param progress] (3 digits per entry; quests.md Formulas).
static func get_mob_count(progress: String, index: int) -> int:
	var from: int = index * 3
	return progress.substr(from, 3).to_int() if progress.length() >= from + 3 else 0


## A quest-ex record's keys and values: "a=1;b=2" → {"a": "1", "b": "2"} (a pair without "=" is skipped).
static func parse_ex(text: String) -> Dictionary:
	var values: Dictionary = { }
	for pair: String in text.split(";", false):
		var parts: PackedStringArray = pair.split("=", true, 1)
		if parts.size() == 2:
			values[parts[0]] = parts[1]
	return values


## [param values] as a quest-ex record's text, keys sorted.
static func format_ex(values: Dictionary) -> String:
	var keys: Array = values.keys()
	keys.sort()
	return ";".join(
		keys.map(
			func(key: Variant) -> String:
				return "%s=%s" % [key, values[key]],
		)
	)


## [param progress] with mob entry [param index]'s count set to [param count] (0..999), padded to [param entries].
static func set_mob_count(progress: String, index: int, count: int, entries: int) -> String:
	var padded: String = progress
	while padded.length() < entries * 3:
		padded += "000"
	return padded.substr(0, index * 3) + "%03d" % clampi(count, 0, 999) + padded.substr(index * 3 + 3)
