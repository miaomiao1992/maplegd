## The server's half of buffs (decomp/spec/buffs.md, skills.md "Skill → buff mapping"): it checks and applies buff
## skill uses, keeps every timer, resets stats on expiry and cancel, runs server cooldowns and Recovery's healing.
## The client never sets or removes a stat itself.
class_name ServerBuffs
extends RefCounted

## Recovery: heals its "x" HP every this long while it lasts (assumed from its text, "Recover HP 72 in 30 sec" at
## x 12: six ticks; the heal is the server's, buffs.md "Not settled").
const RECOVERY: int = 1001
const RECOVERY_TICK_MS: int = 5000
const POISON_TICK_MS: int = 1000


## A buff or toggle skill use (SKILL_USE): the skill must be a buff the character has at that level, the character
## alive, the skill off cooldown and the HP / MP cost affordable. A toggle that is on is canceled instead. The cost
## is spent, the stats set (and sent), the cooldown started, and HP / MP sent back as an exclusive stat change, which
## frees the client's request either way.
## Heal on the caster (skills.md 28; the amount is CW's server's and unpublished): assumed (M) its pool alone,
## t = 1 (no party yet), raised by Bless's x / 100 (buffs.md, Bless 115), with the heal number.
## The party members [param mask] names (bits 5..0 for slots 0-5; 0x80 without a party): those in the caster's
## field and alive (the client checked the box).
static func _get_party_targets(server: GameServer, session: ClientSession, mask: int) -> Array[ClientSession]:
	var found: Array[ClientSession] = []
	var party: ServerParty = server.world.parties.get_party(session.character.id) if server.world != null else null
	if party == null or mask & NO_PARTY_MASK:
		return found
	for slot: int in party.member_ids.size():
		if not mask & (1 << (PARTY_SLOT_BITS - 1 - slot)):
			continue
		for other: ClientSession in server.world.parties.get_members_in_field(session):
			if other.character.id == party.member_ids[slot] and other.character.stats.hp > 0:
				found.append(other)
	return found


## Heal on [param target], cast by [param caster]: the pool for [param healed] members, each getting its share
## (combat.md "Heal vs undead": t counts the members healed; the per-member share pool / t is assumed).
static func _heal(caster: ClientSession, session: ClientSession, skill: SkillData, level: int, healed: int) -> void:
	var character: ServerCharacter = session.character
	var stats: CharacterStats = character.stats
	var caster_stats: CharacterStats = caster.character.stats
	var amount: float = DamageFormulas.get_heal_pool(
		caster_stats,
		skill,
		level,
		healed,
		randf_range(DamageFormulas.HEAL_ROLL_LOW, DamageFormulas.HEAL_ROLL_HIGH),
	) / float(healed)
	# Bless's heal bonus: x / 100 of the stat's level, when the caster's reason is Bless (buffs.md 6).
	if caster_stats.temporary.get_reason(TemporaryStats.BLESS) == SkillData.BLESS:
		var bless: SkillData = Assets.skill(SkillData.BLESS)
		amount *= 1.0 + bless.get_value(caster_stats.temporary.get_n(TemporaryStats.BLESS), "x") / 100.0
	var before: int = stats.hp
	stats.hp = mini(stats.hp + int(amount), character.get_max_hp())
	session.send_to_client(Packet.stat_changed(character.get_stat_values(["hp"])))
	if stats.hp > before:
		session.send_to_client(Packet.user_effect_heal(stats.hp - before))


## A party skill's mask without a party, and the number of slot bits (skills.md 19).
const NO_PARTY_MASK: int = Packet.NO_PARTY_MASK
const PARTY_SLOT_BITS: int = Packet.PARTY_SLOT_BITS


