## One map on the server: its mobs, their spawn points and respawning, who controls them, the drops on the
## ground, and the clients in it. What it sends follows Classic World's packets
## (decomp/notes/mob-lifecycle-cw.md); the rules a server alone decides (respawning, EXP sharing, drop
## placement, expiry) follow the fan-documented models in docs/roadmap/cw-systems.md or Cosmic, as noted.
class_name ServerField
extends RefCounted

## Auto screenshot delays: live Maple_A_ shots of the 2026-10-21 patch show LevelUp frame 14 (1680–1800 ms in) and
## JobChanged frame 10 (1000–1100 ms in), so the middle of each (M: CW's own values aren't known).
const LEVEL_UP_SHOT_MS: int = 1740
const JOB_CHANGED_SHOT_MS: int = 1050
## Spawn points refill on a global check this often (cw-systems.md §18, a fan model).
const WAVE_MS: int = 7560
## An ordinary spawn point refills on the first check this long after its mob died (timed points use their
## "mobTime" instead).
const POINT_COOLDOWN_MS: int = 5000
## The map's mob capacity (cw-systems.md §18 "Capacity", MeowDB's spawn model): the span of its floors and slopes
## (footholds, walls left out) as width − [constant CAPACITY_WIDTH_CUT] (at least [constant CAPACITY_MIN_WIDTH]) by
## height + [constant CAPACITY_HEIGHT_ADD] − [constant CAPACITY_HEIGHT_CUT] (at least [constant CAPACITY_MIN_HEIGHT]),
## times the map's "mobRate", over [constant CAPACITY_AREA_PER_MOB], rounded down and held to 1..
## [constant CAPACITY_MAX]. The six maps the model lists come out exact with this span.
const CAPACITY_WIDTH_CUT: int = 40
const CAPACITY_MIN_WIDTH: int = 800
const CAPACITY_HEIGHT_ADD: int = 330
const CAPACITY_HEIGHT_CUT: int = 450
const CAPACITY_MIN_HEIGHT: int = 600
const CAPACITY_AREA_PER_MOB: float = 128000.0
const CAPACITY_MAX: int = 40
## Up to this many characters share one character's capacity; each one past it adds this much, the sum rounded down.
const CAPACITY_SHARED_PLAYERS: int = 5
const CAPACITY_PER_EXTRA_PLAYER: float = 0.75
## An ordinary spawn point waits while a mob stands this close to it (px).
const POINT_CLEARANCE: float = 100.0
## Drops disappear this long after they land (Cosmic's 3 minutes; CW's isn't published).
const DROP_EXPIRE_MS: int = 180000
## Drops of one kill land this far apart, alternating right and left of the mob (Cosmic dropFromMonster).
const DROP_SPACING: int = 25
## Reactor drops (Cosmic ReactorActionManager.dropItems): 25 px apart from x − 12 per drop, 200 ms after each other.
const REACTOR_DROP_SPACING: int = 25
const REACTOR_DROP_SPACING_HALF: int = 12
const REACTOR_DROP_GAP_MS: int = 200
## An item reactor takes a drop this long after the drop may be picked up: the client's drop arc
## ([constant DropView.ARC_MS]), so the item is seen landing first (assumed (M); live CW's delay isn't in the client,
## v83 servers wait about 5 s; field.md "Reactors" 7a).
const ITEM_REACTOR_DELAY_MS: int = 1000
## The hit delay an item reactor's or a script's state change carries (assumed (M): none; field.md "Reactors" 7a).
const SCRIPT_HIT_DELAY_MS: int = 0
## A friendly mob takes a mob's hit at most this often (mobs.md 16f: the client reports one per 1500 ms; the server
## allows a little network jitter).
const MOB_HIT_INTERVAL_MS: int = 1400
## How far apart a touching mob and character may be for a reflect to count (assumed: a generous body reach).
const REFLECT_REACH := Vector2i(200, 150)
## Mobs regain their "hpRecovery" / "mpRecovery" this often (Cosmic-style model; CW's cadence is unknown).
const REGEN_INTERVAL_MS: int = 10000
## Party EXP (osmsdataexplorer.com "EXP"): a member counts when active within this long; the level and damage parts
## of the pool; the bonus per extra eligible member (capped) and per extra member who damaged the mob.
const PARTY_ACTIVE_MS: int = 10000
const LEVEL_PART: float = 0.8
const DAMAGE_PART: float = 0.2
const PARTY_BONUS_PER_MEMBER: float = 0.1
const PARTY_BONUS_CAP: float = 0.3
const PARTY_BONUS_PER_ATTACKER: float = 0.05
## A pickup request is refused from farther than this (the client's box is ±25 × −50..+10).
const PICKUP_REACH: int = 100
## Chat lines are cut to the client's limit (decomp/spec/ui.md 44; admins' 256 isn't used, there are none yet).
const CHAT_MAX_LENGTH: int = 70
## Mesos dropped at once (decomp/spec/items.md 10; v83 allowed 50,000).
const MESO_DROP_MIN: int = 10
const MESO_DROP_MAX: int = 10000
## Contribution's pick-up priority lasts this long from the drop's fall (the Pick-Up Rights tooltip: "After 1
## minute, any party member can loot."; social.md "Party" 8).
const LOOT_PRIORITY_MS: int = 60000
## A character counts as in combat this long after its last attack, hit taken or skill use (assumed: the client's
## battle lock time; CW's server rule for the Pick-Up Rights refusal isn't known).
const COMBAT_MS: int = 5000
## A mob's meso roll, in percent of its base ([method get_meso_drop]).
const MESO_ROLL_MIN: int = 90
const MESO_ROLL_MAX: int = 110
## Stars (item id / 10000) drop as a whole stack.
const RECHARGEABLE_PREFIX: int = 207


## A mob spawn point of the map (its "life" entry).
class SpawnPoint:
	var life: LifeData
	## The mob alive there (its object id), or 0.
	var mob_id: int = 0
	## When the point may refill.
	var ready_ms: int = 0
	## A once-only point has spawned its mob.
	var spent: bool = false
	## The HP a timed point's mob had when its field unloaded (0: full); its next spawn takes it.
	var kept_hp: int = 0


	## A timed point ("mobTime" > 0) ignores the capacity and refills after its own delay.
	func is_timed() -> bool:
		return life.respawn_time > 0


	## A once-only point ("mobTime" −1, e.g. King Slime's) spawns one mob, outside the capacity, and never refills.
	func is_once() -> bool:
		return life.respawn_time < 0


## The assumed ship schedule (see [method is_ship_docked]).
const SHIP_CYCLE_MINUTES: int = 15
const SHIP_DOCKED_MINUTES: int = 10

var map_id: int = 0
var data: MapData
## How far past the map's bottom (MBR.bottom) a reported position counts as a fall out of the map, and how often the
## rescue may repeat (field.md "Portals and map transfer" 12; the clone's choices).
const FALL_MARGIN: int = 200
const FALL_RESEND_MS: int = 1000
## When each session's last fall rescue went out.
var _fall_sent_ms: Dictionary[ClientSession, int] = { }
var space: PhysicalSpace
## The admin whose mob vacuum holds this map's mobs, or null.
var vacuum_session: ClientSession
var points: Array[SpawnPoint] = []
## The mobs the ordinary spawn points keep alive with one character in the map ([method get_base_capacity]).
var base_capacity: int = 0
var mobs: Dictionary[int, ServerMob] = { }
var drops: Dictionary[int, ServerDrop] = { }
var sessions: Array[ClientSession] = []
## Each character's level and job as last relayed to the others: session → [level, job].
var _relayed_growth: Dictionary[ClientSession, Array] = { }

## Whether the map's ship is docked (none: always false), and its schedule.
var ship_docked: bool = false
## The map's reactors by object id: {"object_id", "template", "x", "y", "flipped", "time", "state",
## "alive", "respawn_ms", "entered_ms", "next_hit_ms"}.
var reactors: Dictionary[int, Dictionary] = { }
## When each friendly mob last took a mob's hit, by its object id.
var _mob_hit_ms: Dictionary[int, int] = { }
## In a house instance ([ServerHousing]): its owner key (0 elsewhere), the NPCs its functional furniture places
## ({"npc_id", "x", "y", "serial"}) and the seat / toggle state by furniture serial.
var house_owner: int = 0
var house_npcs: Array[Dictionary] = []
var furniture_state: Dictionary = { }
## The characters decorating this house now (their "Editing Home..." balloon shows to whoever enters).
var house_editors: Dictionary[int, bool] = { }
## The running item weather: {"item_id", "name", "text", "started_ms", "end_ms"}; empty for none.
var weather: Dictionary = { }
var _server: GameServer
var _next_object_id: int = 1
var _next_wave_ms: int = 0


func _init(server: GameServer, id: int) -> void:
	_server = server
	map_id = id
	data = Assets.map(id)
	space = PhysicalSpace.new(data, Assets.physics_constants())
	for life: LifeData in data.life:
		if life.type == LifeData.Type.MOB and not life.hidden:
			var point := SpawnPoint.new()
			point.life = life
			points.append(point)
	base_capacity = get_base_capacity(data)
	# A timed point (a boss) keeps its respawn time, or its living mob's HP, while the field is unloaded (assumed: a
	# server keeps its maps running).
	var kept: Dictionary = server.spawn_timers.get(id, { })
	for index: int in kept:
		if index < points.size() and points[index].is_timed():
			var saved: Dictionary = kept[index]
			points[index].ready_ms = int(saved.get("ready_ms", 0))
			points[index].kept_hp = int(saved.get("hp", 0))
	for placed: Dictionary in data.reactors:
		var template: ReactorTemplate = ReactorTemplate.load_template(int(placed["id"]))
		if template == null:
			continue
		var reactor: Dictionary = {
			"object_id": _next_object_id,
			"template": template,
			"x": int(placed["x"]),
			"y": int(placed["y"]),
			"flipped": bool(placed["flipped"]),
			"time": int(placed["time"]),
			"state": 0,
			"alive": true,
			"respawn_ms": 0,
			"entered_ms": 0,
			"next_hit_ms": 0,
		}
		reactors[_next_object_id] = reactor
		_next_object_id += 1


## The timed points' state the server keeps when the field unloads (point index → {"ready_ms"} while waiting for
## their mob, {"hp"} while it lives), so a boss neither comes back early nor heals by being left alone.
func get_spawn_timers() -> Dictionary:
	var timers: Dictionary = { }
	for index: int in points.size():
		var point: SpawnPoint = points[index]
		if not point.is_timed():
			continue
		if point.mob_id == 0 and _server.now_ms - point.ready_ms < 0:
			timers[index] = { "ready_ms": point.ready_ms }
		elif mobs.has(point.mob_id):
			timers[index] = { "hp": mobs[point.mob_id].hp }
	return timers


## Whether the map has a portal named [param portal_name].
func has_portal(portal_name: String) -> bool:
	return data.portals.any(
		func(portal: PortalData) -> bool:
			return portal.portal_name == portal_name,
	)


