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


## The SP job [param job] gains on reaching [param level].
static func get_sp_gain(job: int, level: int) -> int:
	if job == 0:
		return BEGINNER_SP_PER_LEVEL if level <= BEGINNER_SP_LAST_LEVEL else 0
	# 100 is 1st job, 110 2nd, 111 3rd.
	var grade: int = 1 if job % 100 == 0 else 2 + job % 10
	return JOB_SP_PER_LEVEL if level <= int(JOB_SP_LAST_LEVEL.get(grade, 0)) else 0
