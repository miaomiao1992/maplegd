## The server's slash commands ([constant Packet.COMMAND]; the client runs /help, /find and /trade itself). GM
## commands need [method ServerDevTools.is_admin]; a non-GM's unknown or GM command is swallowed (as CW's), a GM's
## unknown one gets a hint. Replies are system lines in the chat log.
class_name ServerCommands
extends RefCounted

## Every command for /help: [name, usage, what it does, GM only].
const COMMANDS: Array[Array] = [
	["help", "/help", "Lists the commands.", false],
	["find", "/find <name>", "Finds an online player's map and channel.", false],
	["trade", "/trade <name>", "Offers a trade to a player on your map.", false],
	["uptime", "/uptime", "Shows how long the server has been up.", true],
	["online", "/online", "Lists the online players of the world.", true],
	["mesos", "/mesos <name> <amount>", "Gives mesos (negative takes them).", true],
	["mp", "/mp <name> <amount>", "Gives Maple Points.", true],
	["citizenship", "/citizenship <name> <amount>", "Gives citizenship contribution points.", true],
	["toggleexp", "/toggleexp", "Turns all your EXP gain off or on.", true],
	["buffme", "/buffme", "Gives you the party buffs and the GM's Blessings.", true],
	["goto", "/goto [place]", "Teleports to a place (no place: a list to pick from).", true],
	["killall", "/killall", "Kills every mob on the map (the kills are yours).", true],
	["loot", "/loot", "Picks up every drop on the map.", true],
	["cleardrops", "/cleardrops", "Makes every drop on the map expire.", true],
	["heal", "/heal", "Fully recovers your HP and MP.", true],
	["notice", "/notice <text>", "Shows a scrolling notice to everyone (no text clears it).", true],
	["getacc", "/getacc <name>", "Shows a player's account name.", true],
	["saveall", "/saveall", "Saves every online character and account.", true],
	["shutdown", "/shutdown", "Saves everything, closes every client and stops the server.", true],
	["forceshutdown", "/forceshutdown", "Stops the server at once, saving nothing.", true],
	["setgm", "/setgm <account>", "Makes an account a GM.", true],
	["addchannels", "/addchannels <count>", "Adds channels to this world.", true],
]
## The commands the client runs itself (Field._run_command, WhisperClient): listed for /help only.
const CLIENT_COMMANDS: Array[String] = ["help", "find", "trade"]
## /goto's places: name → [map id, shown name].
const PLACES: Dictionary = {
	"amherst": [1010, "Amherst"],
	"southperry": [60, "Southperry"],
	"hene": [10001000, "Henesys"],
	"ellinia": [10002000, "Ellinia"],
	"kerning": [10003000, "Kerning City"],
	"perion": [10004000, "Perion"],
	"lith": [10000000, "Lith Harbor"],
	"sleepywood": [10005000, "Sleepywood"],
	"florina": [10007000, "Florina Beach"],
	"excavation": [10004133, "Excavation Site"],
	"fm": [80002000, "Free Market"],
	"mano": [10000013, "Thicket Around the Beach III (Mano)"],
	"mushmom": [10001005, "Someone Else's House (Mushmom)"],
	"stumpy": [10004057, "Parched Land (Stumpy)"],
	"shade": [10003112, "Cabin of the Forsaken (Shade)"],
	"zmushmom": [10005078, "The Grave of Mushmom (Zombie Mushmom)"],
	"jrbalrog": [10005105, "The Cursed Sanctuary (Jr. Balrog)"],
}
## The place names the user's list spelled differently.
const PLACE_ALIASES: Dictionary = {
	"henesys": "hene",
	"flornia": "florina",
	"kerningcity": "kerning",
	"lithharbor": "lith",
}
## /buffme: [skill id, level 0 = its highest] for the party buffs, then the GM's Blessing items (Wind: speed and
## jump; the Keen Eye, which 5121001 calls the Blessing of Precision: critical rate; field.md Weather 1a).
const BUFF_SKILLS: Array[Array] = [[4101001, 0], [2301003, 0], [1101004, 0], [1301004, 0], [2101000, 0]]
const BUFF_ITEMS: Array[int] = [2023000, 2023001]
## The NPC /goto's list speaks as (the Maple Administrator).
const GOTO_NPC: int = 9010000
const MAX_CHANNELS: int = 40
const UNKNOWN: String = "Unknown command. Type /help for the list."