## Puts [param session]'s character in the field: it is told about the mobs and drops already there, and
## controls the mobs nobody controls. The first character fills the spawn points.
func add_session(session: ClientSession) -> void:
	# The others in the map are sent to the newcomer, and it to them (field.md "Other players entering and leaving").
	var info: Dictionary = session.character.get_user_info()
	for other: ClientSession in sessions:
		session.send_to_client(UserPackets.user_enter(other.character.get_user_info()))
		other.send_to_client(UserPackets.user_enter(info))
	sessions.append(session)
	session.field = self
	_relayed_growth[session] = [session.character.stats.level, session.character.stats.job]
	if _server.world != null:
		_server.world.parties.on_field_entered(session)
	_server.party_quests.on_field_entered(session)
	_server.mini_rooms.send_balloons(session)
	# A day or week may have turned since the last pick.
	ServerRecurringQuests.refresh(session, _server.random)
	_server.player_shops.send_balloons(session)
	if not weather.is_empty():
		@warning_ignore("integer_division")
		var seconds: int = maxi(0, int(weather["end_ms"]) - _server.now_ms) / 1000
		session.send_to_client(
			InventoryPackets.weather(int(weather["item_id"]), weather["name"], weather["text"], seconds)
		)
	for drop: ServerDrop in drops.values():
		session.send_to_client(_drop_packet(drop, DropPackets.ENTER_EXISTING, 0, 0, 0))
	for reactor: Dictionary in reactors.values():
		if reactor["alive"]:
			session.send_to_client(_reactor_enter_packet(reactor))
	for mob: ServerMob in mobs.values():
		session.send_to_client(_enter_packet(mob, MobPackets.APPEAR_NORMAL))
		# A friendly mob's gauge for a late joiner: a silent damage message with its HP (mobs.md 16g).
		if mob.data.is_friendly() and mob.hp < mob.max_hp:
			session.send_to_client(
				MobPackets.friendly_mob_damaged(mob.id, MobPackets.DAMAGE_SILENT, 0, mob.hp, mob.max_hp)
			)
		# Its running debuffs too: the enter packet carries none (BUF-06; audit P56-09).
		var current: Dictionary = _current_mob_stats(mob)
		if not current.is_empty():
			session.send_to_client(current)
		if mob.controller == null:
			_assign_controller(mob)
	# The first character's arrival fills the points at once: the map was running all along (P4-19).
	if sessions.size() == 1:
		_fill_points(_server.now_ms, MobPackets.APPEAR_NORMAL)
		_next_wave_ms = _server.now_ms + WAVE_MS


## Takes [param session]'s character out of the field; its mobs go to another character, if any.
func remove_session(session: ClientSession) -> void:
	_fall_sent_ms.erase(session)
	sessions.erase(session)
	if session.character != null:
		end_loot_priority_of(session.character.id)
	if vacuum_session == session:
		vacuum_session = null
	if house_owner != 0 and session.character != null:
		_server.get_housing().on_leave(self, session.character.id)
	_relayed_growth.erase(session)
	if session.field == self:
		session.field = null
	if session.character != null:
		broadcast_others(session, UserPackets.user_leave(session.character.id))
	for mob: ServerMob in mobs.values():
		if mob.controller == session:
			mob.controller = null
			mob.aggro = false
			_assign_controller(mob)


## Starts weather item [param item_id] with [param character_name]'s [param text] (replacing any running one) for
## [constant WeatherItems.DURATION_S].
func start_weather(item_id: int, character_name: String, text: String, now_ms: int) -> void:
	weather = {
		"item_id": item_id,
		"name": character_name,
		"text": text,
		"started_ms": now_ms,
		"end_ms": now_ms + WeatherItems.DURATION_S * 1000,
	}
	_broadcast(InventoryPackets.weather(item_id, character_name, text, WeatherItems.DURATION_S))


## Runs the field at [param now_ms]: the spawn check, due summons, mob regeneration and expired drops.
func tick(now_ms: int) -> void:
	if not weather.is_empty() and now_ms - int(weather["end_ms"]) >= 0:
		weather = { }
		_broadcast(InventoryPackets.weather(0))
	# An admin's respawn override: empty points and the spawn check wait at most that long, from now on.
	var override: int = get_respawn_override()
	if override >= 0:
		_next_wave_ms = mini(_next_wave_ms, now_ms + override)
		for point: SpawnPoint in points:
			if point.mob_id == 0:
				point.ready_ms = mini(point.ready_ms, now_ms + override)
	if not sessions.is_empty() and now_ms - _next_wave_ms >= 0:
		_fill_points(now_ms)
		_next_wave_ms = now_ms + override if override >= 0 else _next_wave_ms + WAVE_MS
	for mob: ServerMob in mobs.values():
		for skill: MobSkillData in mob.take_due_effects(now_ms):
			if skill.skill_id == MobSkillData.Kind.SUMMON:
				_summon(mob, skill)
			else:
				_use_mob_skill(mob, skill)
		mob.regenerate(now_ms, REGEN_INTERVAL_MS)
	_remove_timed_out(now_ms)
	_tick_dots(now_ms)
	_relay_growth()
	for mob: ServerMob in mobs.values():
		var removed: Dictionary = { }
		for entry: Array in mob.temporary.get_expired(now_ms, TemporaryStats.SERVER_EXPIRY_MARGIN_MS):
			if mob.temporary.reset_stat(int(entry[0]), int(entry[1])):
				removed.get_or_add(int(entry[0]), []).append(int(entry[1]))
		if not removed.is_empty():
			_broadcast(MobPackets.mob_stat_reset(mob.id, removed))
	if not data.ship.is_empty():
		var docked: bool = is_ship_docked()
		if docked != ship_docked:
			ship_docked = docked
			_broadcast(ShipPackets.ship_move(docked))
	for reactor: Dictionary in reactors.values():
		if not reactor["alive"] and int(reactor["respawn_ms"]) > 0 and now_ms >= int(reactor["respawn_ms"]):
			reactor["alive"] = true
			reactor["state"] = 0
			reactor["entered_ms"] = now_ms
			_broadcast(_reactor_enter_packet(reactor))
	for drop: ServerDrop in drops.values():
		if not drop.rights.priority_over and now_ms - drop.priority_end_ms >= 0:
			_end_loot_priority(drop)
		if now_ms - drop.expire_ms >= 0:
			drops.erase(drop.id)
			_broadcast(DropPackets.drop_leave_field(drop.id, DropPackets.LEAVE_EXPIRE))
		elif not drop.reactor_tested and now_ms - drop.ready_ms >= ITEM_REACTOR_DELAY_MS:
			drop.reactor_tested = true
			_feed_item_reactors(drop)


## An admin's mob vacuum ([ServerDevTools]): [param session] takes control of every mob on the map (and of new
## ones) and its client holds them at its cursor; null ends it (control stays where it is).
func set_vacuum(session: ClientSession) -> void:
	vacuum_session = session
	if session == null:
		return
	for mob: ServerMob in mobs.values():
		if mob.controller != session:
			if mob.controller != null:
				mob.controller.send_to_client(MobPackets.mob_change_controller(mob.id, MobPackets.CONTROL_RELEASE))
			mob.controller = session
			session.send_to_client(MobPackets.mob_change_controller(mob.id, MobPackets.CONTROL))


## The mob vacuum's cursor: every living mob on the map snaps to ([param x], [param y]) (kept within the map), on
## every client (a snap path element).
func vacuum_to(x: int, y: int) -> void:
	if space != null:
		x = clampi(x, space.left, space.right)
		y = clampi(y, space.top, space.bottom)
	for mob: ServerMob in mobs.values():
		mob.x = x
		mob.y = y
		mob.foothold_id = 0
		var snap: Array = [MovePath.KIND_SNAP, x, y, 0, 0, 0, 0, 0, MovePath.PLAYBACK_STEP_MS]
		_broadcast(MobPackets.mob_moved(mob.id, -1, [snap]))


## Spawns mob template [param template_id] at ([param x], [param y]) on [param foothold], from spawn point
## [param point] (-1 for none), appearing as [param appear_type] with [param option], and tells the field.
## Returns the mob, or null when the template isn't converted.
func spawn_mob(
	template_id: int,
	x: int,
	y: int,
	foothold: Foothold,
	facing_right: bool,
	point: int,
	appear_type: int = MobPackets.APPEAR_NORMAL,
	option: int = 0,
) -> ServerMob:
	var template: MobData = Assets.mob(template_id)
	if template == null:
		push_warning("Mob %d has not been converted." % template_id)
		return null
	var mob := ServerMob.new(_next_object_id, template)
	_next_object_id += 1
	mob.spawn_point = point
	mob.x = x
	mob.y = y
	mob.foothold_id = foothold.id if foothold != null else 0
	mob.facing_right = facing_right
	mob.appear_type = appear_type
	mob.appear_option = option
	var remove_after: int = int(template.get_info("removeAfter", 0))
	if remove_after > 0:
		mob.remove_at_ms = _server.now_ms + remove_after * 1000
	mobs[mob.id] = mob
	_broadcast(_enter_packet(mob, appear_type))
	_assign_controller(mob)
	return mob


## The channel's random generator (scroll rolls and other server draws).
func get_random() -> RandomNumberGenerator:
	return _server.random


## A controlled mob moved (CMob::SendMoveRequest): it is where the controller says, the move is relayed to the
## other clients (mobs.md 11), and the answer says whether it may attack, its MP and a skill to use.
func handle_mob_move(session: ClientSession, message: Dictionary) -> void:
	var mob: ServerMob = mobs.get(int(message.get("id", 0)))
	var sent: Variant = message.get("path", [])
	if mob == null or mob.controller != session or not sent is Array:
		return
	var path: Array = sent
	# Under an admin's mob vacuum the mobs are where its cursor snaps them, not where their AI walks.
	if vacuum_session == session:
		return
	mob.x = int(message.get("x", mob.x))
	mob.y = int(message.get("y", mob.y))
	mob.foothold_id = int(message.get("foothold_id", mob.foothold_id))
	var action: int = int(message.get("action", 0))
	var relayed: Dictionary = MobPackets.mob_moved(mob.id, action, path)
	for other: ClientSession in sessions:
		if other != session:
			other.send_to_client(relayed)
	var answer: Dictionary = mob.handle_move(
		action,
		int(message.get("skill_id", 0)),
		bool(message.get("wants_attack", false)),
		_server.now_ms,
	)
	var used: MobSkillData = answer.get("used")
	if used != null and TemporaryStats.DISEASES.has(used.skill_id):
		_spread_disease(mob, used)
	var skill: MobSkillData = answer["skill"]
	session.send_to_client(
		MobPackets.mob_ctrl_ack(
			mob.id,
			answer["attack_allowed"],
			answer["mp"],
			skill.skill_id if skill != null else 0,
			skill.level if skill != null else 0,
		)
	)


## Takes the ammunition a shot names ([Use-tab slot, item id, count]; the client never decrements it, combat.md
## "Attack packets") when that slot holds that item; nothing otherwise.
func _take_ammo(session: ClientSession, bullet: Array) -> void:
	# Soul Arrow shots use no ammo (buffs.md 6).
	if bullet.size() < 3 or session.character.stats.temporary.has_stat(TemporaryStats.SOUL_ARROW):
		return
	var slot: int = int(bullet[0])
	var slots: Dictionary = session.character.inventory.tabs.get(ItemData.Tab.USE, { })
	if not slots.has(slot) or int(slots[slot][0]) != int(bullet[1]):
		return
	# Claw Mastery's retrieve gives the stars back: none are taken.
	if ServerPassives.retrieves_stars(_server, session.character.stats, _get_weapon_type(session), int(bullet[1])):
		return
	# The emptied stack stays in its slot for a shop to recharge (items.md "Ammo" 4).
	GameServer.consume(session, ItemData.Tab.USE, slot, maxi(int(bullet[2]), 1), false, true)


## The weapon type [param session]'s character wears (0 with none).
func _get_weapon_type(session: ClientSession) -> int:
	var worn: Array = session.character.inventory.tabs.get(ItemData.Tab.EQUIP, { }).get(-EquipSlots.WEAPON, [])
	return WeaponAttack.get_weapon_type(int(worn[0])) if not worn.is_empty() else 0


