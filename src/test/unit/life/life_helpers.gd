## Builders shared by the life tests: characters with set totals, worn equipment, synthetic mobs and
## skills, and plain views of damage lines for asserts and snapshots.
extends RefCounted


## A character with its base stats set (nothing computed yet).
static func make_stats(
	level: int,
	job: int,
	strength: int,
	dexterity: int,
	intelligence: int,
	luck: int,
) -> CharacterStats:
	var stats := CharacterStats.new()
	stats.level = level
	stats.job = job
	stats.strength = strength
	stats.dexterity = dexterity
	stats.intelligence = intelligence
	stats.luck = luck
	return stats


## A character whose combat totals are set by hand (no [method CharacterStats.compute]): the damage
## formulas read only these fields. Critical hits are off.
static func make_fighter(level: int, accuracy: int, weapon_attack: int) -> CharacterStats:
	var stats := CharacterStats.new()
	stats.level = level
	stats.job = 100
	stats.accuracy = accuracy
	stats.weapon_attack = weapon_attack
	stats.total_strength = 100
	stats.total_dexterity = 50
	stats.total_intelligence = 40
	stats.total_luck = 60
	stats.magic_attack = 80
	stats.attack_power = 0
	stats.weapon_mastery = 0
	stats.critical_rate = 0
	stats.critical_damage = CharacterStats.BASE_CRITICAL_DAMAGE
	stats.weapon_usable = true
	return stats


## Wears [param item_ids] (each in its own slot) and computes the totals as the server does.
static func wear(stats: CharacterStats, item_ids: Array) -> void:
	stats.compute_worn(make_tabs(item_ids))


## Inventory tabs with [param item_ids] worn (the Equip tab's negative slots).
static func make_tabs(item_ids: Array) -> Dictionary:
	var worn: Dictionary = { }
	for item_id: int in item_ids:
		worn[-EquipSlots.get_slot(item_id)] = [item_id, 1]
	return { ItemData.Tab.EQUIP: worn }


## A mob template with only [param info].
static func make_mob(info: Dictionary) -> MobData:
	var mob := MobData.new()
	mob.id = 9999999
	mob.info = info
	return mob


## A skill with [param properties] and one level of [param level_values].
static func make_skill(
	skill_id: int,
	properties: Dictionary,
	level_values: Dictionary,
) -> SkillData:
	var skill := SkillData.new()
	skill.id = skill_id
	skill.properties = properties
	skill.levels.append(level_values)
	return skill


## An avatar part with [param info] (for [method CharacterStats.compute]).
static func make_part(item_id: int, info: Dictionary) -> AvatarPartData:
	var part := AvatarPartData.new()
	part.id = item_id
	part.info = info
	return part


## Damage lines as [damage, critical] pairs.
static func lines_to_array(lines: Array[DamageFormulas.Line]) -> Array:
	var result: Array = []
	for line: DamageFormulas.Line in lines:
		result.append([line.damage, line.critical])
	return result


## The damage of each line.
static func damages(lines: Array[DamageFormulas.Line]) -> Array[int]:
	var result: Array[int] = []
	for line: DamageFormulas.Line in lines:
		result.append(line.damage)
	return result