static func use_skill(server: GameServer, session: ClientSession, message: Dictionary) -> void:
	var character: ServerCharacter = session.character
	var stats: CharacterStats = character.stats
	var skill_id: int = int(message["skill_id"])
	var level: int = stats.get_skill_level(skill_id)
	var skill: SkillData = Assets.skill(skill_id) if level > 0 else null
	# Teleport goes through the skill-use request too: its MP is spent, nothing is set (skills.md 49).
	var movement: bool = skill_id in SkillData.TELEPORT_SKILLS or skill_id == SkillData.HEAL
	var refused: bool = (
		skill == null or stats.hp <= 0 or not (TemporaryStats.is_buff_skill(skill_id) or movement)
		or int(message["skill_level"]) != level or character.skill_cooldowns.has(skill_id)
	)
	var hp_cost: int = skill.get_value(level, "hpCon") if skill != null else 0
	var mp_cost: int = skill.get_value(level, "mpCon") if skill != null else 0
	refused = refused or (hp_cost > 0 and hp_cost >= stats.hp) or mp_cost > stats.mp
	if refused:
		GameServer.unlock(session)
		return
	if skill_id in TemporaryStats.TOGGLES and not stats.temporary.get_stats_of(skill_id).is_empty():
		cancel(session, skill_id)
		GameServer.unlock(session)
		return
	character.spend(hp_cost, mp_cost)
	character.last_active_ms = server.now_ms
	# The others see the use (user effect 1, remote-players.md 19); the caster draws its own.
	if session.field != null:
		session.field.broadcast_others(
			session,
			Packet.user_effect_remote(
				character.id,
				Packet.REMOTE_EFFECT_SKILL_USE,
				{ "skill_id": skill_id, "skill_level": level },
			),
		)
	# A party skill reaches the members its mask names too (skills.md 19), each seeing its "affected" art.
	var targets: Array[ClientSession] = [session]
	if skill.is_party_skill():
		targets.append_array(_get_party_targets(server, session, int(message.get("party_mask", 0))))
	for target: ClientSession in targets:
		if skill_id == SkillData.HEAL:
			_heal(session, target, skill, level, targets.size())
		elif not movement:
			set_skill_stats(server, target, skill, level)
		if target != session:
			target.send_to_client(Packet.user_effect_affected(skill_id))
			for other: ClientSession in target.field.sessions:
				if other != target and other != session:
					other.send_to_client(
						Packet.user_effect_remote(
							target.character.id,
							Packet.REMOTE_EFFECT_AFFECTED,
							{ "skill_id": skill_id },
						)
					)
	var cooltime: int = skill.get_value(level, "cooltimeMS")
	if cooltime > 0:
		character.skill_cooldowns[skill_id] = server.now_ms + cooltime
		session.send_to_client(Packet.skill_cooldown(skill_id, cooltime))
	session.send_to_client(Packet.stat_changed(character.get_stat_values(["hp", "mp"]), true))


## Kept for server_commands.gd and server_dev_tools.gd until they call [method set_skill_stats].
static func _set_skill_stats(server: GameServer, session: ClientSession, skill: SkillData, level: int) -> void:
	set_skill_stats(server, session, skill, level)


## Sets what [param skill] at [param level] gives for its "time" (none for toggles) and sends it.
static func set_skill_stats(server: GameServer, session: ClientSession, skill: SkillData, level: int) -> void:
	var temporary: TemporaryStats = session.character.stats.temporary
	var duration: int = (
		TemporaryStats.NO_END if skill.id in TemporaryStats.TOGGLES else skill.get_value(level, "time") * 1000
	)
	var end: int = TemporaryStats.NO_END if duration == TemporaryStats.NO_END else server.now_ms + duration
	var regular: Dictionary = { }
	var indie: Dictionary = { }
	var extras: Dictionary = { }
	var values: Dictionary[int, int] = TemporaryStats.get_skill_values(skill, level)
	for stat: int in values:
		var extra: int = skill.get_value(level, "speed") if stat == TemporaryStats.DARK_SIGHT else 0
		temporary.set_stat(stat, values[stat], skill.id, end, extra)
		if temporary.is_indie(stat):
			indie[stat] = { skill.id: [values[stat], 0, duration] }
		else:
			regular[stat] = [values[stat], skill.id, duration]
			if extra != 0:
				extras[stat] = extra
	if skill.id == RECOVERY:
		session.character.next_recovery_ms = server.now_ms + RECOVERY_TICK_MS
	session.send_to_client(Packet.temporary_stat_set(regular, indie, extras))


## A buff item was used: its stats for its "time" (ms), the reason −item id, replacing the same stats' older
## values (items.md "Using items" 5).
static func use_item(server: GameServer, session: ClientSession, item: ItemData) -> void:
	var temporary: TemporaryStats = session.character.stats.temporary
	var duration: int = TemporaryStats.get_item_duration(item)
	var regular: Dictionary = { }
	var indie: Dictionary = { }
	var values: Dictionary[int, int] = TemporaryStats.get_item_values(item)
	for stat: int in values:
		temporary.set_stat(stat, values[stat], -item.id, server.now_ms + duration)
		if temporary.is_indie(stat):
			indie[stat] = { -item.id: [values[stat], 0, duration] }
		else:
			regular[stat] = [values[stat], -item.id, duration]
	session.send_to_client(Packet.temporary_stat_set(regular, indie, { }))


## Removes every stat [param skill_id] holds (a cancel request or a toggle's second use) and sends the reset;
## nothing for a stat the character doesn't have (buffs.md "The server must").
static func cancel(session: ClientSession, skill_id: int) -> void:
	var temporary: TemporaryStats = session.character.stats.temporary
	var removed: Dictionary = { }
	for stat: int in temporary.get_stats_of(skill_id):
		if temporary.reset_stat(stat, skill_id):
			removed[stat] = [skill_id]
	if not removed.is_empty():
		session.send_to_client(Packet.temporary_stat_reset(removed))