## Stops the process (set by the dedicated server; the in-process server's clients quit on SHUTDOWN themselves).
static var on_shutdown: Callable = Callable()


## Runs [param line] ("/name args…") from [param session].
static func run(server: GameServer, session: ClientSession, line: String) -> void:
	if session.character == null:
		return
	var words: PackedStringArray = line.strip_edges().split(" ", false)
	if words.is_empty() or not words[0].begins_with("/"):
		return
	var command: String = words[0].substr(1).to_lower()
	var gm: bool = ServerDevTools.is_admin(session)
	var entry: Array = _find(command)
	# The client runs these itself; one that reaches the server anyway is ignored.
	if command in CLIENT_COMMANDS:
		return
	if entry.is_empty() or (bool(entry[3]) and not gm):
		if gm:
			_reply(session, UNKNOWN)
		return
	var args: PackedStringArray = words.slice(1)
	var rest: String = line.strip_edges().substr(words[0].length()).strip_edges()
	match command:
		"uptime":
			_reply(session, "Server uptime: %s." % _duration(Time.get_ticks_msec() - _world(server).started_ms))
		"online":
			_online(server, session)
		"mesos", "mp", "citizenship":
			_give(server, session, command, args)
		"toggleexp":
			session.character.dev.no_exp = not session.character.dev.no_exp
			_reply(session, "EXP gain is now %s." % ("off" if session.character.dev.no_exp else "on"))
		"buffme":
			_buff(server, session)
		"goto":
			_goto(server, session, rest)
		"killall":
			_kill_all(session)
		"loot":
			_loot(session)
		"cleardrops":
			_clear_drops(server, session)
		"heal":
			_heal(session)
		"notice":
			_notice(server, rest)
		"getacc":
			_get_account(server, session, rest)
		"saveall":
			_reply(session, "Saved %d characters." % save_all(server))
		"shutdown":
			_shutdown(server, true)
		"forceshutdown":
			_shutdown(server, false)
		"setgm":
			_set_gm(server, session, rest)
		"addchannels":
			_add_channels(server, session, args)
		_:
			_reply(session, UNKNOWN)


static func _find(command: String) -> Array:
	for entry: Array in COMMANDS:
		if entry[0] == command:
			return entry
	return []


static func _reply(session: ClientSession, text: String) -> void:
	session.send_to_client(Packet.chat_line(text, ChatType.SYSTEM))


static func _world(server: GameServer) -> WorldServer:
	return server.world


static func _duration(ms: int) -> String:
	@warning_ignore("integer_division")
	var seconds: int = ms / 1000
	@warning_ignore("integer_division")
	return "%dd %dh %dm %ds" % [seconds / 86400, seconds / 3600 % 24, seconds / 60 % 60, seconds % 60]


static func _target(server: GameServer, session: ClientSession, target_name: String) -> ClientSession:
	var world: WorldServer = _world(server)
	var target: ClientSession = world.find_session_by_name(target_name) if world != null else null
	if target == null:
		_reply(session, "%s isn't online." % target_name)
	return target


static func _online(server: GameServer, session: ClientSession) -> void:
	var world: WorldServer = _world(server)
	if world == null:
		return
	var count: int = 0
	for channel: GameServer in world.channels:
		var names: PackedStringArray = []
		for other: ClientSession in channel.sessions:
			if other.character != null:
				names.append(other.character.stats.character_name)
		count += names.size()
		if not names.is_empty():
			_reply(session, "%s: %s" % [world.get_channel_name(channel.channel_id), ", ".join(names)])
	_reply(session, "%d online in %s." % [count, world.world_name])


