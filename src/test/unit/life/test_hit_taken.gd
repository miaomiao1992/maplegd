## DamageFormulas on the character's side: roll_hit_taken (avoid roll, guard, CW vs v83 damage
## spread, defense, the mob's attack-up lists), Invincible's touch reduction and what Bless absorbs.
extends "res://test/fixtures/cw_test.gd"

const Helpers: GDScript = preload("res://test/unit/life/life_helpers.gd")
const INVINCIBLE: int = 2301002
const SEEDS: int = 200


func after_each() -> void:
	ClientRules.client = ClientRules.Client.CLASSIC_WORLD


func _random(seed_value: int) -> CRand32:
	return CRand32.new(seed_value * 7919, seed_value * 104729 + 1, seed_value * 1299709 + 2)


func _target(level: int = 10, defense: int = 0) -> CharacterStats:
	var stats := CharacterStats.new()
	stats.level = level
	stats.physical_defense = defense
	stats.magic_defense = defense
	stats.avoidability = 0
	stats.shield_defense = 0
	return stats


## A mob that always lands its touches (accuracy far over any avoid).
func _sure_mob(attack: int = 100) -> MobData:
	return Helpers.make_mob({ "level": 10, "acc": 9999, "PADamage": attack })


func _magic_attack(damage: int) -> MobAttackData:
	var attack := MobAttackData.new()
	attack.magic = true
	attack.magic_damage = damage
	return attack


func _physical_attack(damage: int) -> MobAttackData:
	var attack := MobAttackData.new()
	attack.physical_damage = damage
	return attack


func _seeded() -> CRand32:
	return CRand32.new(0x12345678, 0x9ABCDEF0, 0x0FEDCBA9)


## Worked by hand from the seed's first draw: raw = (1.2 + 0.2u) × 100, taken = raw × (1 − D / (D +
## 300 + 2 raw)) − (D / 25 + level / 10).
func test_explicit_touch_damage() -> void:
	assert_eq(
		DamageFormulas.roll_hit_taken(_target(), _sure_mob(), null, _seeded()),
		[DamageFormulas.Result.HIT, 128],
	)
	assert_eq(
		DamageFormulas.roll_hit_taken(_target(10, 100), _sure_mob(), null, _seeded()),
		[DamageFormulas.Result.HIT, 104],
	)
	assert_eq(
		DamageFormulas.roll_hit_taken(_target(35, 40), _sure_mob(), null, _seeded()),
		[DamageFormulas.Result.HIT, 115],
	)


func test_takes_eight_draws() -> void:
	var used: CRand32 = _random(5)
	var twin: CRand32 = _random(5)
	DamageFormulas.roll_hit_taken(_target(), _sure_mob(), null, used)
	for index: int in DamageFormulas.DRAWS_PER_HIT_TAKEN:
		twin.next()
	assert_eq(used.next(), twin.next())


## CW since 2026-10-21: raw = attack × (1.2 + 0.2u); taken (no defense, level 10) = raw − 1, in
## 119..138.
func test_classic_world_spread_is_narrow() -> void:
	var values: Array[int] = []
	for seed_value: int in SEEDS:
		var result: Array = DamageFormulas.roll_hit_taken(
			_target(),
			_sure_mob(),
			_magic_attack(100),
			_random(seed_value),
		)
		assert_eq(result[0], DamageFormulas.Result.HIT)
		values.append(int(result[1]))
	assert_between(values.min(), 119, 122)
	assert_between(values.max(), 136, 138)


## v83 (and CW before the patch): raw = attack × (1.1 + 0.4u), 109..148.
func test_v83_spread_is_wide() -> void:
	ClientRules.client = ClientRules.Client.V83
	var values: Array[int] = []
	for seed_value: int in SEEDS:
		values.append(
			int(
				DamageFormulas.roll_hit_taken(
					_target(),
					_sure_mob(),
					_magic_attack(100),
					_random(seed_value),
				)[1]
			)
		)
	assert_between(values.min(), 109, 115)
	assert_between(values.max(), 143, 148)


