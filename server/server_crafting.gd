## The server's half of crafting (ui-windows.md 84; cw-systems.md §26): a craft starts after the real checks (the
## recipe's profession learned at its level, standing near that profession's tool, the ingredients, the additive
## when checked, the mesos and the cooldown), each item finishes after the recipe's ProcessTimeMS (the client asks),
## takes its ingredients, fee and additive, gives the result and its crafting EXP, and the next one waits for the
## next finish until the count is done. Cancelling (or leaving the map) stops it. Crafted equipment has its base
## stats; with the catalyst (the additive) checked its stats vary like a dropped item's (the user, from live).
## Profession EXP fills toward the next level; at the cap of the character's level it stops at 100 % and the rest
## is lost; the level rises on the next EXP once the character level allows it (cw-systems.md §26, "observed").
class_name ServerCrafting
extends RefCounted

## Aliases of [Crafting] kept for the tests and files being edited elsewhere.
const START: int = Crafting.START
const CANCEL: int = Crafting.CANCEL
const FINISH: int = Crafting.FINISH
const SUCCESS: int = Crafting.SUCCESS
const UNKNOWN: int = Crafting.UNKNOWN
const TRY_AGAIN: int = Crafting.TRY_AGAIN
const MATERIALS: int = Crafting.MATERIALS
const BUSY: int = Crafting.BUSY
const SKILL_LEVEL: int = Crafting.SKILL_LEVEL
const MESOS: int = Crafting.MESOS
const NOT_NEAR: int = Crafting.NOT_NEAR

## Slack on the finish request against ProcessTimeMS (the client counts on its own clock).
const FINISH_SLACK_MS: int = 200


## A crafting request ([constant Packet.CRAFT]: "action", and for a start "profession", "key", "additive", "count"
## (−1 for all)).
static func handle(server: GameServer, session: ClientSession, message: Dictionary) -> void:
	match int(message.get("action", -1)):
		Crafting.START:
			_start(server, session, message)
		Crafting.FINISH:
			_finish(server, session)
		Crafting.CANCEL:
			stop(session)


## Ends any craft in progress (a cancel, a map change, leaving).
static func stop(session: ClientSession) -> void:
	session.crafting = { }


static func _start(server: GameServer, session: ClientSession, message: Dictionary) -> void:
	if session.crafting.has("key"):
		_reply(session, Crafting.START, Crafting.BUSY)
		return
	var recipe: Dictionary = Crafting.get_recipe(int(message.get("key", 0)))
	if recipe.is_empty() or int(recipe["profession"]) != int(message.get("profession", -1)):
		_reply(session, Crafting.START, Crafting.UNKNOWN)
		return
	var additive: bool = bool(message.get("additive", false)) and int(recipe["additive"]) != 0
	var code: int = _check(session, recipe, additive)
	if code != Crafting.SUCCESS:
		_reply(session, Crafting.START, code)
		return
	var most: int = Crafting.get_max_count(
		recipe,
		func(item_id: int) -> int:
			return session.character.inventory.count_item(item_id),
		session.character.stats.meso,
		additive,
	)
	var count: int = int(message.get("count", 1))
	count = most if count < 0 else clampi(count, 1, mini(most, Crafting.MAX_COUNT))
	var cooldowns: Dictionary = session.character.social.get_or_add("craft_cooldowns", { })
	var ready_at: int = int(cooldowns.get(str(recipe["key"]), 0))
	if int(GameServer.get_unix_time()) < ready_at:
		_reply(session, Crafting.START, Crafting.TRY_AGAIN)
		return
	session.crafting = { "key": int(recipe["key"]), "additive": additive, "left": count, "started_ms": server.now_ms }
	_reply(session, Crafting.START, Crafting.SUCCESS, { "key": int(recipe["key"]), "count": count })


## The checks of one craft of [param recipe]: skill, tool, ingredients, additive and mesos.
static func _check(session: ClientSession, recipe: Dictionary, additive: bool) -> int:
	var character: ServerCharacter = session.character
	if int(character.stats.skills.get(int(recipe["skill"]), 0)) < int(recipe["skill_level"]):
		return Crafting.SKILL_LEVEL
	if not _is_near_tool(session, int(recipe["profession"])):
		return Crafting.NOT_NEAR
	if Crafting.get_max_count(
		recipe,
		func(item_id: int) -> int:
			return character.inventory.count_item(item_id),
		character.stats.meso,
		additive,
	) < 1:
		return Crafting.MESOS if character.stats.meso < int(recipe["meso"]) else Crafting.MATERIALS
	return Crafting.SUCCESS


static func _is_near_tool(session: ClientSession, profession: int) -> bool:
	if session.field == null:
		return false
	var at := Vector2(session.character.x, session.character.y)
	for life: LifeData in session.field.data.life:
		if (
			life.type == LifeData.Type.NPC and life.template_id == Crafting.get_station(profession)
			and not life.hidden and Crafting.is_near(at, Vector2(life.x, life.cy))
		):
			return true
	# A house's crafting furniture (housing.md 13).
	for placed: Dictionary in session.field.house_npcs:
		if (
			int(placed["npc_id"]) == Crafting.get_station(profession)
			and Crafting.is_near(at, Vector2(int(placed["x"]), int(placed["y"])))
		):
			return true
	return false