## An attack by [param session]'s character: its skill's cost is spent, every mob it reaches is provoked and
## takes its damage lines at once (Cosmic's model); a killed mob leaves, and its EXP and drops are given out
## (the drops appear when the killing hit lands on the client).
func handle_attack(session: ClientSession, message: Dictionary) -> void:
	var character: ServerCharacter = session.character
	character.last_active_ms = _server.now_ms
	var skill_id: int = int(message.get("skill_id", 0))
	# Heal's cost comes with its skill-use request; its undead hits don't charge again (Phase 4 audit P4-03).
	if skill_id > 0 and skill_id != SkillData.HEAL:
		var skill: SkillData = Assets.skill(skill_id)
		var skill_level: int = int(message.get("skill_level", 0))
		# A Final Attack needs CTS 101 set to it, and its cast uses it up (skills.md 42-43).
		if skill != null and skill.is_final_attack():
			if character.stats.temporary.get_n(TemporaryStats.FINAL_ATTACK) != skill_id:
				return
			character.stats.temporary.reset_stat(TemporaryStats.FINAL_ATTACK, skill_id)
		# A skill with a cooltime (Rush's 2 s) is refused while it runs, else its cooldown starts (skills.md 11).
		var cooltime: int = skill.get_value(skill_level, "cooltimeMS") if skill != null else 0
		if cooltime > 0:
			if character.skill_cooldowns.has(skill_id):
				return
			character.skill_cooldowns[skill_id] = _server.now_ms + cooltime
			session.send_to_client(SkillPackets.skill_cooldown(skill_id, cooltime))
		if skill != null:
			character.spend(skill.get_value(skill_level, "hpCon"), skill.get_value(skill_level, "mpCon"))
			session.send_to_client(CharacterPackets.stat_changed(character.get_stat_values(["hp", "mp"])))
			# An item cost (Three Snails' shell; skills.md 8) comes out of the inventory.
			var item_id: int = skill.get_value(skill_level, "itemCon")
			if item_id > 0:
				var changed: Dictionary = character.inventory.take_item(
					item_id,
					skill.get_value(skill_level, "itemConNo", 1),
				)
				if not changed.is_empty():
					@warning_ignore("integer_division")
					session.send_to_client(InventoryPackets.inventory_operation(item_id / 1000000, changed))
	# The others see the attack as the attacker sent it, with its type (remote-players.md 20).
	broadcast_others(session, UserPackets.user_attack(character.id, message))
	var bullet: Variant = message.get("bullet", [])
	_take_ammo(session, bullet if bullet is Array else [])
	var used: SkillData = Assets.skill(skill_id) if skill_id > 0 else null
	var no_damage: bool = used != null and SkillData.CLEARED_DAMAGE_PROCESS in used.get_process_types()
	var magic: bool = int(message.get("op", 0)) == Packet.MAGIC_ATTACK
	var weapon_type: int = _get_weapon_type(session)
	var critical: bool = false
	var targets: Variant = message.get("targets", [])
	for entry: Variant in targets if targets is Array else []:
		if not entry is Dictionary:
			continue
		var target: Dictionary = entry
		var mob: ServerMob = mobs.get(int(target.get("id", 0)))
		# A friendly mob can't be a player's target (mobs.md 16d).
		if mob == null or mob.data.is_friendly():
			continue
		if mob.controller == session:
			mob.aggro = true
		var killed: bool = false
		var rushed: bool = used != null and used.is_rush()
		var last_delay: int = 0
		var dealt: int = 0
		var damages: Array = target.get("damage", [])
		var delays: Array = target.get("delays", [])
		for index: int in damages.size():
			last_delay = maxi(last_delay, int(delays[index]) if index < delays.size() else 0)
			dealt += maxi(int(damages[index]), 0)
			killed = mob.damage(int(damages[index]), character.id) or killed
		if true in target.get("critical", []):
			critical = true
		_on_hit_passives(session, mob, skill_id, dealt, magic)
		if killed:
			# The drops start where the attacker saw the mob (its path reaches the server only every flush), so a
			# lone drop lands straight below it (live, 2026-10-27).
			if target.has("x") and target.has("y"):
				mob.x = int(target["x"])
				mob.y = int(target["y"])
			kill(mob, session, last_delay)
			continue
		var landed: bool = damages.any(
			func(value: Variant) -> bool:
				return int(value) > 0,
		)
		if rushed and landed:
			_hand_rushed_mob(mob, session)
		# A skill without damage (marker 48: Slow, Threaten) debuffs every mob it reaches.
		if skill_id > 0 and (landed or no_damage):
			_debuff(mob, skill_id, int(message.get("skill_level", 0)), session)
		if landed and true in target.get("critical", []):
			# Amazon's Judgement slows what the bowman hits with a critical (skills.md 50; CW's skill text).
			for passive: int in MobDebuffs.ON_HIT_PASSIVES:
				if character.stats.get_skill_level(passive) > 0:
					_debuff(mob, passive, character.stats.get_skill_level(passive), session)
		# Axe Mastery's bleed on a weapon hit that left the mob alive.
		if landed and not magic:
			var bleed: Array = MobDebuffs.apply_bleed(mob, session, weapon_type, _server.now_ms, _server.random)
			if not bleed.is_empty():
				_broadcast(MobPackets.mob_stat_set(mob.id, { }, { }, { }, bleed))
		# A miss shows nothing until the attacker has landed a hit on the mob (live, 2026-10-30).
		if int(mob.damage_by.get(character.id, 0)) > 0 and not mob.data.is_boss():
			session.send_to_client(MobPackets.mob_hp_indicator(mob.id, mob.get_hp_percent()))
	# A critical line can trigger Critical Recovery (the flag is the client's).
	if critical:
		ServerPassives.on_critical(_server, session)
	_roll_final_attack(session, message, skill_id)


## The passives a hit of [param dealt] damage on [param mob] triggers (CW's skill text; skills.md 18): the HP
## absorb of Drain and of the two spear Final Attacks, and MP Eater on a [param magic] attack, its effect shown
## to the others too.
func _on_hit_passives(session: ClientSession, mob: ServerMob, skill_id: int, dealt: int, magic: bool) -> void:
	if dealt <= 0:
		return
	if ServerPassives.absorbs_hp(skill_id):
		var level: int = session.character.stats.get_skill_level(skill_id)
		ServerPassives.on_absorb(_server, session, skill_id, level, dealt, mob.max_hp)
	if magic and ServerPassives.on_magic_hit(_server, session, mob):
		for eater: int in ServerPassives.MP_EATERS:
			var level: int = session.character.stats.get_skill_level(eater)
			if level > 0:
				broadcast_others(
					session,
					RemoteEffectPackets.user_effect_remote(
						session.character.id,
						RemoteEffectPackets.SKILL_USE,
						{ "skill_id": eater, "skill_level": level },
					),
				)
				break


## The server's Final Attack proc (skills.md 40-41): after a melee or shot attack skill that reached a mob (never a
## basic attack), other than a Final Attack itself, a learned Final Attack fitting the worn weapon procs on its
## "prop" and CTS 101 is set to its id for its "time" (60 s) at once; a proc while it runs starts it again. The
## character then casts the skill by hand while it lasts, which uses it up (a live recording, 2026-10-23; no auto-cast).
## Assumed (M): one roll per attack, the first fitting skill in id order, only when a target was sent.
func _roll_final_attack(session: ClientSession, message: Dictionary, skill_id: int) -> void:
	if int(message.get("op", 0)) == Packet.MAGIC_ATTACK or (message.get("targets", []) as Array).is_empty():
		return
	var used: SkillData = Assets.skill(skill_id) if skill_id > 0 else null
	if used == null or used.is_final_attack():
		return
	var character: ServerCharacter = session.character
	var weapon_type: int = _get_weapon_type(session)
	var learned: Array = character.stats.skills.keys()
	learned.sort()
	for learned_id: int in learned:
		var skill: SkillData = Assets.skill(learned_id)
		var level: int = character.stats.get_skill_level(learned_id)
		if skill == null or level <= 0 or not skill.is_final_attack() or not skill.fits_weapon(weapon_type):
			continue
		if randi() % 100 >= skill.get_value(level, "prop"):
			return
		var duration: int = skill.get_value(level, "time") * 1000
		character.stats.temporary.set_stat(
			TemporaryStats.FINAL_ATTACK,
			learned_id,
			learned_id,
			_server.now_ms + duration,
		)
		session.send_to_client(
			SkillPackets.temporary_stat_set({ TemporaryStats.FINAL_ATTACK: [learned_id, learned_id, duration] }, { })
		)
		return


## An item move or drop (decomp/spec/items.md 7-9): within the tab the inventory swaps or merges; destination 0
## drops the item where the character stands, free for anyone (a drop with no source mob passes the client's
## ownership check, decomp/spec/drops.md 14). The dead can't move or drop items. Every change goes back as an
## inventory operation.
func handle_item_move(session: ClientSession, message: Dictionary) -> void:
	var character: ServerCharacter = session.character
	var tab: int = int(message.get("tab", 0))
	if character.stats.hp <= 0:
		session.send_to_client(InventoryPackets.inventory_operation(tab, { }, true))
		return
	var source: int = int(message.get("source", 0))
	var destination: int = int(message.get("destination", 0))
	if destination == 0:
		var x: int = int(message.get("x", character.x))
		var y: int = int(message.get("y", character.y))
		_drop_from_inventory(session, tab, source, int(message.get("count", 1)), x, y)
		return
	if (tab == ItemData.Tab.EQUIP or tab == ItemData.Tab.DECO) and (source < 0 or destination < 0):
		var moved: Dictionary = (
			ServerEquipment.equip(character, tab, source, destination)
			if destination < 0
			else ServerEquipment.unequip(character, tab, source, destination)
		)
		session.send_to_client(InventoryPackets.inventory_operation(tab, moved, true))
		# The others see the new look, or the pet's.
		if not moved.is_empty():
			if moved.has(-Pets.get_equip_position()):
				broadcast_others(
					session,
					PetPackets.pet_event(
						Pets.Event.EQUIP,
						{
							"character_id": character.id,
							"equip": int(ServerPets.get_remote_info(character).get("equip", 0)),
						},
					),
				)
			else:
				broadcast_others(
					session,
					UserPackets.user_look(character.id, character.get_look(), character.get_ring_values()),
				)
		return
	var slots: Dictionary = character.inventory.tabs.get(tab, { })
	var changed: Dictionary = { }
	if slots.has(source):
		var item: ItemData = Assets.item(int(slots[source][0]))
		var slot_max: int = item.get_slot_max() if item != null else ItemData.DEFAULT_SLOT_MAX
		changed = character.inventory.move(tab, source, destination, slot_max)
	# The summoned pet's item moved: the pet follows its slot.
	if tab == ItemData.Tab.CASH and not changed.is_empty() and character.pet_slot in [source, destination]:
		character.pet_slot = destination if character.pet_slot == source else source
	# Always answered, exclusively: the client's request stays pending until then.
	session.send_to_client(InventoryPackets.inventory_operation(tab, changed, true))


func _drop_from_inventory(session: ClientSession, tab: int, slot: int, count: int, x: int, y: int) -> void:
	var character: ServerCharacter = session.character
	var item_id: int = int(character.inventory.tabs.get(tab, { }).get(slot, [0])[0])
	var item: ItemData = Assets.item(item_id)
	# Worn equipment (a negative position) can't be dropped.
	var refused: bool = (
		item_id == 0 or slot < 0 or tab >= ItemData.Tab.CASH or _is_drop_limited()
		or item != null and (int(item.info.get("noDrop", 0)) != 0 or int(item.info.get("cash", 0)) != 0)
	)
	# A trade-restricted account drops only the excepted items ([TradeRestriction]).
	if refused or not ServerTrades.can_drop(session, item_id):
		session.send_to_client(InventoryPackets.inventory_operation(tab, { }, true))
		return
	# A star stack drops as one unit (the client sends count 1; items.md Ammo 4).
	@warning_ignore("integer_division")
	if item_id / 10000 == RECHARGEABLE_PREFIX:
		count = int(character.inventory.tabs[tab][slot][1])
	var entry: Array = character.inventory.tabs[tab][slot]
	# A count outside 1 .. the stack is refused, not clamped (items.md "Server checks": quantities).
	if count < 1 or count > int(entry[1]):
		session.send_to_client(InventoryPackets.inventory_operation(tab, { }, true))
		return
	var stats: Dictionary = entry[2] if entry.size() > 2 else { }
	var taken: Array = GameServer.consume(session, tab, slot, count, true)
	drop_from_character(character, int(taken[0]), int(taken[1]), 0, x, y, stats)