## /mesos, /mp, /citizenship <name> <amount>.
static func _give(server: GameServer, session: ClientSession, command: String, args: PackedStringArray) -> void:
	if args.size() < 2 or not args[1].is_valid_int():
		_reply(session, "Usage: %s" % _find(command)[1])
		return
	var target: ClientSession = _target(server, session, args[0])
	if target == null:
		return
	var amount: int = int(args[1])
	var target_name: String = target.character.stats.character_name
	match command:
		"mesos":
			var stats: CharacterStats = target.character.stats
			stats.meso = clampi(stats.meso + amount, 0, 2147483647)
			target.send_to_client(Packet.stat_changed(target.character.get_stat_values(["meso"])))
			_reply(session, "%s now has %d mesos." % [target_name, stats.meso])
		"mp":
			var points: int = maxi(ServerCashShop.get_points(target) + amount, 0)
			target.account_data[ServerCashShop.POINTS_KEY] = points
			ServerCashShop._save_account(server, target)
			ServerCashShop.send_balance(target)
			_reply(session, "%s now has %d Maple Points." % [target_name, points])
		"citizenship":
			if ServerCitizenship.get_active_town(target.character) == 0:
				_reply(session, "%s isn't a citizen of any town." % target_name)
				return
			ServerCitizenship.add_contribution(target, amount)
			_reply(session, "Gave %s %d citizenship points." % [target_name, amount])


static func _buff(server: GameServer, session: ClientSession) -> void:
	for entry: Array in BUFF_SKILLS:
		var skill: SkillData = Assets.skill(int(entry[0]))
		if skill != null:
			ServerBuffs._set_skill_stats(
				server,
				session,
				skill,
				(skill.get_max_level()
					if int(entry[1]) == 0
					else int(entry[1])),
			)
	for item_id: int in BUFF_ITEMS:
		var item: ItemData = Assets.item(item_id)
		if item != null:
			ServerBuffs.use_item(server, session, item)
	_reply(session, "Buffed.")


## /goto <place>, or a list from the Maple Administrator to pick from.
static func _goto(server: GameServer, session: ClientSession, place: String) -> void:
	var key: String = place.to_lower().replace(" ", "")
	key = PLACE_ALIASES.get(key, key)
	if PLACES.has(key):
		server.set_field(session, int(PLACES[key][0]))
		return
	if not place.is_empty():
		_reply(session, "Unknown place \"%s\". /goto alone lists them." % place)
		return
	ServerNpcs.run_script(server, session, GotoScript.new(), GOTO_NPC)


## /killall: every living mob on the map dies as if the GM killed it (its EXP and drops are the GM's).
static func _kill_all(session: ClientSession) -> void:
	var field: ServerField = session.field
	if field == null:
		return
	var killed: int = 0
	for mob: ServerMob in field.mobs.values().duplicate():
		if mob.hp <= 0:
			continue
		mob.damage_by[session.character.id] = int(mob.damage_by.get(session.character.id, 0)) + mob.hp
		mob.hp = 0
		field._kill(mob, session, 0)
		killed += 1
	_reply(session, "Killed %d mobs." % killed)


static func _loot(session: ClientSession) -> void:
	var field: ServerField = session.field
	if field == null:
		return
	var count: int = field.drops.size()
	for drop: ServerDrop in field.drops.values().duplicate():
		field.pick_up_for(session, drop, false)
	_reply(session, "Picked up %d drops (those that fit)." % (count - field.drops.size()))


## /cleardrops: every drop expires now and fades out as an expired drop does.
static func _clear_drops(server: GameServer, session: ClientSession) -> void:
	var field: ServerField = session.field
	if field == null:
		return
	for drop: ServerDrop in field.drops.values():
		drop.expire_ms = server.now_ms
	_reply(session, "Cleared %d drops." % field.drops.size())


static func _heal(session: ClientSession) -> void:
	var character: ServerCharacter = session.character
	character.stats.hp = character.get_max_hp()
	character.stats.mp = character.get_max_mp()
	session.send_to_client(Packet.stat_changed(character.get_stat_values(["hp", "mp"])))