## Magic attacks skip the avoid roll and the guard: they always hit.
func test_magic_attacks_always_hit() -> void:
	var stats: CharacterStats = _target()
	stats.avoidability = 9999
	stats.shield_defense = 100000
	var mob: MobData = Helpers.make_mob({ "level": 10, "acc": 1 })
	for seed_value: int in 50:
		assert_eq(
			DamageFormulas.roll_hit_taken(stats, mob, _magic_attack(50), _random(seed_value))[0],
			DamageFormulas.Result.HIT,
		)


## A high avoid mostly misses, but 8 % of attacks land whatever the avoid (draw 3 < 0.08).
func test_avoid_roll_with_floor() -> void:
	var stats: CharacterStats = _target()
	stats.avoidability = 9999
	var mob: MobData = Helpers.make_mob({ "level": 10, "acc": 10, "PADamage": 50 })
	var hits: int = 0
	for seed_value: int in SEEDS:
		var result: Array = DamageFormulas.roll_hit_taken(stats, mob, null, _random(seed_value))
		if result[0] == DamageFormulas.Result.HIT:
			hits += 1
		else:
			assert_eq(result, [DamageFormulas.Result.MISS, 0])
	assert_between(hits, 5, 35)


## A worn shield guards a landed physical hit with max(0.05, shield / (shield + 500)).
func test_shield_guards() -> void:
	var stats: CharacterStats = _target()
	stats.shield_defense = 100000
	var guards: int = 0
	for seed_value: int in 50:
		var result: Array = DamageFormulas.roll_hit_taken(
			stats,
			_sure_mob(),
			null,
			_random(seed_value),
		)
		if result[0] == DamageFormulas.Result.GUARD:
			guards += 1
			assert_eq(result[1], 0)
	assert_gt(guards, 45)
	stats.shield_defense = 1
	guards = 0
	for seed_value: int in SEEDS:
		var result: Array = DamageFormulas.roll_hit_taken(
			stats,
			_sure_mob(),
			null,
			_random(seed_value),
		)
		if result[0] == DamageFormulas.Result.GUARD:
			guards += 1
	assert_between(guards, 1, 30)


func test_no_shield_never_guards() -> void:
	for seed_value: int in SEEDS:
		assert_eq(
			DamageFormulas.roll_hit_taken(_target(), _sure_mob(), null, _random(seed_value))[0],
			DamageFormulas.Result.HIT,
		)


func test_zero_attack_deals_one() -> void:
	assert_eq(
		DamageFormulas.roll_hit_taken(_target(50, 200), _sure_mob(0), null, _seeded()),
		[DamageFormulas.Result.HIT, 1],
	)


## The attack's own physical damage is used instead of the mob's PADamage.
func test_attack_uses_its_damage() -> void:
	var result: Array = DamageFormulas.roll_hit_taken(
		_target(),
		_sure_mob(5),
		_physical_attack(100),
		_seeded(),
	)
	assert_eq(result, [DamageFormulas.Result.HIT, 128])


## Mob attack-up: × (1 + IndiePADR / 100) + IndiePAD, physical only.
func test_mob_attack_up_lists() -> void:
	var mob_stats: TemporaryStats = TemporaryStats.for_mob()
	mob_stats.set_stat(TemporaryStats.MOB_INDIE_PADR, 100, 1, TemporaryStats.NO_END)
	var doubled: Array = DamageFormulas.roll_hit_taken(
		_target(),
		_sure_mob(50),
		null,
		_seeded(),
		mob_stats,
	)
	assert_eq(doubled, [DamageFormulas.Result.HIT, 128])
	mob_stats.reset_stat(TemporaryStats.MOB_INDIE_PADR, 1)
	mob_stats.set_stat(TemporaryStats.MOB_INDIE_PAD, 50, 2, TemporaryStats.NO_END)
	var flat: Array = DamageFormulas.roll_hit_taken(
		_target(),
		_sure_mob(50),
		null,
		_seeded(),
		mob_stats,
	)
	assert_eq(flat, [DamageFormulas.Result.HIT, 128])
	var magic: Array = DamageFormulas.roll_hit_taken(
		_target(),
		_sure_mob(),
		_magic_attack(50),
		_seeded(),
		mob_stats,
	)
	assert_eq(magic[1], 63)