## A meso drop: [constant MESO_DROP_MIN] .. min(mesos, [constant MESO_DROP_MAX]), not while dead.
func handle_meso_drop(session: ClientSession, message: Dictionary) -> void:
	var character: ServerCharacter = session.character
	var amount: int = int(message.get("amount", 0))
	if (
		character.stats.hp <= 0 or _is_drop_limited() or amount < MESO_DROP_MIN
		or amount > mini(character.stats.meso, MESO_DROP_MAX)
	):
		GameServer.unlock(session)
		return
	character.stats.meso -= amount
	session.send_to_client(CharacterPackets.stat_changed(character.get_stat_values(["meso"]), true))
	var x: int = int(message.get("x", character.x))
	drop_from_character(character, 0, 1, amount, x, int(message.get("y", character.y)))


## Whether the map forbids dropping (field-limit bit 22).
func _is_drop_limited() -> bool:
	return data != null and data.info != null and data.info.field_limit & MapInfoData.FieldLimit.NO_DROP != 0


## Lets an item or mesos fall from [param character] at ([param x], [param y]) onto the floor below, free for anyone.
## [param stats]: an equip's own stats.
func drop_from_character(
	character: ServerCharacter,
	item_id: int,
	count: int,
	meso: int,
	x: int,
	y: int,
	stats: Dictionary = { },
) -> void:
	var drop := ServerDrop.new()
	drop.id = _next_object_id
	_next_object_id += 1
	drop.item_id = item_id
	drop.stats = stats
	drop.count = count
	drop.meso = meso
	drop.owner_id = character.id
	drop.own_type = DropPackets.OWN_FREE
	drop.x = _clamp_drop_x(x)
	var below: Array = space.find_foothold_below(drop.x, y - DROP_SPACING)
	drop.y = int(below[1]) if below[0] != null else y
	drop.ready_ms = _server.now_ms
	drop.expire_ms = drop.ready_ms + DROP_EXPIRE_MS
	drops[drop.id] = drop
	_broadcast(_drop_packet(drop, DropPackets.ENTER_NEW, x, y, 0))


## Map chat: relayed to everyone on the map, the sender included, as a log line and a balloon; empty lines are
## dropped.
func handle_chat(session: ClientSession, message: Dictionary) -> void:
	var text: String = str(message.get("text", "")).left(CHAT_MAX_LENGTH)
	# Only printable ASCII can be typed; a line with anything else isn't from a real client.
	if text.strip_edges().is_empty() or not TextFilter.is_all_typable(text):
		return
	var character: ServerCharacter = session.character
	_broadcast(
		ChatPackets.user_chat(
			character.id,
			character.stats.character_name,
			false,
			text,
			ChatPackets.LOG | ChatPackets.BALLOON,
		)
	)


## A pickup request: the drop goes to the character when it may have it and it fits; mesos are added at once.
func handle_pickup(session: ClientSession, message: Dictionary) -> void:
	var drop: ServerDrop = drops.get(int(message.get("id", 0)))
	var character: ServerCharacter = session.character
	# Every answer clears the client's exclusive request (drops.md 26), refusals with an empty stat change.
	if drop == null or _server.now_ms - drop.ready_ms < 0 or not _may_pick_up(drop, character):
		_refuse_pickup(session, MessagePackets.PICKUP_UNAVAILABLE)
		return
	var at := Vector2i(int(message.get("x", character.x)), int(message.get("y", character.y)))
	if (at - Vector2i(drop.x, drop.y)).length() > PICKUP_REACH:
		GameServer.unlock(session)
		return
	pick_up_for(session, drop, false)


## Gives [param drop] to [param session]'s character (its owner rules already checked): mesos, or the item when it
## fits and may be taken; it leaves the field flying to the character, or to its pet ([param by_pet]: no answer
## clears a request, refusals are silent).
func pick_up_for(session: ClientSession, drop: ServerDrop, by_pet: bool) -> void:
	var character: ServerCharacter = session.character
	if by_pet and (_server.now_ms - drop.ready_ms < 0 or not _may_pick_up(drop, character)):
		return
	if drop.meso > 0:
		# The "All" method splits the mesos among the picker's party members on the map (social.md "Party" 8).
		var sharers: Array[ClientSession] = _get_meso_sharers(session, drop)
		@warning_ignore("integer_division")
		var share: int = drop.meso / (sharers.size() + 1)
		var own_share: int = drop.meso - share * sharers.size()
		# At the meso cap the pickup is refused and the drop stays for others (drops.md 25, 28: CW refuses, never
		# clamps); the character sees SP 4791. A pet's refusal is silent like its others (it retries every 3 s, so
		# a message would repeat in chat; a pet's request isn't exclusive, so nothing needs clearing).
		if not character.add_mesos(own_share):
			if not by_pet:
				_refuse_pickup(session, MessagePackets.PICKUP_MESO_CAP)
			return
		session.send_to_client(CharacterPackets.stat_changed(character.get_stat_values(["meso"]), not by_pet))
		session.send_to_client(MessagePackets.pickup_result(MessagePackets.PICKUP_MESOS, 0, own_share))
		# Each member's share arrives as its own meso gain; one at the meso cap gets none.
		for sharer: ClientSession in sharers:
			if share > 0 and sharer.character.add_mesos(share):
				sharer.send_to_client(CharacterPackets.stat_changed(sharer.character.get_stat_values(["meso"]), false))
				sharer.send_to_client(MessagePackets.pickup_result(MessagePackets.PICKUP_MESOS, 0, share))
	else:
		var item: ItemData = Assets.item(drop.item_id)
		# A quest item is re-checked here (drops.md 27): no started quest still needing it, no pickup (the result
		# code is assumed).
		var blocked: bool = (
			item != null
			and (int(item.info.get("pickUpBlock", 0)) != 0 or (by_pet and int(item.info.get("notPickupByPet", 0)) != 0))
		)
		if (
			blocked
			or (
				item != null and int(item.info.get("quest", 0)) != 0 and not ServerQuests.wants_item(character, item.id)
			)
		):
			if not by_pet:
				_refuse_pickup(session, MessagePackets.PICKUP_UNAVAILABLE)
			return
		var slot_max: int = item.get_slot_max() if item != null else ItemData.DEFAULT_SLOT_MAX
		var changed: Dictionary = character.inventory.add(drop.item_id, drop.count, slot_max, drop.stats)
		if changed.is_empty():
			if not by_pet:
				_refuse_pickup(session, MessagePackets.PICKUP_INVENTORY_FULL)
			return
		session.send_to_client(
			InventoryPackets.inventory_operation(ItemData.get_tab(drop.item_id), changed, not by_pet)
		)
		session.send_to_client(MessagePackets.pickup_result(MessagePackets.PICKUP_ITEM, drop.item_id, drop.count))
	drops.erase(drop.id)
	_broadcast(
		DropPackets.drop_leave_field(
			drop.id,
			DropPackets.LEAVE_PET if by_pet else DropPackets.LEAVE_PICKED_UP,
			character.id,
		)
	)


## Whether [param character] may have [param drop] (drops.md 14, 20c-20e; [method DropRights.may_loot], the test
## the client runs before asking): a free drop, or one without a source; an owned one only by its owner; a party
## drop by the party under the loot mode the drop fell with: Contribution keeps it for its priority owner until the
## priority ends, Party Leader for the leader while the leader is in this field.
func _may_pick_up(drop: ServerDrop, character: ServerCharacter) -> bool:
	var party: ServerParty = _server.world.parties.get_party(character.id) if _server.world != null else null
	return drop.rights.may_loot(
		drop.own_type % 3,
		drop.source_id,
		drop.owner_id,
		character.id,
		party.id if party != null else 0,
		party.leader_id if party != null else 0,
		party != null and _find_session(party.leader_id) != null,
	)


## Gives a mob's or reactor's drop to [param owner]: to its party when it has one (owner type 1), else to it alone.
## A party's drop is stamped with the party's Pick-Up Rights mode (drops.md 20b, 20g): under Contribution
## [param priority_id] (the owner without one) gets [constant LOOT_PRIORITY_MS] of pick-up priority, except on a
## boss's drop ([param boss]), which follows "All" at once; under Party Leader the leader rule holds when the
## leader is in the field as the drop falls.
func _set_owner(drop: ServerDrop, owner: ServerCharacter, priority_id: int = 0, boss: bool = false) -> void:
	var party: ServerParty = _server.world.parties.get_party(owner.id) if _server.world != null else null
	drop.own_type = DropPackets.OWN_PARTY if party != null else DropPackets.OWN_OWNER
	drop.owner_id = party.id if party != null else owner.id
	if party == null:
		return
	drop.rights.loot_mode = party.loot_mode
	match party.loot_mode:
		Parties.LOOT_CONTRIBUTION:
			drop.split_mesos = boss
			if not boss:
				drop.rights.priority_owner_id = priority_id if priority_id != 0 else owner.id
				drop.rights.priority_over = false
				drop.priority_end_ms = _server.now_ms + LOOT_PRIORITY_MS
		Parties.LOOT_ALL:
			drop.split_mesos = true
		Parties.LOOT_LEADER:
			drop.rights.leader_rule = true
			if _find_session(party.leader_id) != null:
				drop.rights.leader_ids = [party.leader_id]


## Contribution's priority owner for [param mob]'s drops (drops.md 20g; the Pick-Up Rights tooltip: "the party
## member who dealt the most damage"): the member of [param killer]'s party in the field with the most damage on
## it; the killer on a tie with it, or when no member there dealt any.
func _get_priority_owner(mob: ServerMob, killer: ServerCharacter) -> int:
	var party: ServerParty = _server.world.parties.get_party(killer.id) if _server.world != null else null
	var best_id: int = killer.id
	if party == null:
		return best_id
	for character_id: int in mob.damage_by:
		if (
			party.has_member(character_id) and _find_session(character_id) != null
			and mob.damage_by[character_id] > int(mob.damage_by.get(best_id, 0))
		):
			best_id = character_id
	return best_id


## The session of [param character_id] in this field, or null.
func _find_session(character_id: int) -> ClientSession:
	for session: ClientSession in sessions:
		if session.character != null and session.character.id == character_id:
			return session
	return null


## The party members in the field who share [param drop]'s mesos with their picker [param session] (itself
## excluded): the picker's party when the drop is its own and follows the "All" method.
func _get_meso_sharers(session: ClientSession, drop: ServerDrop) -> Array[ClientSession]:
	var none: Array[ClientSession] = []
	if not drop.split_mesos or drop.own_type % 3 != DropPackets.OWN_PARTY or _server.world == null:
		return none
	var party: ServerParty = _server.world.parties.get_party(session.character.id)
	if party == null or party.id != drop.owner_id:
		return none
	return _server.world.parties.get_members_in_field(session)


## Ends the pick-up priority [param character_id] holds on the field's drops: it left the field or the drops'
## party (assumed: live CW's early end isn't known; the priority would otherwise lock the drop for the rest of the
## minute).
func end_loot_priority_of(character_id: int) -> void:
	for drop: ServerDrop in drops.values():
		if not drop.rights.priority_over and drop.rights.priority_owner_id == character_id:
			_end_loot_priority(drop)


## [param drop]'s pick-up priority is over (drops.md 20c): its whole party may loot it, and the field is told.
func _end_loot_priority(drop: ServerDrop) -> void:
	drop.rights.priority_over = true
	drop.rights.priority_owner_id = 0
	_broadcast(DropPackets.drop_priority_over(drop.id))


## Whether [param character] is in combat: it attacked, was hit or used a skill within [constant COMBAT_MS]. The
## party's Pick-Up Rights can't change meanwhile (social.md "Party" 8).
func is_in_combat(character: ServerCharacter) -> bool:
	return _server.now_ms - character.last_active_ms < COMBAT_MS


