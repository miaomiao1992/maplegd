## The server's half of talking to NPCs (decomp/spec/npcs.md "Talking", "Script dialogs"): a talk request starts
## the NPC's script ([NpcScript], res://server/scripts/npc/<id>.gd) when the map places that NPC within reach, the
## character is alive and no conversation, shop or storage is open; dialog replies go to the running script. An
## NPC without a script opens its shop ([ServerShops]) or storage ([ServerStorage]), or answers nothing.
class_name ServerNpcs
extends RefCounted

const SCRIPT_PATH: String = "res://server/scripts/npc/%07d.gd"
## The click talk range (√(1166² + 966²)); the NPC Chat key's 200 px is the client's.
const TALK_RANGE: int = 1514


## A talk request: NPC template [code]npc_id[/code], the character at [code]x, y[/code].
static func talk(server: GameServer, session: ClientSession, message: Dictionary) -> void:
	var character: ServerCharacter = session.character
	var npc_id: int = int(message["npc_id"])
	if (
		character.conversation != null or character.shop_npc != 0
		or character.storage_npc != 0 or character.stats.hp <= 0 or session.field == null
	):
		return
	var at := Vector2(int(message["x"]), int(message["y"]))
	if not _is_placed_near(session.field, npc_id, at):
		return
	var path: String = SCRIPT_PATH % npc_id
	if not ResourceLoader.exists(path):
		# NPCs without a script may run a shop or keep storage.
		if ServerShops.has_shop(npc_id):
			ServerShops.open(session, npc_id)
		elif ServerStorage.is_keeper(npc_id):
			ServerStorage.open(session, npc_id)
		return
	var script: NpcScript = (load(path) as GDScript).new() as NpcScript
	if script == null:
		return
	script.npc_id = npc_id
	script.session = session
	script.server = server
	character.conversation = script
	run(character, script)


## Starts NPC [param npc_id]'s conversation with [param session] wherever the character stands, whatever map the NPC
## is on (the dev tools): its script, or its shop or storage; false when it has none of them or another conversation
## runs.
static func talk_anywhere(server: GameServer, session: ClientSession, npc_id: int) -> bool:
	var character: ServerCharacter = session.character
	if character.conversation != null or character.shop_npc != 0 or character.storage_npc != 0:
		return false
	var path: String = SCRIPT_PATH % npc_id
	if ResourceLoader.exists(path):
		var script: NpcScript = (load(path) as GDScript).new() as NpcScript
		if script == null:
			return false
		run_script(server, session, script, npc_id)
		return true
	if ServerShops.has_shop(npc_id):
		ServerShops.open(session, npc_id)
		return true
	if ServerStorage.is_keeper(npc_id):
		ServerStorage.open(session, npc_id)
		return true
	return false


## Runs [param script] as NPC [param npc_id]'s conversation with [param session] wherever the character stands (a
## window's button that opens an NPC's dialog: the housing expansions); nothing while another one runs.
static func run_script(server: GameServer, session: ClientSession, script: NpcScript, npc_id: int) -> void:
	if session.character.conversation != null:
		return
	script.npc_id = npc_id
	script.session = session
	script.server = server
	session.character.conversation = script
	run(session.character, script)


## Runs [param script] and lets the character talk again once it returns.
static func run(character: ServerCharacter, script: NpcScript) -> void:
	# The base talk() is empty; every NPC's own is a coroutine.
	@warning_ignore("redundant_await")
	await script.talk()
	if character.conversation == script:
		character.conversation = null


## A dialog reply: the answer to the running script's dialog (null when the player closed it).
static func reply(session: ClientSession, message: Dictionary) -> void:
	var script: NpcScript = session.character.conversation
	if script != null:
		script.receive_answer(int(message["type"]), message.get("answer"))


## Ends the character's conversation (a map change, a disconnect).
static func stop(session: ClientSession) -> void:
	var script: NpcScript = session.character.conversation
	session.character.conversation = null
	if script != null:
		script.stop()


static func _is_placed_near(field: ServerField, npc_id: int, at: Vector2) -> bool:
	for life: LifeData in field.data.life:
		if (
			life.type == LifeData.Type.NPC and life.template_id == npc_id and not life.hidden
			and int(at.distance_to(Vector2(life.x, life.cy))) < TALK_RANGE
		):
			return true
	# A house's storage / crafting furniture stands in for its NPC (housing.md 13).
	for placed: Dictionary in field.house_npcs:
		if (
			int(placed["npc_id"]) == npc_id
			and int(at.distance_to(Vector2(int(placed["x"]), int(placed["y"])))) < TALK_RANGE
		):
			return true
	return false
