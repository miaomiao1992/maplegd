## How a character grows on level up, a server rule Classic World doesn't publish in the client: the values come
## from NiaMeowDB's leveling guides (docs/roadmap/cw-systems.md §3), so they are fan-documented, not traced.
##
## Max HP and MP rise by a fixed amount per level (no variance): Beginner rates up to level 10, then the job
## branch's. A level gives 5 AP; a Beginner gets 1 SP per level up to level 10 (9 in all), a job 3 per level
## within its range (1st job up to level 30, 2nd job up to 70).
class_name CharacterGrowth
extends RefCounted

## Max HP / MP gained per level by job branch (job % 1000 / 100): Beginner, Warrior, Magician, Bowman, Thief.
const HP_MP_PER_LEVEL: Dictionary = {
	0: [16, 12],
	1: [28, 12],
	2: [16, 22],
	3: [22, 17],
	4: [22, 17],
}
## Levels up to this use the Beginner rates whatever the job.
const BEGINNER_RATE_LEVEL: int = 10
const AP_PER_LEVEL: int = 5
const BEGINNER_SP_PER_LEVEL: int = 1
const BEGINNER_SP_LAST_LEVEL: int = 10
const JOB_SP_PER_LEVEL: int = 3
## The last level each job grade gains SP at: 1st job 30, 2nd job 70, 3rd job (unreleased) beyond.
const JOB_SP_LAST_LEVEL: Dictionary = {1: 30, 2: 70, 3: 200}
## The stats AP can go into (decomp/spec/characters.md "AP spending" 3).
const AP_STATS: Array[String] = ["strength", "dexterity", "intelligence", "luck", "max_hp", "max_mp"]
## Max HP / MP one AP gives by job branch, [low, high] inclusive. CW's server doesn't publish them
## (characters.md "Not settled"); these are the classic (v83 server) ranges.
const HP_PER_AP: Dictionary = {0: [8, 12], 1: [20, 24], 2: [6, 10], 3: [16, 20], 4: [16, 20]}
const MP_PER_AP: Dictionary = {0: [6, 8], 1: [2, 4], 2: [18, 20], 3: [10, 12], 4: [10, 12]}
## The highest each kind of stat goes (classic caps; assumed for CW).
const MAX_BASIC_STAT: int = 999
const MAX_HP_MP: int = 30000


## Raises [param stats] one level: max HP and MP grow (and refill), and AP and SP are added. Returns the names
## of the stats it changed.
static func level_up(stats: CharacterStats) -> Array[String]:
	stats.level += 1
	@warning_ignore("integer_division")
	var branch: int = stats.job % 1000 / 100 if stats.level > BEGINNER_RATE_LEVEL else 0
	var gains: Array = HP_MP_PER_LEVEL.get(branch, HP_MP_PER_LEVEL[0])
	stats.max_hp += int(gains[0])
	stats.max_mp += int(gains[1])
	stats.ap += AP_PER_LEVEL
	var changed: Array[String] = ["level", "max_hp", "max_mp", "ap"]
	var sp: int = get_sp_gain(stats.job, stats.level)
	if sp > 0:
		stats.sp[stats.job] = stats.sp.get(stats.job, 0) + sp
		changed.append("sp")
	return changed


## Spends [param amount] AP of [param stats] on [param stat] (one of [constant AP_STATS]). Refused (false, nothing
## changed) without that much AP, for an unknown stat, or past the stat's cap; a partly fitting amount is refused
## too. [param random] picks each AP's max HP / MP gain.
static func spend_ap(stats: CharacterStats, stat: String, amount: int, random: RandomNumberGenerator) -> bool:
	if stat not in AP_STATS or amount < 1 or amount > stats.ap:
		return false
	@warning_ignore("integer_division")
	var branch: int = stats.job % 1000 / 100
	if stat == "max_hp" or stat == "max_mp":
		var range_per_ap: Array = (HP_PER_AP if stat == "max_hp" else MP_PER_AP).get(branch, HP_PER_AP[0] \
				if stat == "max_hp" else MP_PER_AP[0])
		var value: int = int(stats.get(stat))
		if value >= MAX_HP_MP:
			return false
		for i: int in amount:
			value += random.randi_range(int(range_per_ap[0]), int(range_per_ap[1]))
		stats.set(stat, mini(value, MAX_HP_MP))
	else:
		if int(stats.get(stat)) + amount > MAX_BASIC_STAT:
			return false
		stats.set(stat, int(stats.get(stat)) + amount)
	stats.ap -= amount
	return true


## The SP job [param job] gains on reaching [param level].
static func get_sp_gain(job: int, level: int) -> int:
	if job == 0:
		return BEGINNER_SP_PER_LEVEL if level <= BEGINNER_SP_LAST_LEVEL else 0
	# 100 is 1st job, 110 2nd, 111 3rd.
	var grade: int = 1 if job % 100 == 0 else 2 + job % 10
	return JOB_SP_PER_LEVEL if level <= int(JOB_SP_LAST_LEVEL.get(grade, 0)) else 0