## A refused pickup: its message, and the empty stat change that clears the client's exclusive request.
func _refuse_pickup(session: ClientSession, result: int) -> void:
	session.send_to_client(MessagePackets.pickup_result(result))
	GameServer.unlock(session)


## Fills empty spawn points: once-only ones the first time, timed ones once their delay is over, ordinary ones (in
## random order, once their cooldown is over) up to the capacity for the characters in the field.
func _fill_points(now_ms: int, appear_type: int = MobPackets.APPEAR_REGEN) -> void:
	var ordinary: Array[SpawnPoint] = []
	var alive: int = 0
	for point: SpawnPoint in points:
		if point.is_once():
			if not point.spent:
				point.spent = true
				_spawn_at(point, appear_type)
		elif point.is_timed():
			if point.mob_id == 0 and now_ms - point.ready_ms >= 0:
				_spawn_at(point, appear_type)
		elif point.mob_id != 0:
			alive += 1
		elif now_ms - point.ready_ms >= 0:
			ordinary.append(point)
	var capacity: int = base_capacity + floori(
		CAPACITY_PER_EXTRA_PLAYER * maxi(sessions.size() - CAPACITY_SHARED_PLAYERS, 0)
	)
	GameServer.shuffle(ordinary, _server.random)
	for point: SpawnPoint in ordinary:
		if alive >= capacity:
			break
		if _is_crowded(point):
			continue
		_spawn_at(point, appear_type)
		alive += 1


## [param map]'s mob capacity with one character in it (see [constant CAPACITY_WIDTH_CUT]).
static func get_base_capacity(map: MapData) -> int:
	var low := Vector2i(0x7FFFFFFF, 0x7FFFFFFF)
	var high := Vector2i(-0x80000000, -0x80000000)
	for foothold: FootholdData in map.footholds:
		if foothold.x1 == foothold.x2:
			continue
		low = Vector2i(mini(low.x, mini(foothold.x1, foothold.x2)), mini(low.y, mini(foothold.y1, foothold.y2)))
		high = Vector2i(maxi(high.x, maxi(foothold.x1, foothold.x2)), maxi(high.y, maxi(foothold.y1, foothold.y2)))
	if low.x > high.x:
		return 1
	var width: int = maxi(high.x - low.x - CAPACITY_WIDTH_CUT, CAPACITY_MIN_WIDTH)
	var height: int = maxi(high.y - low.y + CAPACITY_HEIGHT_ADD - CAPACITY_HEIGHT_CUT, CAPACITY_MIN_HEIGHT)
	var rate: float = map.info.mob_rate if map.info != null else 1.0
	return clampi(floori(width * height * rate / CAPACITY_AREA_PER_MOB), 1, CAPACITY_MAX)


## Whether a living mob stands within [constant POINT_CLEARANCE] of [param point].
func _is_crowded(point: SpawnPoint) -> bool:
	var at := Vector2(point.life.x, point.life.cy)
	for mob: ServerMob in mobs.values():
		if mob.hp > 0 and at.distance_to(Vector2(mob.x, mob.y)) < POINT_CLEARANCE:
			return true
	return false


## Spawns [param point]'s mob with [param appear_type]: a refill regenerates (fades in); the fill on a character's
## arrival shows at once.
func _spawn_at(point: SpawnPoint, appear_type: int = MobPackets.APPEAR_REGEN) -> void:
	var foothold: Foothold = space.get_foothold(point.life.foothold_id)
	var mob: ServerMob = spawn_mob(
		point.life.template_id,
		point.life.x,
		point.life.cy,
		foothold,
		point.life.flipped,
		points.find(point),
		appear_type,
	)
	if mob != null:
		point.mob_id = mob.id
		if point.kept_hp > 0:
			mob.hp = mini(point.kept_hp, mob.max_hp)
			point.kept_hp = 0


## Gives [param mob]'s control to the first character in the field: to chase them at once when it attacks on
## sight ("firstAttack"; MOB_CHANGE_CONTROLLER level 2).
func _assign_controller(mob: ServerMob) -> void:
	if sessions.is_empty():
		return
	# An admin's mob vacuum controls every mob on the map.
	mob.controller = vacuum_session if vacuum_session != null and vacuum_session in sessions else sessions[0]
	var level: int = MobPackets.CONTROL
	if mob.attacks_first():
		mob.aggro = true
		level = MobPackets.CONTROL_CHASE
	mob.controller.send_to_client(MobPackets.mob_change_controller(mob.id, level))


## A mob Rush pushed goes to the Rusher's control, so the slide its client simulated carries on in the moves it sends
## (mobs.md 11b; M: the hand-over isn't seen live). The Rusher's client already took it over as the hit landed
## ([constant Mob.RUSH_PUSH_TYPE]); under an admin's mob vacuum it gets a release instead.
func _hand_rushed_mob(mob: ServerMob, session: ClientSession) -> void:
	if mob.controller == session:
		return
	if vacuum_session != null:
		session.send_to_client(MobPackets.mob_change_controller(mob.id, MobPackets.CONTROL_RELEASE))
		return
	if mob.controller != null:
		mob.controller.send_to_client(MobPackets.mob_change_controller(mob.id, MobPackets.CONTROL_RELEASE))
	mob.controller = session
	mob.aggro = true
	session.send_to_client(MobPackets.mob_change_controller(mob.id, MobPackets.CONTROL))


## [param mob] was killed by [param killer], its last hit landing [param delay_ms] from now on the client: its
## "revive" mobs spawn (before it leaves, so the clients hold them until its death ends; mobs.md 5), it leaves
## (dying), its point waits to refill, its EXP is shared and its drops fall.
func kill(mob: ServerMob, killer: ClientSession, delay_ms: int) -> void:
	var revive: Variant = mob.data.get_info("revive", { })
	if revive is Dictionary:
		for index: int in revive.size():
			var child_id: int = int(revive.get(str(index), 0))
			if child_id != 0:
				spawn_mob(
					child_id,
					mob.x,
					mob.y,
					space.get_foothold(mob.foothold_id),
					mob.facing_right,
					-1,
					MobPackets.APPEAR_REVIVED,
					mob.id,
				)
	mobs.erase(mob.id)
	_broadcast(MobPackets.mob_leave_field(mob.id, MobPackets.DEAD_KILLED))
	_free_point(mob)
	_give_exp(mob)
	# The killer's quests count the kill (assumed: CW's rule for who gets the credit isn't specified).
	ServerQuests.count_kill(killer, mob.data.id)
	drop_loot(mob, killer.character, delay_ms)


## Gives out [param mob]'s EXP (osmsdataexplorer.com "EXP", verified by the community; exp.md 6): each party (a
## character alone is a party of one) gets a pool of EXP × its damage / the mob's max HP, split 80% by level among its
## eligible members (on this map, active within [constant PARTY_ACTIVE_MS]) and 20% by each one's damage, plus the
## party bonus. The one who dealt the most damage gets the highlighted line.
func _give_exp(mob: ServerMob) -> void:
	var mob_exp: int = int(mob.data.get_info("exp", 0))
	if mob_exp <= 0 or mob.damage_by.is_empty():
		return
	var best_id: int = 0
	for character_id: int in mob.damage_by:
		if best_id == 0 or mob.damage_by[character_id] > mob.damage_by[best_id]:
			best_id = character_id
	var parties: ServerParties = _server.world.parties if _server.world != null else null
	# Each attacker's party (or the attacker alone): key → the attackers in it.
	var groups: Dictionary = { }
	for character_id: int in mob.damage_by:
		var party: ServerParty = parties.get_party(character_id) if parties != null else null
		var key: Variant = character_id
		if party != null:
			key = party
		(groups.get_or_add(key, []) as Array).append(character_id)
	for key: Variant in groups:
		var party: ServerParty = key if key is ServerParty else null
		var party_damage: int = 0
		for character_id: int in groups[key]:
			party_damage += mob.damage_by[character_id]
		var eligible: Array[ClientSession] = []
		for session: ClientSession in sessions:
			var character: ServerCharacter = session.character
			var member: bool = party.has_member(character.id) if party != null else character.id == int(key)
			if (
				member and character.stats.hp > 0
				and (_server.now_ms - character.last_active_ms <= PARTY_ACTIVE_MS or mob.damage_by.has(character.id))
			):
				eligible.append(session)
		if party_damage <= 0 or eligible.is_empty():
			continue
		var levels: int = 0
		for session: ClientSession in eligible:
			levels += session.character.stats.level
		var pool: float = float(mob_exp) * party_damage / maxi(mob.max_hp, 1)
		var member_bonus: float = minf(PARTY_BONUS_CAP, PARTY_BONUS_PER_MEMBER * (eligible.size() - 1))
		var bonus_rate: float = member_bonus + PARTY_BONUS_PER_ATTACKER * ((groups[key] as Array).size() - 1)
		for session: ClientSession in eligible:
			var character: ServerCharacter = session.character
			var dealt: int = mob.damage_by.get(character.id, 0)
			var share: int = maxi(
				1,
				roundi(pool * (LEVEL_PART * character.stats.level / levels + DAMAGE_PART * dealt / party_damage)),
			)
			var bonus: int = maxi(1, roundi(share * bonus_rate)) if bonus_rate > 0.0 else 0
			_award_exp(session, share, bonus, character.id == best_id)


## Gives [param session] [param share] EXP plus a party [param bonus]: Curse halves both (buffs.md 9) and an EXP
## coupon multiplies them by its rate.
func _award_exp(session: ClientSession, share: int, bonus: int, best: bool) -> void:
	var character: ServerCharacter = session.character
	if character.stats.temporary.has_stat(TemporaryStats.CURSE):
		@warning_ignore("integer_division")
		share /= 2
		@warning_ignore("integer_division")
		bonus /= 2
	var rate: int = character.stats.temporary.get_n(TemporaryStats.EXP_BUFF_RATE)
	if rate > 0:
		@warning_ignore("integer_division")
		share = share * rate / 100
		@warning_ignore("integer_division")
		bonus = bonus * rate / 100
	# An admin's EXP rate.
	if character.dev.exp_rate != 1.0:
		share = roundi(share * character.dev.exp_rate)
		bonus = roundi(bonus * character.dev.exp_rate)
	if share + bonus <= 0:
		return
	var changed: Array[String] = character.gain_exp(share + bonus, _server.exp_table)
	session.send_to_client(MessagePackets.inc_exp(share, best, false, bonus))
	session.send_to_client(CharacterPackets.stat_changed(character.get_stat_values(changed)))


## A non-boss mob's meso drop at [param level]: floor((floor(2.1 × level) + 3) × roll / 100), roll 90-110 (MeowDB's
## estimate from live drops, levels 1-22, extended; the v83 table's amounts run far too high). Bosses keep their table's
## amounts.
static func get_meso_drop(level: int, random: RandomNumberGenerator) -> int:
	var base: int = floori(2.1 * level) + 3
	@warning_ignore("integer_division")
	return base * random.randi_range(MESO_ROLL_MIN, MESO_ROLL_MAX) / 100


