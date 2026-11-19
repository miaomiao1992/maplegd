## A party of up to [constant MAX_MEMBERS] characters (social.md "Party"): its leader, its members in join order, the
## Pick-Up Rights mode, and what the server last knew of each member (name, job, level, channel, map).
class_name ServerParty
extends RefCounted

const MAX_MEMBERS: int = 6

var id: int = 0
var leader_id: int = 0
## Pick-Up Rights ([constant Parties.LOOT_CONTRIBUTION] and so on; social.md "Party" 8): a new party's mode is
## Contribution.
var loot_mode: int = Parties.LOOT_CONTRIBUTION
var member_ids: Array[int] = []
## character id → {"name", "job", "level", "channel", "map_id"}.
var members: Dictionary[int, Dictionary] = { }


func _init(party_id: int) -> void:
	id = party_id


func has_member(character_id: int) -> bool:
	return members.has(character_id)


func is_full() -> bool:
	return member_ids.size() >= MAX_MEMBERS


func is_online(character_id: int) -> bool:
	return members.has(character_id) and int(members[character_id]["channel"]) != Parties.OFFLINE


## Adds or refreshes [param character]'s record, online on [param channel] (or [constant Parties.OFFLINE]).
func set_member(character: ServerCharacter, channel: int, map_id: int) -> void:
	if not members.has(character.id):
		member_ids.append(character.id)
	members[character.id] = {
		"name": character.stats.character_name,
		"job": character.stats.job,
		"level": character.stats.level,
		"channel": channel,
		"map_id": map_id,
	}


func remove_member(character_id: int) -> void:
	member_ids.erase(character_id)
	members.erase(character_id)


## The party as the client's party data (social.md "Party" 10): members in order with their records.
func describe() -> Dictionary:
	var listed: Array = []
	for character_id: int in member_ids:
		var record: Dictionary = members[character_id].duplicate()
		record["character_id"] = character_id
		listed.append(record)
	return { "party_id": id, "leader_id": leader_id, "loot_mode": loot_mode, "members": listed }