## Removes every temporary stat the character has (death: CW clears them while dead, field.md 4-6) and sends the
## reset. Skill cooldowns stay.
static func reset_all(session: ClientSession) -> void:
	var temporary: TemporaryStats = session.character.stats.temporary
	var removed: Dictionary = { }
	for stat: int in temporary.regular:
		removed[stat] = [int(temporary.regular[stat][1])]
	for stat: int in temporary.indie:
		removed.get_or_add(stat, []).append_array(temporary.indie[stat].keys())
	temporary.clear()
	if not removed.is_empty():
		session.send_to_client(Packet.temporary_stat_reset(removed))


## Every update: resets the stats whose time is up, heals Recovery's ticks and ends the cooldowns that ran out.
static func tick(server: GameServer, session: ClientSession) -> void:
	var character: ServerCharacter = session.character
	var temporary: TemporaryStats = character.stats.temporary
	var removed: Dictionary = { }
	for entry: Array in temporary.get_expired(server.now_ms, TemporaryStats.SERVER_EXPIRY_MARGIN_MS):
		if temporary.reset_stat(int(entry[0]), int(entry[1])):
			removed.get_or_add(int(entry[0]), []).append(int(entry[1]))
	if not removed.is_empty():
		session.send_to_client(Packet.temporary_stat_reset(removed))
	_heal_recovery(server, session)
	_drain_poison(server, session)
	for skill_id: int in character.skill_cooldowns.keys():
		if server.now_ms >= character.skill_cooldowns[skill_id]:
			character.skill_cooldowns.erase(skill_id)
			session.send_to_client(Packet.skill_cooldown(skill_id, 0))


## Poison drains its n HP every [constant POISON_TICK_MS] while it lasts, never below 1 HP (buffs.md 9: "the server
## drains HP with ordinary HP updates"; the rate and the floor are the classic servers', assumed).
static func _drain_poison(server: GameServer, session: ClientSession) -> void:
	var character: ServerCharacter = session.character
	var temporary: TemporaryStats = character.stats.temporary
	if not temporary.has_stat(TemporaryStats.POISON) or character.stats.hp <= 1:
		character.next_poison_ms = server.now_ms + POISON_TICK_MS
		return
	if server.now_ms < character.next_poison_ms:
		return
	character.next_poison_ms = server.now_ms + POISON_TICK_MS
	character.stats.hp = maxi(character.stats.hp - temporary.get_n(TemporaryStats.POISON), 1)
	session.send_to_client(Packet.stat_changed(character.get_stat_values(["hp"])))


## Recovery heals its "x" HP each [constant RECOVERY_TICK_MS] while its stat lasts (alive, up to max HP), with the
## heal-number effect.
static func _heal_recovery(server: GameServer, session: ClientSession) -> void:
	var character: ServerCharacter = session.character
	var temporary: TemporaryStats = character.stats.temporary
	var entry: Array = temporary.regular.get(TemporaryStats.REGEN, [])
	if entry.is_empty() or int(entry[1]) != RECOVERY or server.now_ms < character.next_recovery_ms:
		return
	character.next_recovery_ms += RECOVERY_TICK_MS
	var stats: CharacterStats = character.stats
	if stats.hp <= 0 or stats.hp >= character.get_max_hp():
		return
	var healed: int = mini(int(entry[0]), character.get_max_hp() - stats.hp)
	stats.hp += healed
	session.send_to_client(Packet.user_effect_heal(healed))
	session.send_to_client(Packet.stat_changed(character.get_stat_values(["hp"])))


## Sends every stat the character has, with what is left of each: on the first map after connecting (buffs.md 16;
## the set is kept across ordinary map changes).
static func send_all(server: GameServer, session: ClientSession) -> void:
	var temporary: TemporaryStats = session.character.stats.temporary
	if temporary.regular.is_empty() and temporary.indie.is_empty():
		return
	var regular: Dictionary = { }
	for stat: int in temporary.regular:
		var entry: Array = temporary.regular[stat]
		regular[stat] = [entry[0], entry[1], _get_left(server, int(entry[2]))]
	var indie: Dictionary = { }
	for stat: int in temporary.indie:
		var entries: Dictionary = { }
		for reason: int in temporary.indie[stat]:
			var entry: Array = temporary.indie[stat][reason]
			entries[reason] = [entry[0], 0, _get_left(server, int(entry[1]))]
		indie[stat] = entries
	session.send_to_client(Packet.temporary_stat_set(regular, indie, temporary.extras.duplicate()))


static func _get_left(server: GameServer, end: int) -> int:
	return TemporaryStats.NO_END if end == TemporaryStats.NO_END else maxi(end - server.now_ms, 0)