## Rolls [param mob]'s drops from the drop table (each row on its own; rows without a rate never drop) and lets
## them fall for [param owner], landing on the floor below [constant DROP_SPACING] apart, after [param delay_ms].
## Quest items drop only for an owner whose started quest still needs them, and a one-of-a-kind ("only") item not
## when the owner already holds it (drops.md 27).
func drop_loot(mob: ServerMob, owner: ServerCharacter, delay_ms: int) -> void:
	var table: MobDropsData = _server.drop_table.get_drops(mob.data.id) if _server.drop_table != null else null
	if table == null:
		return
	# [item id, mesos, count] per drop.
	var loot: Array[Array] = []
	# An admin's switches: drop chances times its drop rate, mesos times its meso rate, or everything at once
	# (rows without a rate included; quest items still only while needed).
	var dev: DevSettings = owner.dev if owner != null else DevSettings.new()
	if (
		table.meso_max > 0
		and (dev.drop_all or table.meso_chance > 0.0 and _server.random.randf() < table.meso_chance * dev.drop_rate)
	):
		var mesos: int = (
			_server.random.randi_range(table.meso_min, table.meso_max)
			if int(mob.data.get_info("boss", 0)) != 0
			else get_meso_drop(int(mob.data.get_info("level", 1)), _server.random)
		)
		loot.append([0, maxi(roundi(mesos * dev.meso_rate), 1), 0])
	for entry: DropEntryData in table.items:
		if not _can_drop_for(entry.item_id, owner):
			continue
		if dev.drop_all or entry.chance > 0.0 and _server.random.randf() < entry.chance * dev.drop_rate:
			loot.append([entry.item_id, 0, _server.random.randi_range(entry.min_count, entry.max_count)])
	for index: int in loot.size():
		@warning_ignore("integer_division")
		var offset: int = DROP_SPACING * ((index + 1) / 2) * (1 if index % 2 == 1 else -1)
		_drop_from_mob(mob, owner, loot[index], offset, delay_ms)


## Lets one drop ([item id, mesos, count]) fall from [param mob] for [param owner], [param offset] px from it, landing
## on the floor below, after [param delay_ms]. A new equip gets its own stats, varied.
func _drop_from_mob(mob: ServerMob, owner: ServerCharacter, loot: Array, offset: int, delay_ms: int) -> void:
	var drop := ServerDrop.new()
	drop.id = _next_object_id
	_next_object_id += 1
	drop.item_id = loot[0]
	drop.meso = loot[1]
	var equip: ItemData = Assets.item(drop.item_id) if EquipSlots.get_slot(drop.item_id) != 0 else null
	if equip != null:
		drop.stats = EquipSlots.make_stats(equip.info, _server.random)
	drop.count = maxi(loot[2], 1)
	_set_owner(drop, owner, _get_priority_owner(mob, owner), mob.data.is_boss())
	drop.source_id = mob.id
	drop.x = _clamp_drop_x(mob.x + offset)
	var below: Array = space.find_foothold_below(drop.x, mob.y - DROP_SPACING)
	drop.y = int(below[1]) if below[0] != null else mob.y
	drop.ready_ms = _server.now_ms + delay_ms
	drop.expire_ms = drop.ready_ms + DROP_EXPIRE_MS
	drops[drop.id] = drop
	_broadcast(_drop_packet(drop, DropPackets.ENTER_NEW, mob.x, mob.y, delay_ms))


## A successful Steal (CW's skill text: "attempts to steal an item"): one item from [param mob]'s drop table falls for
## the thief, picked by the rows' chances (quest items only while needed). Assumed (M, Cosmic's rule): one of the
## item rows, never mesos, a count of 1; nothing when the table has none.
func _drop_stolen(mob: ServerMob, thief: ServerCharacter) -> void:
	var table: MobDropsData = _server.drop_table.get_drops(mob.data.id) if _server.drop_table != null else null
	if table == null:
		return
	var pool: Array[DropEntryData] = []
	var total: float = 0.0
	for entry: DropEntryData in table.items:
		if entry.chance > 0.0 and _can_drop_for(entry.item_id, thief):
			pool.append(entry)
			total += entry.chance
	if pool.is_empty():
		return
	var pick: float = _server.random.randf() * total
	for entry: DropEntryData in pool:
		pick -= entry.chance
		if pick < 0.0 or entry == pool[-1]:
			_drop_from_mob(mob, thief, [entry.item_id, 0, 1], 0, 0)
			return


## Drops a broken reactor's loot for [param owner] (the drop table's reactor rows: NiaMeowDB's lists with Cosmic's
## v83 rates; ReactorActionManager.dropItems): each item on its own chance (quest items only while needed), mesos
## on theirs, and mesos up to the minimum count. Ordinary items come first, then quest items, each group shuffled,
## spread out from the middle; they land 25 px apart from x − 12 × count, 200 ms after each other.
func _drop_reactor_loot(reactor: Dictionary, owner: ServerCharacter, start_ms: int = 0) -> void:
	var template: ReactorTemplate = reactor["template"]
	var table: MobDropsData = _server.drop_table.get_reactor_drops(template.id) if _server.drop_table != null else null
	if table == null:
		return
	# [item id, mesos] per drop.
	var plain: Array[Array] = []
	var quest: Array[Array] = []
	if table.meso_chance > 0.0 and _server.random.randf() < table.meso_chance:
		plain.append([0, _server.random.randi_range(table.meso_min, table.meso_max)])
	for entry: DropEntryData in table.items:
		if not _can_drop_for(entry.item_id, owner) or _server.random.randf() >= entry.chance:
			continue
		var item: ItemData = Assets.item(entry.item_id)
		(quest if item != null and int(item.info.get("quest", 0)) != 0 else plain).append([entry.item_id, 0])
	while plain.size() + quest.size() < table.min_items:
		plain.append([0, _server.random.randi_range(table.meso_min, table.meso_max)])
	GameServer.shuffle(plain, _server.random)
	GameServer.shuffle(quest, _server.random)
	var ordered: Array[Array] = plain + quest
	# Every other drop, the even ones reversed, then the odd ones: the first picks land in the middle.
	var evens: Array[Array] = []
	var odds: Array[Array] = []
	for index: int in ordered.size():
		(evens if index % 2 == 0 else odds).append(ordered[index])
	evens.reverse()
	var loot: Array[Array] = evens + odds
	var x: int = int(reactor["x"]) - REACTOR_DROP_SPACING_HALF * loot.size()
	# The first drop waits for the break animation ([param start_ms]).
	var delay_ms: int = start_ms
	for entry: Array in loot:
		var drop := ServerDrop.new()
		drop.id = _next_object_id
		_next_object_id += 1
		drop.item_id = entry[0]
		drop.meso = entry[1]
		drop.count = 1
		_set_owner(drop, owner)
		drop.source_id = int(reactor["object_id"])
		drop.x = _clamp_drop_x(x)
		var below: Array = space.find_foothold_below(drop.x, int(reactor["y"]) - DROP_SPACING)
		drop.y = int(below[1]) if below[0] != null else int(reactor["y"])
		drop.ready_ms = _server.now_ms + delay_ms
		drop.expire_ms = drop.ready_ms + DROP_EXPIRE_MS
		drops[drop.id] = drop
		_broadcast(_drop_packet(drop, DropPackets.ENTER_NEW, int(reactor["x"]), int(reactor["y"]), delay_ms))
		x += REACTOR_DROP_SPACING
		delay_ms += REACTOR_DROP_GAP_MS


## [param x] kept within the map's left and right bounds, the same ones the characters walk within: a drop never
## lands past the map's edge.
func _clamp_drop_x(x: int) -> int:
	if space == null or space.left > space.right:
		return x
	return clampi(x, space.left, space.right)


## Whether item [param item_id] may drop for [param owner]: a quest item only while one of its quests needs it, and
## not an "only" item it holds.
func _can_drop_for(item_id: int, owner: ServerCharacter) -> bool:
	var item: ItemData = Assets.item(item_id)
	if item == null:
		return true
	if int(item.info.get("quest", 0)) != 0 and not ServerQuests.wants_item(owner, item_id):
		return false
	return int(item.info.get("only", 0)) == 0 or not owner.inventory.has(item_id)


## Carries out a summon skill of [param summoner] (Cosmic MobSkill.summonMonsters): a random pick of its mobs,
## as many as its limit still allows, landing on the ground below the summoner.
func _summon(summoner: ServerMob, skill: MobSkillData) -> void:
	var picks: Array[int] = skill.summons.duplicate()
	picks.shuffle()
	var count: int = summoner.available_summons(
		skill,
		mobs.size(),
		func(mob_id: int) -> bool:
			return mobs.has(mob_id),
	)
	for template_id: int in picks.slice(0, count):
		var below: Array = space.find_foothold_below(summoner.x, summoner.y - 1)
		var mob: ServerMob = spawn_mob(
			template_id,
			summoner.x,
			int(below[1]) if below[0] != null else summoner.y,
			below[0],
			false,
			-1,
			skill.summon_effect,
		)
		if mob != null:
			summoner.summoned.append(mob.id)


## A summoning sack [param item] was used by [param character]: each of its monsters that passes its prob appears
## on the ground below the character (the spawn rules are the server's; items.md "Special consumables" 2). A sack
## with "removeMobAfter" (the Black Sacks since CW v2.1.0: 300 s; only the server reads it) has its monsters leave
## after that long if they are still alive, as a mob's own "removeAfter" does.
func summon_from_sack(character: ServerCharacter, item: ItemData) -> void:
	var remove_after: int = int(item.info.get("removeMobAfter", 0))
	for entry: Vector2i in item.summons:
		if _server.random.randi_range(0, 99) >= entry.y:
			continue
		var below: Array = space.find_foothold_below(character.x, character.y - 1)
		var mob: ServerMob = spawn_mob(
			entry.x,
			character.x,
			int(below[1]) if below[0] != null else character.y,
			below[0],
			false,
			-1,
		)
		if mob != null and remove_after > 0:
			mob.remove_at_ms = _server.now_ms + remove_after * 1000


## Invincible's reflect from a touch hit report (combat.md 47): the client computed it; it lands only for a touch
## (attack −1) on a Cleric under Invincible, capped at the most the server's own roll could give (a critical), and
## can kill the mob.
func apply_reflect(session: ClientSession, message: Dictionary) -> void:
	var mob: ServerMob = mobs.get(int(message.get("mob_id", 0)))
	var stats: CharacterStats = session.character.stats
	if mob == null or int(message.get("attack", 0)) != -1 or DamageFormulas.get_invincible_rate(stats) <= 0.0:
		return
	# A touch needs the mob close to the character (assumed reach).
	var character: ServerCharacter = session.character
	if absi(mob.x - character.x) > REFLECT_REACH.x or absi(mob.y - character.y) > REFLECT_REACH.y:
		return
	var skill: SkillData = Assets.skill(stats.temporary.get_reason(TemporaryStats.INVINCIBLE))
	var most: int = int(
		DamageFormulas.roll_dot(
			stats,
			skill,
			stats.temporary.get_n(TemporaryStats.INVINCIBLE),
			mob.data,
			mob.temporary,
			-1,
		)[0]
	)
	if most <= 0:
		return
	var damage: int = clampi(int(message.get("reflect", 0)), 1, most)
	if mob.damage(damage, session.character.id):
		kill(mob, session, 0)
	elif not mob.data.is_boss():
		session.send_to_client(MobPackets.mob_hp_indicator(mob.id, mob.get_hp_percent()))


## A mob attack that hit [param session]'s character: an attack with a "disease" (and "level") gives it that
## disease when its prop passes (buffs.md 9: Rotten Mushmom's Poison 125; Phase 3 audit LIF-05).
func apply_attack_disease(session: ClientSession, mob_id: int, attack: int) -> void:
	var mob: ServerMob = mobs.get(mob_id)
	if mob == null or attack < 0:
		return
	var entry: Dictionary = (mob.data.info.get("attack", { }) as Dictionary).get(str(attack), { })
	var skill_id: int = int(entry.get("disease", 0))
	if not TemporaryStats.DISEASES.has(skill_id):
		return
	var skill: MobSkillData = Assets.mob_skill(skill_id, int(entry.get("level", 1)))
	if skill == null or randi() % 100 >= skill.prop:
		return
	_give_disease(session, skill)


## Gives [param session]'s character the disease of [param skill] for its time, reason = skill id | level << 16.
func _give_disease(session: ClientSession, skill: MobSkillData) -> void:
	var stat: int = TemporaryStats.DISEASES[skill.skill_id]
	var reason: int = skill.skill_id | (skill.level << 16)
	var value: int = skill.x if stat in [TemporaryStats.DARKNESS, TemporaryStats.POISON, TemporaryStats.SLOW] else 1
	var duration: int = skill.time * 1000
	session.character.stats.temporary.set_stat(stat, value, reason, _server.now_ms + duration)
	session.send_to_client(SkillPackets.temporary_stat_set({ stat: [value, reason, duration] }, { }))