## /notice <text>: the scrolling notice for everyone in the world (kept for those who log in later); no text
## clears it.
static func _notice(server: GameServer, text: String) -> void:
	var world: WorldServer = _world(server)
	if world == null:
		return
	world.ticker = text
	for other: ClientSession in world.get_all_sessions():
		other.send_to_client(Packet.notice_ticker(text))


static func _get_account(server: GameServer, session: ClientSession, target_name: String) -> void:
	var world: WorldServer = _world(server)
	var online: ClientSession = world.find_session_by_name(target_name) if world != null else null
	if online != null:
		_reply(
			session,
			"%s: account %s."
			% [
				online.character.stats.character_name,
				online.account_name if not online.account_name.is_empty() else "(none: a direct join)",
			],
		)
		return
	var record: Dictionary = server.store.find_character(target_name) if server.store != null else { }
	if record.is_empty():
		_reply(session, "No character named %s." % target_name)
		return
	var account: Dictionary = server.store.get_account(int(record["account_id"]))
	_reply(session, "%s (offline): account %s." % [record["name"], account.get("name", "?")])


## Saves every online character and account of the world. Returns how many characters it saved.
static func save_all(server: GameServer) -> int:
	var world: WorldServer = _world(server)
	var saved: int = 0
	for channel: GameServer in world.channels if world != null else [server]:
		for other: ClientSession in channel.sessions:
			if other.character == null:
				continue
			channel.save_character(other)
			if other.account_id > 0 and channel.store != null:
				channel.store.save_account(other.account_id, other.account_data)
			saved += 1
	return saved


## /shutdown (saving first) and /forceshutdown: every client is told to quit, then the process stops.
static func _shutdown(server: GameServer, save: bool) -> void:
	if save:
		save_all(server)
	var world: WorldServer = _world(server)
	for other: ClientSession in world.get_all_sessions() if world != null else server.sessions:
		other.send_to_client(Packet.shutdown())
	if on_shutdown.is_valid():
		on_shutdown.call(save)


static func _set_gm(server: GameServer, session: ClientSession, account_name: String) -> void:
	var store: CharacterStore = server.store
	var account: Dictionary = store.find_account(account_name) if store != null and not account_name.is_empty() else { }
	if account.is_empty():
		_reply(session, "No account named %s." % account_name)
		return
	store.set_account_gm(int(account["id"]), true)
	# Online now: its sessions get the flag (and the dev tools) at once.
	var world: WorldServer = _world(server)
	for other: ClientSession in world.get_all_sessions() if world != null else server.sessions:
		if other.account_id == int(account["id"]):
			other.account_data["gm"] = true
			ServerDevTools.send_state(other)
	_reply(session, "%s is now a GM." % account["name"])


static func _add_channels(server: GameServer, session: ClientSession, args: PackedStringArray) -> void:
	var world: WorldServer = _world(server)
	if world == null or args.is_empty() or not args[0].is_valid_int() or int(args[0]) < 1:
		_reply(session, "Usage: /addchannels <count>")
		return
	var count: int = mini(int(args[0]), MAX_CHANNELS - world.channels.size())
	if count <= 0:
		_reply(session, "The world already has %d channels (the most)." % world.channels.size())
		return
	_reply(session, "The world has %d channels now." % world.add_channels(count))


## /goto's list: the Maple Administrator offers every place; picking one teleports there.
class GotoScript:
	extends NpcScript

	func talk() -> void:
		var text: String = "Where would you like to go?\r\n#b"
		var keys: Array = ServerCommands.PLACES.keys()
		for index: int in keys.size():
			text += "#L%d# %s#l\r\n" % [index, ServerCommands.PLACES[keys[index]][1]]
		var picked: int = await ask_menu(text)
		if picked >= 0 and picked < keys.size():
			warp(int(ServerCommands.PLACES[keys[picked]][0]))