## Invincible (Clerics 230-232) takes its x % off touches only.
func test_invincible_reduces_touches() -> void:
	var stats: CharacterStats = _target()
	stats.job = 230
	stats.temporary.set_stat(TemporaryStats.INVINCIBLE, 20, INVINCIBLE, TemporaryStats.NO_END)
	assert_eq(
		DamageFormulas.roll_hit_taken(stats, _sure_mob(), null, _seeded()),
		[DamageFormulas.Result.HIT, 102],
	)
	assert_eq(
		DamageFormulas.roll_hit_taken(stats, _sure_mob(), _physical_attack(100), _seeded()),
		[DamageFormulas.Result.HIT, 128],
	)


func test_invincible_rate() -> void:
	var stats: CharacterStats = _target()
	assert_eq(DamageFormulas.get_invincible_rate(stats), 0.0)
	stats.temporary.set_stat(TemporaryStats.INVINCIBLE, 1, INVINCIBLE, TemporaryStats.NO_END)
	stats.job = 231
	assert_almost_eq(DamageFormulas.get_invincible_rate(stats), 0.01, 1e-9)
	stats.temporary.set_stat(TemporaryStats.INVINCIBLE, 20, INVINCIBLE, TemporaryStats.NO_END)
	stats.job = 232
	assert_almost_eq(DamageFormulas.get_invincible_rate(stats), 0.2, 1e-9)
	# Other jobs (a Priest-less Wizard, a Fighter) get nothing from it.
	for job: int in [200, 210, 220, 110, 233]:
		stats.job = job
		assert_eq(DamageFormulas.get_invincible_rate(stats), 0.0, "job %d" % job)


## Bless absorbs trunc(damage × y / 100) of its level, only when the stat's reason is Bless.
func test_bless_absorbed() -> void:
	var stats: CharacterStats = _target()
	assert_eq(DamageFormulas.get_bless_absorbed(stats, 100), 0)
	stats.temporary.set_stat(TemporaryStats.BLESS, 1, SkillData.BLESS, TemporaryStats.NO_END)
	assert_eq(DamageFormulas.get_bless_absorbed(stats, 100), 5)
	assert_eq(DamageFormulas.get_bless_absorbed(stats, 99), 4)
	stats.temporary.set_stat(TemporaryStats.BLESS, 20, SkillData.BLESS, TemporaryStats.NO_END)
	assert_eq(DamageFormulas.get_bless_absorbed(stats, 100), 15)
	stats.temporary.set_stat(TemporaryStats.BLESS, 20, -2022000, TemporaryStats.NO_END)
	assert_eq(DamageFormulas.get_bless_absorbed(stats, 100), 0)


func test_hit_taken_snapshot_table() -> void:
	var stats: CharacterStats = _target(30, 60)
	stats.avoidability = 40
	stats.shield_defense = 40
	var table: Dictionary = { }
	for client: ClientRules.Client in [ClientRules.Client.CLASSIC_WORLD, ClientRules.Client.V83]:
		ClientRules.client = client
		var rows: Array = []
		for mob_id: int in [2, 22, 35, 52, 700001]:
			var mob: MobData = Assets.mob(mob_id)
			var attacks: Array = [null]
			attacks.append_array(mob.attacks)
			for index: int in attacks.size():
				for seed_value: int in 6:
					var attack: MobAttackData = attacks[index] as MobAttackData
					rows.append(
						[
							mob_id,
							index,
							seed_value,
							DamageFormulas.roll_hit_taken(stats, mob, attack, _random(seed_value)),
						]
					)
		table[client] = rows
	assert_snapshot("life/hit_taken_table", table)