## Tells everyone in the field [param character_id]'s scroll result (items.md "Scrolling" 4).
func broadcast_scroll_result(character_id: int, result: int, scroll_id: int, equip_id: int) -> void:
	_broadcast(InventoryPackets.scroll_result(character_id, result, scroll_id, equip_id))


## A buff, Weapon Immunity or heal skill [param skill] the mob used ([MobSkills]): each mob it reaches gets the stat
## (told to everyone) or the HP: a negative damage message (the blue number) and the affected message (its art).
func _use_mob_skill(mob: ServerMob, skill: MobSkillData) -> void:
	for target: ServerMob in MobSkills.get_targets(mob, skill, mobs.values()):
		if skill.skill_id == MobSkills.HEAL:
			var healed: int = MobSkills.heal(target, skill)
			_broadcast(MobPackets.mob_damaged(target.id, -healed))
			_broadcast(MobPackets.mob_affected(target.id, MobSkills.get_reason(skill)))
			continue
		var landed: Array = MobSkills.apply_buff(target, skill, _server.now_ms)
		_broadcast(MobPackets.mob_stat_set(target.id, landed[0], landed[1]))


## A disease skill (buffs.md 9) the mob used: every character in its box (mirrored by the mob's facing) that passes
## its prop gets the disease for its time, reason = skill id | level << 16.
func _spread_disease(mob: ServerMob, skill: MobSkillData) -> void:
	var area: Rect2i = skill.area if skill.has_area else Rect2i(-300, -120, 600, 240)
	if mob.facing_right:
		area = Rect2i(-area.end.x, area.position.y, area.size.x, area.size.y)
	area.position += Vector2i(mob.x, mob.y)
	for session: ClientSession in sessions:
		var character: ServerCharacter = session.character
		if character.stats.hp <= 0 or not area.has_point(Vector2i(character.x, character.y)):
			continue
		if randi() % 100 >= skill.prop:
			continue
		_give_disease(session, skill)


## The ship's schedule (assumed; live CW has no ride map): docked for the first 10 minutes of every 15.
func is_ship_docked() -> bool:
	return Time.get_time_dict_from_system()["minute"] % SHIP_CYCLE_MINUTES < SHIP_DOCKED_MINUTES


## A reactor hit (field.md "Reactors" 2-4): a live reactor past its enter time and next-hit time, and a state
## event the hit fires, moves to that event's state; a state without events is the last, so the reactor leaves
## and comes back at state 0 after its reactorTime. Assumed: next-hit 0, respawn after reactorTime, no drops yet
## (its "action" script is server data).
func handle_reactor_hit(session: ClientSession, message: Dictionary) -> void:
	var reactor: Dictionary = reactors.get(int(message.get("object_id", 0)), { })
	var now: int = _server.now_ms
	if (
		reactor.is_empty() or not reactor["alive"]
		or now < int(reactor["entered_ms"]) + ReactorTemplate.ENTER_FADE_MS or now < int(reactor["next_hit_ms"])
	):
		return
	var option: int = int(message.get("option", 0))
	var template: ReactorTemplate = reactor["template"]
	var old_state: int = reactor["state"]
	var event: int = template.get_fired_event(old_state, option & 1 != 0, option & 2 != 0)
	if event < 0:
		return
	var next: int = int(template.get_events(old_state)[event]["state"])
	reactor["state"] = next
	var delay: int = int(message.get("delay", 0))
	if template.get_events(next).is_empty():
		reactor["alive"] = false
		var time: int = int(reactor["time"])
		reactor["respawn_ms"] = now + time * 1000 if time > 0 else 0
		_broadcast(ReactorPackets.reactor_leave(reactor["object_id"], next, reactor["x"], reactor["y"]))
		_drop_reactor_loot(reactor, session.character, template.get_leave_ms(old_state))
		# Its "action" script, when a party quest runs one (field.md "Reactors" 7c).
		_server.party_quests.on_reactor_broken(self, reactor, session, template.get_leave_ms(old_state))
		return
	reactor["next_hit_ms"] = now + delay
	_broadcast(
		ReactorPackets.reactor_change(
			reactor["object_id"],
			next,
			reactor["x"],
			reactor["y"],
			delay,
			event,
			0,
			session.character.id,
		)
	)


## Tests [param drop], lying on the ground, against the item reactors (field.md "Reactors" 7a; the client has no
## code for them): a live reactor whose current state has a type-100 event for the drop's item, with at least the
## event's count, the drop inside the event's area around the reactor. The first match takes the drop: it leaves
## as an expired one does (type 0, the fade; M for live CW), the reactor changes to the event's state, and a party
## quest's script step runs.
func _feed_item_reactors(drop: ServerDrop) -> void:
	if drop.meso > 0 or drop.item_id == 0:
		return
	for reactor: Dictionary in reactors.values():
		if not reactor["alive"]:
			continue
		var template: ReactorTemplate = reactor["template"]
		var index: int = template.find_item_event(int(reactor["state"]))
		if index < 0:
			continue
		var event: Dictionary = template.get_item_event(int(reactor["state"]), index)
		var area: Rect2i = event["area"]
		area.position += Vector2i(int(reactor["x"]), int(reactor["y"]))
		if int(event["item_id"]) != drop.item_id or drop.count < int(event["count"]):
			continue
		if not area.has_point(Vector2i(drop.x, drop.y)):
			continue
		drops.erase(drop.id)
		_broadcast(DropPackets.drop_leave_field(drop.id, DropPackets.LEAVE_EXPIRE))
		set_reactor_state(reactor, int(event["state"]), index)
		_server.party_quests.on_reactor_fed(self, reactor)
		return


## Moves [param reactor] to [param state] by the server's own decision (an item event, a script; field.md
## "Reactors" 7a-7b): a change-state message with [param event] for the hit animation and no owner, so every client
## plays the old state's hit and holds the new idle.
func set_reactor_state(reactor: Dictionary, state: int, event: int = 0) -> void:
	reactor["state"] = state
	_broadcast(
		ReactorPackets.reactor_change(
			reactor["object_id"],
			state,
			reactor["x"],
			reactor["y"],
			SCRIPT_HIT_DELAY_MS,
			event,
			0,
			0,
		)
	)


## The first reactor placed with template [param template_id], or an empty dictionary.
func find_reactor(template_id: int) -> Dictionary:
	for reactor: Dictionary in reactors.values():
		if (reactor["template"] as ReactorTemplate).id == template_id:
			return reactor
	return { }


## Lets [param count] of item [param item_id] fall from ([param from_x], [param from_y]) onto the floor below, as a
## drop of source object [param source_id] (a mob or a reactor), after [param delay_ms]: for [param owner] (its
## party when it has one), or free for anyone without one.
func drop_item(
	item_id: int,
	count: int,
	from_x: int,
	from_y: int,
	source_id: int,
	owner: ServerCharacter = null,
	delay_ms: int = 0,
) -> ServerDrop:
	var drop := ServerDrop.new()
	drop.id = _next_object_id
	_next_object_id += 1
	drop.item_id = item_id
	drop.count = maxi(count, 1)
	if owner != null:
		_set_owner(drop, owner)
	else:
		drop.own_type = DropPackets.OWN_FREE
	drop.source_id = source_id
	drop.x = _clamp_drop_x(from_x)
	var below: Array = space.find_foothold_below(drop.x, from_y - DROP_SPACING)
	drop.y = int(below[1]) if below[0] != null else from_y
	drop.ready_ms = _server.now_ms + delay_ms
	drop.expire_ms = drop.ready_ms + DROP_EXPIRE_MS
	drops[drop.id] = drop
	_broadcast(_drop_packet(drop, DropPackets.ENTER_NEW, from_x, from_y, delay_ms))
	return drop


## The friendly-mob-damaged request (mobs.md 16f-16g): the sender controls the victim, a friendly mob; the attacker
## is another, non-friendly mob of this map; both are alive, and the victim's last accepted hit is at least
## [constant MOB_HIT_INTERVAL_MS] old. The server rolls the damage ([method roll_mob_hit]) and answers the map with
## the damage message carrying the victim's HP; at 0 HP it dies like any mob (no EXP, no drops).
func handle_mob_hit_by_mob(session: ClientSession, message: Dictionary) -> void:
	var victim: ServerMob = mobs.get(int(message.get("victim_id", 0)))
	var attacker: ServerMob = mobs.get(int(message.get("attacker_id", 0)))
	if victim == null or attacker == null or victim == attacker or victim.controller != session:
		return
	if not victim.data.is_friendly() or attacker.data.is_friendly() or victim.hp <= 0 or attacker.hp <= 0:
		return
	var now: int = _server.now_ms
	if _mob_hit_ms.has(victim.id) and now - _mob_hit_ms[victim.id] < MOB_HIT_INTERVAL_MS:
		return
	_mob_hit_ms[victim.id] = now
	var damage: int = roll_mob_hit(victim, _server.random)
	victim.hp = maxi(victim.hp - damage, 0)
	_broadcast(MobPackets.friendly_mob_damaged(victim.id, MobPackets.DAMAGE_SHOWN, damage, victim.hp, victim.max_hp))
	_server.party_quests.on_friendly_mob_damaged(self, victim)
	if victim.hp <= 0:
		kill_friendly_mob(victim)


## A mob's damage on friendly mob [param victim]. A stand-in (L): CW's formula isn't in the client; this is the v83
## emulators' rand(0 .. (maxHP / 13 + PAD × 10) × 2 + 500 − 1) / 10 with the victim's stats (0-126 for the Moon
## Bunny; mobs.md 16g, the friendly-mob note's 3.5).
static func roll_mob_hit(victim: ServerMob, random: RandomNumberGenerator) -> int:
	@warning_ignore("integer_division")
	var top: int = (victim.max_hp / 13 + int(victim.data.get_info("PADamage", 0)) * 10) * 2 + 500
	@warning_ignore("integer_division")
	return random.randi_range(0, top - 1) / 10


## Friendly mob [param mob] is dead (mobs.md 16j): the normal death message, no EXP or drops; a party quest hears
## of it.
func kill_friendly_mob(mob: ServerMob) -> void:
	if not mobs.has(mob.id):
		return
	mobs.erase(mob.id)
	_mob_hit_ms.erase(mob.id)
	_broadcast(MobPackets.mob_leave_field(mob.id, MobPackets.DEAD_KILLED))
	_free_point(mob)
	_server.party_quests.on_friendly_mob_killed(self, mob)


## Refills the timed spawn points ("mobTime" > 0) whose delay is over now, without waiting for the next spawn check:
## a party quest stage's mobs come back after their own short delay.
func fill_timed_points(now_ms: int) -> void:
	for point: SpawnPoint in points:
		if point.is_timed() and point.mob_id == 0 and now_ms - point.ready_ms >= 0:
			_spawn_at(point)


func _reactor_enter_packet(reactor: Dictionary) -> Dictionary:
	return ReactorPackets.reactor_enter(
		reactor["object_id"],
		(reactor["template"] as ReactorTemplate).id,
		reactor["state"],
		reactor["x"],
		reactor["y"],
		reactor["flipped"],
	)


## [param mob]'s running temporary stats as a stat set with their time left, {} for none.
func _current_mob_stats(mob: ServerMob) -> Dictionary:
	var temporary: TemporaryStats = mob.temporary
	if temporary.regular.is_empty() and temporary.indie.is_empty():
		return { }
	var regular: Dictionary = { }
	for stat: int in temporary.regular:
		var entry: Array = temporary.regular[stat]
		regular[stat] = [int(entry[0]), int(entry[1]), maxi(int(entry[2]) - _server.now_ms, 0)]
	var indie: Dictionary = { }
	for stat: int in temporary.indie:
		var reasons: Dictionary = { }
		for reason: int in temporary.indie[stat]:
			var entry: Array = temporary.indie[stat][reason]
			reasons[reason] = [int(entry[0]), 0, maxi(int(entry[1]) - _server.now_ms, 0)]
		indie[stat] = reasons
	return MobPackets.mob_stat_set(mob.id, regular, indie, temporary.extras.duplicate())


