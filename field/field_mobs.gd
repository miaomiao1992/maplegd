## The map's mobs as the server sends them (mobs.md): spawning (regenerating, revived after their parent's death,
## summoned with their effect), control, the relayed moves and attack answers, damage, skills, stats and DoTs, the
## HP indicator, and death. [member Field.mobs] stays the list the field ticks (in [method Field._on_tick], which
## also calls [method release_summons]).
class_name FieldMobs
extends FieldClient

## The mobs on the map by their object id, and the killed ones still playing their death.
var by_id: Dictionary[int, Mob] = { }
var dying: Dictionary[int, Mob] = { }
## Revived mobs waiting for their parent's death to end, by the parent's object id.
var _revive_waiting: Dictionary[int, Array] = { }
## Summoned mobs waiting: [mob, the effect (null once started), field time the effect starts, time the mob appears].
var _summon_waiting: Array[Array] = []


func register(router: MessageRouter) -> void:
	router.on(Packet.MOB_ENTER_FIELD, _on_mob_entered)
	router.on(Packet.MOB_LEAVE_FIELD, _on_mob_leave_field)
	router.on(Packet.MOB_DAMAGED, _on_mob_damaged)
	router.on(Packet.MOB_AFFECTED, _on_mob_affected)
	router.on(Packet.MOB_CHANGE_CONTROLLER, _on_mob_change_controller)
	router.on(Packet.MOB_MOVED, _on_mob_moved)
	router.on(Packet.MOB_CTRL_ACK, _on_mob_ctrl_ack)
	router.on(Packet.MOB_PUSHED, _on_mob_pushed)
	router.on(Packet.MOB_STAT_SET, _on_mob_stat_set)
	router.on(Packet.MOB_STAT_RESET, _on_mob_stat_reset)
	router.on(Packet.MOB_HP_INDICATOR, _on_mob_hp_indicator)


## A map change: the mobs by id, the dying, reviving and summoned ones go with the map.
func on_map_left() -> void:
	by_id.clear()
	dying.clear()
	_revive_waiting.clear()
	_summon_waiting.clear()


func on_mob_died(mob: Mob) -> void:
	dying.erase(mob.object_id)
	for child: Mob in _revive_waiting.get(mob.object_id, []):
		if is_instance_valid(child):
			child.reveal()
	_revive_waiting.erase(mob.object_id)
	field.mobs.erase(mob)
	mob.queue_free()


## A mob entered the map (MOB_ENTER_FIELD): it spawns where the server says, its spawn point being its home.
func _on_mob_entered(message: Dictionary) -> void:
	var mob: Mob = Assets.instantiate_mob(int(message["template_id"]))
	if mob == null:
		push_warning("Mob %d has not been converted." % int(message["template_id"]))
		return
	var foothold: Foothold = field.space.get_foothold(int(message["foothold_id"]))
	field.get_life_container(foothold.layer if foothold != null else 0).add_child(mob)
	mob.object_id = int(message["id"])
	mob.send_message = field.connection.send
	# The server says separately whether this client controls it.
	mob.controlled = false
	mob.spawn(
		mob.get_template(),
		field.space,
		int(message["x"]),
		foothold,
		bool(message["facing_right"]),
		int(message["y"]),
		Vector2i(int(message["home_x"]), int(message["home_y"])),
		field.space.get_foothold(int(message["home_foothold_id"])),
	)
	field.add_mob(mob)
	by_id[mob.object_id] = mob
	var parent_id: int = int(message.get("option", 0))
	if int(message["appear_type"]) == MobPackets.APPEAR_REGEN:
		# No live mob has a "regen" object, so a regenerating mob just fades in (mobs.md 3); −1 shows at once.
		mob.fade_in()
	elif int(message["appear_type"]) == MobPackets.APPEAR_REVIVED and by_id.has(parent_id):
		mob.hold()
		(_revive_waiting.get_or_add(parent_id, []) as Array).append(mob)
	elif int(message["appear_type"]) >= 0:
		_summon(mob, int(message["appear_type"]), int(message.get("option", 0)))


## A summoned mob (appear type ≥ 0; mobs.md 3, lifecycle_mob.md): Effect/Summon.img/<type> starts option ms
## after the spawn, once, unflipped, at the spawn point and just in front of the mob (like its hit effects); the mob
## stays hidden, harmless, untargetable and still until option + the effect's "delay" ms, then shows at full
## opacity at once (with no delay it shows as the effect starts). The effect's sound (Sound/Summon.img/<type>) is
## missing for every live summon type.
func _summon(mob: Mob, effect_type: int, option: int) -> void:
	var effects: SpriteAnimationSetData = Assets.effect(FieldEffectsClient.SUMMON_EFFECT)
	var effect: SpriteAnimationData = effects.get_animation(str(effect_type)) if effects != null else null
	var delay: int = int(effect.properties.get("delay", 0)) if effect != null else 0
	if option + delay > 0:
		mob.hold()
	_summon_waiting.append([mob, effect, field.time_ms + option, field.time_ms + option + delay])
	release_summons()


