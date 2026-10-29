## The server's half of citizenship (characters.md "Citizenship"; CW-only): it owns quest-ex record
## [constant Citizenship.RECORD] and updates it like any quest-ex record. Contribution gains (quests, the clerks)
## add to the town's cumulative total and show the "You have gained %s Contribution (+%d)" line and effect 83;
## joining, transferring and promotions (effect 84) are the town clerks' (Arthur 229, Roxy 425) and call in here.
## Promotion is never automatic. A Citizen of Honor is announced to the world (SP 6073).
class_name ServerCitizenship
extends RefCounted

## Coming back to a town left before costs this much (the contract's "Reactivation Fee"; 100,000 per the wiki's
## "each switch", cw-systems.md §25; moving to a new town is free, its terms say the fee is for coming back).
const REACTIVATION_FEE: int = 100_000
const HONOR_ANNOUNCEMENT: String = "Let us all congratulate %s for becoming a Citizen of Honor in %s!"


static func get_text(character: ServerCharacter) -> String:
	return character.quests.ex.get(Citizenship.RECORD, "")


static func get_active_town(character: ServerCharacter) -> int:
	return Citizenship.get_active_town(get_text(character))


## Whether quest-ex text [param text] holds a town ever joined.
static func has_joined(text: String) -> bool:
	return Citizenship.TOWNS.any(
		func(town: int) -> bool:
			return int(Citizenship.get_town(text, town)["state"]) != Citizenship.NEVER,
	)


## Whether [param session]'s character or any other character of its account in its world ever joined a town: the
## Character Info's CITIZENSHIP button is disabled otherwise (live). The others are read from the store as saved.
static func is_account_citizen(server: GameServer, session: ClientSession) -> bool:
	if has_joined(get_text(session.character)):
		return true
	if server == null or server.store == null or session.account_id <= 0:
		return false
	for record: Dictionary in server.store.list_characters(session.account_id, session.world):
		if int(record.get("id", 0)) == session.character.id:
			continue
		var ex: Dictionary = ((record.get("data", { }) as Dictionary).get("quests", { }) as Dictionary).get("ex", { })
		if has_joined(str(ex.get(Citizenship.RECORD, ex.get(str(Citizenship.RECORD), "")))):
			return true
	return false


static func get_town(character: ServerCharacter, town: int) -> Dictionary:
	return Citizenship.get_town(get_text(character), town)


## Writes [param town]'s fields ([param fields]: "state", "grade", "contribution") and sends the record.
static func set_town(session: ClientSession, town: int, fields: Dictionary) -> void:
	var character: ServerCharacter = session.character
	var values: Dictionary = QuestRecords.parse_ex(get_text(character))
	for entry: Array in [["state", "st"], ["grade", "gr"], ["contribution", "ct"]]:
		if fields.has(entry[0]):
			values["%s%d" % [entry[1], town]] = str(int(fields[entry[0]]))
	character.quests.ex[Citizenship.RECORD] = QuestRecords.format_ex(values)
	session.send_to_client(QuestPackets.quest_ex(Citizenship.RECORD, character.quests.ex[Citizenship.RECORD]))


## Adds [param amount] contribution to [param town] (the active town when 0): the line and effect 83, up to the
## grade's maximum ([method Citizenship.get_max_contribution]). Nothing for a town the character never joined.
static func add_contribution(session: ClientSession, amount: int, town: int = 0) -> void:
	if amount <= 0:
		return
	if town == 0:
		town = get_active_town(session.character)
	var record: Dictionary = get_town(session.character, town)
	if town == 0 or int(record["state"]) == Citizenship.NEVER:
		return
	var held: int = int(record["contribution"])
	var total: int = mini(held + amount, maxi(Citizenship.get_max_contribution(int(record["grade"])), held))
	if total <= held:
		return
	set_town(session, town, { "contribution": total })
	# The line shows what was taken in (M).
	session.send_to_client(UserEffectPackets.citizenship_effect(UserEffectPackets.CITIZENSHIP_GET, town, total - held))


## Joins [param town] (grade 1), or comes back to it with its banked grade and contribution; any other active town
## turns inactive. False when the character is below level 12 or already active there. With [param effect] the
## CitizenshipGet effect goes out at once (a clerk sends it itself, after its welcome line).
static func join(session: ClientSession, town: int, effect: bool = true) -> bool:
	var character: ServerCharacter = session.character
	if not town in Citizenship.TOWNS or character.stats.level < Citizenship.get_required_level(1):
		return false
	var record: Dictionary = get_town(character, town)
	if int(record["state"]) == Citizenship.ACTIVE:
		return false
	for other: int in Citizenship.TOWNS:
		if other != town and int(get_town(character, other)["state"]) == Citizenship.ACTIVE:
			set_town(session, other, { "state": Citizenship.INACTIVE })
	set_town(
		session,
		town,
		{
			"state": Citizenship.ACTIVE,
			"grade": maxi(int(record["grade"]), 1),
			"contribution": int(record["contribution"]),
		},
	)
	if effect:
		session.send_to_client(UserEffectPackets.citizenship_effect(UserEffectPackets.CITIZENSHIP_GET, town, 0))
	return true


## Returns to [param town] (left before) for [constant REACTIVATION_FEE] mesos; false without the mesos.
static func reactivate(session: ClientSession, town: int, effect: bool = true) -> bool:
	var stats: CharacterStats = session.character.stats
	if stats.meso < REACTIVATION_FEE or not join(session, town, effect):
		return false
	stats.meso -= REACTIVATION_FEE
	session.send_to_client(CharacterPackets.stat_changed(session.character.get_stat_values(["meso"])))
	return true


## Promotes the active town's grade when the level and contribution allow it: effect 84, and the world hears a new
## Citizen of Honor. False otherwise.
static func promote(server: GameServer, session: ClientSession) -> bool:
	var character: ServerCharacter = session.character
	var town: int = get_active_town(character)
	if town == 0:
		return false
	var record: Dictionary = get_town(character, town)
	var grade: int = int(record["grade"])
	if not Citizenship.can_promote(grade, character.stats.level, int(record["contribution"])):
		return false
	# The contribution starts again from 0 at the new grade (the user, live 2026-10-29).
	set_town(session, town, { "grade": grade + 1, "contribution": 0 })
	session.send_to_client(UserEffectPackets.citizenship_effect(UserEffectPackets.CITIZENSHIP_GRADE_UP, town, 0))
	if grade + 1 == Citizenship.MAX_GRADE and server.world != null:
		var line: Dictionary = ChatPackets.notice_line(
			HONOR_ANNOUNCEMENT % [character.stats.character_name, Citizenship.TOWN_NAMES[town]]
		)
		for other: ClientSession in server.get_world_sessions():
			other.send_to_client(line)
	return true


## Gives up [param town]'s citizenship (it stays banked, inactive).
static func renounce(session: ClientSession) -> void:
	var town: int = get_active_town(session.character)
	if town != 0:
		set_town(session, town, { "state": Citizenship.INACTIVE })