func _enter_packet(mob: ServerMob, appear_type: int) -> Dictionary:
	var point: SpawnPoint = points[mob.spawn_point] if mob.spawn_point >= 0 else null
	return MobPackets.mob_enter_field(
		mob.id,
		mob.data.id,
		mob.x,
		mob.y,
		mob.foothold_id,
		mob.facing_right,
		point.life.x if point != null else 0,
		point.life.cy if point != null else 0,
		point.life.foothold_id if point != null else 0,
		appear_type,
		mob.hp,
		mob.appear_option,
	)


func _drop_packet(drop: ServerDrop, enter_type: int, from_x: int, from_y: int, delay_ms: int) -> Dictionary:
	return DropPackets.drop_enter_field(
		enter_type,
		drop.id,
		drop.item_id,
		drop.meso,
		drop.owner_id,
		drop.own_type,
		drop.x,
		drop.y,
		drop.source_id,
		from_x,
		from_y,
		delay_ms,
		drop.rights.to_message(0 if drop.rights.priority_over else maxi(drop.priority_end_ms - _server.now_ms, 1)),
	)


## A skill hit [param mob]: sets the stats the skill puts on the mobs it hits for its "time" (Disorder's extra is
## the caster's character id) and tells the field (skills.md 24, 50).
func _debuff(mob: ServerMob, skill_id: int, skill_level: int, session: ClientSession) -> void:
	var stolen: bool = mob.stolen
	var landed: Array = MobDebuffs.apply(mob, skill_id, skill_level, session, _server.now_ms)
	if mob.stolen and not stolen:
		_drop_stolen(mob, session.character)
	if (
		not (landed[0] as Dictionary).is_empty() or not (landed[1] as Dictionary).is_empty()
		or not (landed[3] as Array).is_empty()
	):
		_broadcast(MobPackets.mob_stat_set(mob.id, landed[0], landed[1], landed[2], landed[3]))
	var skill: SkillData = Assets.skill(skill_id)
	var caster_id: int = session.character.id
	if skill == null or not TemporaryStats.MOB_SKILL_STATS.has(skill_id):
		return
	var duration: int = skill.get_value(skill_level, "time") * 1000
	var end: int = _server.now_ms + duration
	var regular: Dictionary = { }
	var indie: Dictionary = { }
	var extras: Dictionary = { }
	var values: Dictionary[int, int] = TemporaryStats.get_skill_values(
		skill,
		skill_level,
		TemporaryStats.MOB_SKILL_STATS,
	)
	for stat: int in values:
		var extra: int = caster_id if stat == TemporaryStats.MOB_DISORDER else 0
		mob.temporary.set_stat(stat, values[stat], skill_id, end, extra)
		if mob.temporary.is_indie(stat):
			indie[stat] = { skill_id: [values[stat], 0, duration] }
		else:
			regular[stat] = [values[stat], skill_id, duration]
			if extra != 0:
				extras[stat] = extra
	_broadcast(MobPackets.mob_stat_set(mob.id, regular, indie, extras))


## Removes [param mob] quietly (no EXP or drops): a house's training dummy when its furniture moves.
func remove_mob(mob: ServerMob) -> void:
	if not mobs.has(mob.id):
		return
	mobs.erase(mob.id)
	if mob.controller != null:
		mob.controller.send_to_client(MobPackets.mob_change_controller(mob.id, MobPackets.CONTROL_RELEASE))
	_broadcast(MobPackets.mob_leave_field(mob.id, MobPackets.DEAD_REMOVED))


## Removes the mobs whose "removeAfter" ran out (mobs.md Data: Orange Slime's 180 s): they leave with the removal
## type (0), without EXP or drops, and free their spawn point like a death.
func _remove_timed_out(now_ms: int) -> void:
	for mob: ServerMob in mobs.values().duplicate():
		if mob.remove_at_ms < 0 or now_ms - mob.remove_at_ms < 0:
			continue
		mobs.erase(mob.id)
		# A quiet removal keeps a controlled mob until its control is released (mobs.md 25): release it first.
		if mob.controller != null:
			mob.controller.send_to_client(MobPackets.mob_change_controller(mob.id, MobPackets.CONTROL_RELEASE))
		_broadcast(MobPackets.mob_leave_field(mob.id, MobPackets.DEAD_REMOVED))
		_free_point(mob)


## Frees [param mob]'s spawn point (if it had one): it refills after its "mobTime" (a timed point) or the ordinary
## cooldown.
func _free_point(mob: ServerMob) -> void:
	if mob.spawn_point < 0:
		return
	var point: SpawnPoint = points[mob.spawn_point]
	point.mob_id = 0
	var cooldown: int = point.life.respawn_time * 1000 if point.is_timed() else POINT_COOLDOWN_MS
	var override: int = get_respawn_override()
	if override >= 0:
		cooldown = override
	point.ready_ms = _server.now_ms + cooldown


## The respawn time an admin on this map set in the dev tools (ms; the shortest when several did), -1 for none.
func get_respawn_override() -> int:
	var shortest: int = -1
	for session: ClientSession in sessions:
		if (
			session.character != null and session.character.dev.respawn_ms >= 0
			and (shortest < 0 or session.character.dev.respawn_ms < shortest)
		):
			shortest = session.character.dev.respawn_ms
	return shortest


## Deals the DoT ticks that are due (buffs.md 26): each its damage, credited to its caster; a mob it kills dies.
func _tick_dots(now_ms: int) -> void:
	for mob: ServerMob in mobs.values().duplicate():
		for key: Vector2i in mob.dots.keys():
			var dot: Dictionary = mob.dots[key]
			if now_ms < int(dot["next_ms"]):
				continue
			var caster: ClientSession = dot["session"]
			# A caster who left the map takes the DoT along (assumed); the clients stop showing it.
			if not caster in sessions:
				mob.dots.erase(key)
				_broadcast(MobPackets.mob_stat_reset(mob.id, { }, [[key.x, key.y]]))
				continue
			dot["ticks"] = int(dot["ticks"]) - 1
			dot["next_ms"] = int(dot["next_ms"]) + int(dot["interval_ms"])
			if int(dot["ticks"]) <= 0:
				mob.dots.erase(key)
			if mob.damage(int(dot["damage"]), caster.character.id) and mobs.has(mob.id):
				kill(mob, caster, 0)
				break


## Shows field effect [param subtype] ([constant FieldEffectPackets.SUMMON] …) with [param fields] to everyone in
## the map (scripts call this; field.md "Field effects and KPQ" 1).
func field_effect(subtype: int, fields: Dictionary = { }) -> void:
	_broadcast(FieldEffectPackets.field_effect(subtype, fields))


## The local character's movement path: its last element is where the character is now; the path goes to the
## others in the map to play back (movement.md "Client and server").
func handle_user_move(session: ClientSession, message: Dictionary) -> void:
	var sent: Variant = message.get("path", [])
	if not sent is Array or (sent as Array).is_empty():
		return
	var path: Array = sent
	var last: MovePath.Element = MovePath.Element.from_array(path[-1])
	var character: ServerCharacter = session.character
	character.x = last.x
	character.y = last.y
	character.action = last.action
	character.foothold = last.foothold
	broadcast_others(session, UserPackets.user_moved(character.id, path))
	_rescue_fall(session)


## A character reported past the map's bottom (field.md "Portals and map transfer" 12): to the nearest spawn point
## (the clone's choice), again at most every [constant FALL_RESEND_MS] while it stays down (a move the client's
## lockout refused). The one who fell sees the map come back behind a fade rather than a teleport (the project
## owner's choice over the spec's teleport, which is unverified); the others only see the move.
func _rescue_fall(session: ClientSession) -> void:
	var character: ServerCharacter = session.character
	if space == null or character.y <= space.bottom + FALL_MARGIN:
		return
	if _server.now_ms < int(_fall_sent_ms.get(session, -FALL_RESEND_MS)) + FALL_RESEND_MS:
		return
	var nearest: PortalData = find_nearest_spawn(data, Vector2i(character.x, character.y))
	if nearest == null:
		return
	_fall_sent_ms[session] = _server.now_ms
	character.x = nearest.x
	character.y = nearest.y
	session.send_to_client(TransferPackets.position_teleport(nearest.x, nearest.y, true))


## The spawn point of [param map] nearest to [param at], or null when the map has none. The fall rescue and the way
## back from the Cash Shop both land on it.
static func find_nearest_spawn(map: MapData, at: Vector2i) -> PortalData:
	var nearest: PortalData = null
	var best: float = INF
	for portal: PortalData in map.portals:
		if portal.type != PortalList.Type.SPAWN:
			continue
		var distance: float = Vector2(portal.x - at.x, portal.y - at.y).length()
		if distance < best:
			best = distance
			nearest = portal
	return nearest


## Sends [param message] to everyone in the map but [param session].
## Relays the stats others can see from [param message], a stat set or reset just sent to [param session]: a set
## sends n and the reason; a reset only the stats now gone from the character.
func relay_temporary_stats(session: ClientSession, message: Dictionary) -> void:
	var temporary: TemporaryStats = session.character.stats.temporary
	if int(message["op"]) == Packet.TEMPORARY_STAT_SET:
		var shown: Dictionary = { }
		for stat: int in message["regular"]:
			if stat in UserPackets.REMOTE_TEMPORARY_STATS:
				var entry: Array = message["regular"][stat]
				shown[stat] = [int(entry[0]), int(entry[1])]
		if not shown.is_empty():
			broadcast_others(session, UserPackets.user_temporary_set(session.character.id, shown))
		return
	var gone: Array = []
	for stat: int in message["stats"]:
		if stat in UserPackets.REMOTE_TEMPORARY_STATS and not temporary.has_stat(stat):
			gone.append(stat)
	if not gone.is_empty():
		broadcast_others(session, UserPackets.user_temporary_reset(session.character.id, gone))


## The others see a level up and a job change (remote-players.md 4-5), whatever raised it: each character's level
## and job are compared with what was last relayed, once per tick. The character itself is asked for an auto
## screenshot (ui-windows.md 73b), timed to the effect's frame live shots show.
func _relay_growth() -> void:
	for session: ClientSession in sessions:
		var stats: CharacterStats = session.character.stats
		var relayed: Array = _relayed_growth.get(session, [stats.level, stats.job])
		if stats.level > int(relayed[0]):
			session.send_to_client(CharacterPackets.auto_screenshot(LEVEL_UP_SHOT_MS))
		elif stats.job != int(relayed[1]):
			session.send_to_client(CharacterPackets.auto_screenshot(JOB_CHANGED_SHOT_MS))
		if stats.level > int(relayed[0]):
			broadcast_others(
				session,
				RemoteEffectPackets.user_effect_remote(session.character.id, RemoteEffectPackets.LEVEL_UP),
			)
		if stats.job != int(relayed[1]):
			broadcast_others(
				session,
				RemoteEffectPackets.user_effect_remote(
					session.character.id,
					RemoteEffectPackets.JOB_CHANGED,
					{ "job": stats.job },
				),
			)
		# The party tab shows each member's level and job.
		if (stats.level != int(relayed[0]) or stats.job != int(relayed[1])) and _server.world != null:
			_server.world.parties.on_growth(session)
		_relayed_growth[session] = [stats.level, stats.job]


## Sends [param message] to everyone in the map.
func broadcast(message: Dictionary) -> void:
	_broadcast(message)


func broadcast_others(session: ClientSession, message: Dictionary) -> void:
	for other: ClientSession in sessions:
		if other != session:
			other.send_to_client(message)


func _broadcast(message: Dictionary) -> void:
	for session: ClientSession in sessions:
		session.send_to_client(message)