## Starts the summon effects and shows the summoned mobs whose time has come.
func release_summons() -> void:
	for entry: Array in _summon_waiting.duplicate():
		var mob: Mob = entry[0] if is_instance_valid(entry[0]) else null
		if mob == null:
			_summon_waiting.erase(entry)
			continue
		if entry[1] != null and field.time_ms >= int(entry[2]):
			var effect: OneShotEffect = OneShotEffect.play(mob.get_parent(), entry[1], Vector2(mob.shown_position))
			if effect != null:
				effect.set_meta(LifeDrawOrder.OWNER_META, mob)
				effect.set_meta(LifeDrawOrder.SIDE_META, 1)
			entry[1] = null
		if field.time_ms >= int(entry[3]):
			mob.appear()
		if entry[1] == null and field.time_ms >= int(entry[3]):
			_summon_waiting.erase(entry)


func _on_mob_leave_field(message: Dictionary) -> void:
	var mob: Mob = by_id.get(int(message["id"]))
	by_id.erase(int(message["id"]))
	if mob == null:
		return
	if int(message["dead_type"]) == MobPackets.DEAD_KILLED:
		dying[mob.object_id] = mob
		mob.kill()
	else:
		on_mob_died(mob)


func _on_mob_damaged(message: Dictionary) -> void:
	var damaged: Mob = by_id.get(int(message["id"]))
	if damaged == null:
		return
	# A friendly mob's damage carries its HP and max HP (mobs.md 16g).
	if message.has("max_hp"):
		damaged.show_friendly_damage(
			int(message.get("type", MobPackets.DAMAGE_SHOWN)),
			int(message["damage"]),
			int(message.get("hp", 0)),
			int(message["max_hp"]),
		)
	else:
		damaged.show_server_damage(int(message["damage"]))


func _on_mob_affected(message: Dictionary) -> void:
	var affected: Mob = by_id.get(int(message["id"]))
	if affected != null:
		affected.play_mob_skill_once(int(message["reason"]))


func _on_mob_change_controller(message: Dictionary) -> void:
	var mob: Mob = by_id.get(int(message["id"]))
	if mob == null:
		return
	mob.set_controlled(int(message["level"]) != MobPackets.CONTROL_RELEASE)
	# Control level 2 makes the mob chase the character at once (it attacks on sight).
	if field.player != null and int(message["level"]) == MobPackets.CONTROL_CHASE:
		mob.provoke(field.player)


func _on_mob_moved(message: Dictionary) -> void:
	var mob: Mob = by_id.get(int(message["id"]))
	if mob != null and not mob.controlled:
		mob.receive_move(int(message["action"]), message["path"])


func _on_mob_ctrl_ack(message: Dictionary) -> void:
	var mob: Mob = by_id.get(int(message["id"]))
	if mob != null:
		mob.receive_answer(
			bool(message["attack_allowed"]),
			int(message["mp"]),
			int(message["skill_id"]),
			int(message["skill_level"]),
		)


## Another client's push relayed to this one, the mob's controller (MOB_PUSHED; mobs.md 11b).
func _on_mob_pushed(message: Dictionary) -> void:
	var mob: Mob = by_id.get(int(message["id"]))
	if mob != null:
		mob.receive_push(int(message["type"]), int(message["direction"]), int(message["x"]), field.player)


func _on_mob_stat_set(message: Dictionary) -> void:
	var mob: Mob = by_id.get(int(message["id"]))
	if mob != null:
		field.character_client.set_stats(mob.temporary, message)
		mob.refresh_stat_effects()
		mob.add_dots(message.get("dots", []), field.time_ms)


func _on_mob_stat_reset(message: Dictionary) -> void:
	var mob: Mob = by_id.get(int(message["id"]))
	if mob != null:
		for stat: int in message["stats"]:
			for reason: int in message["stats"][stat]:
				mob.temporary.reset_stat(stat, reason)
		mob.remove_dots(message.get("dots", []))
		mob.refresh_stat_effects()


func _on_mob_hp_indicator(message: Dictionary) -> void:
	var mob: Mob = by_id.get(int(message["id"]))
	if mob != null:
		mob.show_hp_indicator(int(message["percent"]))