static func _finish(server: GameServer, session: ClientSession) -> void:
	if not session.crafting.has("key"):
		_reply(session, Crafting.FINISH, Crafting.UNKNOWN)
		return
	var recipe: Dictionary = Crafting.get_recipe(int(session.crafting["key"]))
	if server.now_ms - int(session.crafting["started_ms"]) < int(recipe["process_ms"]) - FINISH_SLACK_MS:
		_reply(session, Crafting.FINISH, Crafting.TRY_AGAIN)
		stop(session)
		return
	var additive: bool = bool(session.crafting["additive"])
	var code: int = _check(session, recipe, additive)
	if code != Crafting.SUCCESS:
		_reply(session, Crafting.FINISH, code)
		stop(session)
		return
	var character: ServerCharacter = session.character
	var result: ItemData = Assets.item(int(recipe["result"]))
	if result == null:
		_reply(session, Crafting.FINISH, Crafting.UNKNOWN)
		stop(session)
		return
	var stats: Dictionary = (
		EquipSlots.make_stats(result.info, server.random if additive else null)
		if EquipSlots.get_slot(result.id) != 0
		else { }
	)
	var added: Dictionary = character.inventory.add(
		result.id,
		int(recipe["result_count"]),
		result.get_slot_max(),
		stats,
	)
	if added.is_empty():
		_reply(session, Crafting.FINISH, Crafting.INVENTORY)
		stop(session)
		return
	session.send_to_client(Packet.inventory_operation(ItemData.get_tab(result.id), added))
	var taken: Array = (recipe["ingredients"] as Array).duplicate()
	if additive:
		taken.append([int(recipe["additive"]), int(recipe["additive_count"])])
	for pair: Array in taken:
		var changed: Dictionary = character.inventory.take_item(int(pair[0]), int(pair[1]))
		session.send_to_client(Packet.inventory_operation(ItemData.get_tab(int(pair[0])), changed))
	if int(recipe["meso"]) > 0:
		character.stats.meso -= int(recipe["meso"])
		session.send_to_client(Packet.stat_changed(character.get_stat_values(["meso"])))
	if int(recipe["cooldown_sec"]) > 0:
		var cooldowns: Dictionary = character.social.get_or_add("craft_cooldowns", { })
		cooldowns[str(recipe["key"])] = int(GameServer.get_unix_time()) + int(recipe["cooldown_sec"])
	add_exp(session, int(recipe["profession"]), int(recipe["exp"]))
	var left: int = int(session.crafting["left"]) - 1
	_reply(
		session,
		Crafting.FINISH,
		Crafting.SUCCESS,
		{
			"key": int(recipe["key"]),
			"item_id": result.id,
			"item_count": int(recipe["result_count"]),
			"exp": int(recipe["exp"]),
			"left": left,
		},
	)
	if left <= 0 or int(recipe["cooldown_sec"]) > 0:
		stop(session)
	else:
		session.crafting["left"] = left
		session.crafting["started_ms"] = server.now_ms


## Adds [param amount] crafting EXP to [param profession] (learning it at level 1 when new, as the masters' first
## quests do): the level rises when the EXP reaches the next level's and the character level allows it, else the
## EXP stops at the next level's amount. Sends the new level and EXP.
static func add_exp(session: ClientSession, profession: int, amount: int) -> void:
	var stats: CharacterStats = session.character.stats
	var skill_id: int = Crafting.get_skill(profession)
	# The profession's kit adds its bonus (n %, rounded down; the rounding is assumed).
	var kit: int = TemporaryStats.PROFESSION_KIT_STATS[profession]
	if stats.temporary.has_stat(kit):
		@warning_ignore("integer_division")
		amount += amount * stats.temporary.get_n(kit) / 100
	var level: int = maxi(int(stats.skills.get(skill_id, 0)), 1)
	var points: int = int(stats.profession_exp.get(skill_id, 0)) + maxi(amount, 0)
	var leveled: bool = false
	while (
		level < Crafting.MAX_LEVEL and points >= Crafting.get_exp_needed(level)
		and stats.level >= Crafting.get_required_level(level + 1)
	):
		points -= Crafting.get_exp_needed(level)
		level += 1
		leveled = true
	points = mini(points, Crafting.get_exp_needed(level))
	var learned: bool = not stats.skills.has(skill_id)
	stats.skills[skill_id] = level
	stats.profession_exp[skill_id] = points
	if learned or leveled:
		session.send_to_client(Packet.skill_changed({ skill_id: level }))
	session.send_to_client(Packet.profession(skill_id, level, points, leveled))


static func _reply(session: ClientSession, action: int, code: int, extra: Dictionary = { }) -> void:
	session.send_to_client(Packet.craft_result(action, code, extra))
