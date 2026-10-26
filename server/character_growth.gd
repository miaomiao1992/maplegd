## How a character grows on level up, a server rule Classic World doesn't publish in the client: the values come
## from NiaMeowDB's leveling guides (docs/roadmap/cw-systems.md §3), so they are fan-documented, not traced.
##
## Max HP and MP rise by a fixed amount per level (no variance): Beginner rates up to level 10, then the job
## branch's. A level gives 5 AP; a job gets 3 SP per level within its range (1st job up to level 30, 2nd job up
## to 70). Beginner SP isn't stored: the client computes it from the level ([method get_book_sp]), 9 at level 10.
class_name CharacterGrowth
extends RefCounted

## Max HP / MP gained per level by job branch (job % 1000 / 100): Beginner, Warrior, Magician, Bowman, Thief.
const HP_MP_PER_LEVEL: Dictionary = { 0: [16, 12], 1: [28, 12], 2: [16, 22], 3: [22, 17], 4: [22, 17] }
## Levels up to this use the Beginner rates whatever the job.
const BEGINNER_RATE_LEVEL: int = 10
const AP_PER_LEVEL: int = 5
## Beginner SP is computed, not stored (decomp/spec/characters.md "SP spending"): min(level, 10) − 1 less the
## levels of these three skills.
const BEGINNER_SP_LAST_LEVEL: int = 10
const BEGINNER_SKILLS: Array[int] = [1000, 1001, 1002]
const JOB_SP_PER_LEVEL: int = 3
## The last level each job grade gains SP at: 1st job 30, 2nd job 70, 3rd job (unreleased) beyond.
const JOB_SP_LAST_LEVEL: Dictionary = { 1: 30, 2: 70, 3: 200 }
## Max HP / MP a job advancement adds by job branch (500 points split by class; docs/roadmap/cw-systems.md §3).
const ADVANCEMENT_HP_MP: Dictionary = { 1: [350, 150], 2: [150, 350], 3: [250, 250], 4: [250, 250] }
## Job branches whose 2nd-job grant is rolled instead: [HP low, HP high, MP low, MP high], inclusive. A live
## Fighter (2026-10-26; Max HP Increase level 1 throughout) gained exactly +348 HP / +153 MP, which fits Nexon's
## 2nd-job ranges for non-magicians (v12 job2.s: random(300, 350) HP, random(150, 200) MP) and not a fixed +350 / +150.
const SECOND_JOB_ROLLS: Dictionary = { 1: [300, 350, 150, 200] }
## The level a 1st-job advancement needs (every class in CW, no stat requirement).
const FIRST_JOB_LEVEL: int = 10
## The level each job grade's SP counts from (its advancement level): 1st job 10, 2nd job 30.
const JOB_FIRST_LEVEL: Dictionary = { 1: 10, 2: 30 }
## SP a job advancement grants.
const ADVANCEMENT_SP: int = 1
## The stats AP can go into (decomp/spec/characters.md "AP spending" 3).
const AP_STATS: Array[String] = ["strength", "dexterity", "intelligence", "luck", "max_hp", "max_mp"]
## The four basic stats, and what an AP Reset leaves in each (the default 4 AP stay; SP 3583).
const BASIC_STATS: Array[String] = ["strength", "dexterity", "intelligence", "luck"]
const RESET_STAT_FLOOR: int = 4
## An AP Reset is refused with more AP than this above base.
const RESET_AP_LIMIT: int = 19980
## Max HP / MP one AP gives by job branch, [low, high] inclusive. CW's server doesn't publish them
## (characters.md "Not settled"); these are the classic (v83 server) ranges.
const HP_PER_AP: Dictionary = { 0: [8, 12], 1: [20, 24], 2: [6, 10], 3: [16, 20], 4: [16, 20] }
const MP_PER_AP: Dictionary = { 0: [6, 8], 1: [2, 4], 2: [18, 20], 3: [10, 12], 4: [10, 12] }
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


## Advances [param stats] to [param job], a 1st-job advance from Beginner or a 2nd-job one from the 1st job: the
## class's max HP / MP grant (500 points split by class, each advancement; a warrior's 2nd job rolls
## [constant SECOND_JOB_ROLLS] with [param random], or takes their highest values with [member
## ServerRules.randomize_hp_mp] off); from Beginner past level 10 also the
## difference between the job's and the Beginner's per-level rates for those levels (CW's max HP counts job rates
## from level 11 whenever the job came: a level 11 Warrior has 572 HP; 2nd-job branches keep their class's rates);
## the advancement SP plus the new job's SP for the levels it's late by (1st job from 10, 2nd from 30;
## cw-systems.md §3). The NPC script's change_job then refills HP / MP. Returns the changed stat names.
## Assumed (not traced): the catch-up for late advances, which follows the community formulas; v83 servers did the
## same for SP.
static func advance_job(stats: CharacterStats, job: int, random: RandomNumberGenerator = null) -> Array[String]:
	@warning_ignore("integer_division")
	var branch: int = job % 1000 / 100
	var grant: Array = ADVANCEMENT_HP_MP.get(branch, [0, 0])
	var hp_gain: int = int(grant[0])
	var mp_gain: int = int(grant[1])
	if get_job_grade(job) == 2 and SECOND_JOB_ROLLS.has(branch):
		var roll: Array = SECOND_JOB_ROLLS[branch]
		hp_gain = ServerRules.roll_hp_mp(random, int(roll[0]), int(roll[1]))
		mp_gain = ServerRules.roll_hp_mp(random, int(roll[2]), int(roll[3]))
	if stats.job % 1000 == 0:
		var levels_past: int = maxi(stats.level - BEGINNER_RATE_LEVEL, 0)
		var rates: Array = HP_MP_PER_LEVEL.get(branch, HP_MP_PER_LEVEL[0])
		var beginner: Array = HP_MP_PER_LEVEL[0]
		hp_gain += (int(rates[0]) - int(beginner[0])) * levels_past
		mp_gain += (int(rates[1]) - int(beginner[1])) * levels_past
	stats.max_hp = mini(stats.max_hp + hp_gain, MAX_HP_MP)
	stats.max_mp = mini(stats.max_mp + mp_gain, MAX_HP_MP)
	stats.job = job
	var grade: int = get_job_grade(job)
	var first_level: int = int(JOB_FIRST_LEVEL.get(grade, BEGINNER_RATE_LEVEL))
	var job_levels: int = maxi(mini(stats.level, int(JOB_SP_LAST_LEVEL.get(grade, 0))) - first_level, 0)
	stats.sp[job] = stats.sp.get(job, 0) + ADVANCEMENT_SP + JOB_SP_PER_LEVEL * job_levels
	return ["job", "max_hp", "max_mp", "sp"]


## [param job]'s grade: 0 for a Beginner, 1 for a 1st job (x00), 2 + job % 10 from the 2nd job (x10 → 2).
static func get_job_grade(job: int) -> int:
	if job % 1000 == 0:
		return 0
	return 1 if job % 100 == 0 else 2 + job % 10


## Spends [param amount] AP of [param stats] on [param stat] (one of [constant AP_STATS]). Refused (false, nothing
## changed) without that much AP, for an unknown stat, or past the stat's cap; a partly fitting amount is refused
## too. [param random] picks each AP's max HP / MP gain (the range's highest with [member
## ServerRules.randomize_hp_mp] off).
static func spend_ap(stats: CharacterStats, stat: String, amount: int, random: RandomNumberGenerator) -> bool:
	if stat not in AP_STATS or amount < 1 or amount > stats.ap:
		return false
	@warning_ignore("integer_division")
	var branch: int = stats.job % 1000 / 100
	if stat == "max_hp" or stat == "max_mp":
		var range_per_ap: Array = (
			HP_PER_AP if stat == "max_hp" else MP_PER_AP
		).get(branch, HP_PER_AP[0] if stat == "max_hp" else MP_PER_AP[0])
		var value: int = int(stats.get(stat))
		if value >= MAX_HP_MP:
			return false
		var before: int = value
		for i: int in amount:
			value += ServerRules.roll_hp_mp(random, int(range_per_ap[0]), int(range_per_ap[1]))
		stats.set(stat, mini(value, MAX_HP_MP))
		# Kept for an AP Reset.
		stats.hp_mp_ap += amount
		if stat == "max_hp":
			stats.ap_max_hp += int(stats.max_hp) - before
		else:
			stats.ap_max_mp += int(stats.max_mp) - before
	else:
		if int(stats.get(stat)) + amount > MAX_BASIC_STAT:
			return false
		stats.set(stat, int(stats.get(stat)) + amount)
	stats.ap -= amount
	return true


## Whether an AP Reset has something to give back: a stat above [constant RESET_STAT_FLOOR], or AP spent on max HP
## / MP, and no more than [constant RESET_AP_LIMIT] AP above base (items.md "Special consumables" 3; CW measures the
## max HP / MP against the job-and-level base, the clone counts the AP spent on them).
static func can_reset_ap(stats: CharacterStats) -> bool:
	var above: int = stats.hp_mp_ap
	for stat: String in BASIC_STATS:
		above += maxi(int(stats.get(stat)) - RESET_STAT_FLOOR, 0)
	return above > 0 and above <= RESET_AP_LIMIT


## The AP Reset: every stat back to [constant RESET_STAT_FLOOR] and max HP / MP back by what AP added, all those AP
## free again; HP / MP are capped by the new maxima. Returns the changed stat names.
## Assumed: the AP spent on HP / MP come back with exactly what they added (CW's server rule isn't known).
static func reset_ap(stats: CharacterStats) -> Array[String]:
	var freed: int = stats.hp_mp_ap
	for stat: String in BASIC_STATS:
		freed += maxi(int(stats.get(stat)) - RESET_STAT_FLOOR, 0)
		stats.set(stat, mini(int(stats.get(stat)), RESET_STAT_FLOOR))
	stats.max_hp = maxi(stats.max_hp - stats.ap_max_hp, 1)
	stats.max_mp = maxi(stats.max_mp - stats.ap_max_mp, 0)
	stats.hp = mini(stats.hp, stats.max_hp)
	stats.mp = mini(stats.mp, stats.max_mp)
	stats.hp_mp_ap = 0
	stats.ap_max_hp = 0
	stats.ap_max_mp = 0
	stats.ap += freed
	var changed: Array[String] = ["ap", "max_hp", "max_mp", "hp", "mp"]
	changed.append_array(BASIC_STATS)
	return changed


## The job skills an SP Reset clears (its job's books but the beginner's; professions aren't in a book).
static func get_resettable_skills(stats: CharacterStats) -> Array[int]:
	var books: Array[int] = get_books(stats.job)
	books.erase(0)
	var skills: Array[int] = []
	for skill_id: int in stats.skills:
		if int(stats.skills[skill_id]) > 0 and get_book(skill_id) in books:
			skills.append(skill_id)
	return skills


## The SP Reset: every job skill back to 0, its SP back to its book. Returns the cleared skills (id → 0).
static func reset_sp(stats: CharacterStats) -> Dictionary:
	var cleared: Dictionary = { }
	for skill_id: int in get_resettable_skills(stats):
		var book: int = get_book(skill_id)
		stats.sp[book] = int(stats.sp.get(book, 0)) + int(stats.skills[skill_id])
		stats.skills[skill_id] = 0
		cleared[skill_id] = 0
	return cleared


## The skill books job [param job] has (decomp/spec/ui-windows.md 20): the beginner's, then the 1st job's when
## the job isn't a beginner, then the 2nd job's when its tens digit isn't 0 (live CW stops at 2nd job).
static func get_books(job: int) -> Array[int]:
	var books: Array[int] = [0]
	@warning_ignore("integer_division")
	if job % 1000 / 100 != 0:
		@warning_ignore("integer_division")
		books.append(job / 100 * 100)
		@warning_ignore("integer_division")
		if job % 100 / 10 != 0:
			@warning_ignore("integer_division")
			books.append(job / 10 * 10)
	return books


## The SP book [param book] has: the beginner's computed from the level and its three skills, the others from the
## SP list.
static func get_book_sp(stats: CharacterStats, book: int) -> int:
	if book != 0:
		return int(stats.sp.get(book, 0))
	var spent: int = 0
	for skill_id: int in BEGINNER_SKILLS:
		spent += int(stats.skills.get(skill_id, 0))
	return maxi(mini(stats.level, BEGINNER_SP_LAST_LEVEL) - 1 - spent, 0)


## Whether [param skill] can be raised at all (CanRaiseSkill): 1 when its required skills have their (learned)
## levels and it is below its max level, 0 when a requirement is unmet, −1 when it is maxed. SP doesn't count.
static func get_raise_state(stats: CharacterStats, skill: SkillData) -> int:
	for required: int in skill.requirements:
		if int(stats.skills.get(required, 0)) < int(skill.requirements[required]):
			return 0
	return 1 if int(stats.skills.get(skill.id, 0)) < skill.get_max_level() else -1


## Whether the skill window lists [param skill]: never with "invisibleEvenSkillLevel"; with "invisible" or
## "timeLimited" only once learned.
static func is_listed(stats: CharacterStats, skill: SkillData) -> bool:
	if int(skill.properties.get("invisibleEvenSkillLevel", 0)):
		return false
	var hidden: bool = int(skill.properties.get("invisible", 0)) or int(skill.properties.get("timeLimited", 0))
	return not hidden or int(stats.skills.get(skill.id, 0)) > 0


## The book skill [param skill_id] belongs to (its job: the id / 10000).
static func get_book(skill_id: int) -> int:
	@warning_ignore("integer_division")
	return skill_id / 10000


## How many levels [param stats] may raise [param skill] by now (decomp/spec/characters.md "SP spending" 4): 0
## unless it is listed in one of the character's books and [method get_raise_state] is 1; else the book's SP, at
## most what the max level leaves. (The client never checks the book is the job's; the server must.)
static func get_raisable(stats: CharacterStats, skill: SkillData) -> int:
	if skill == null or get_book(skill.id) not in get_books(stats.job) or not is_listed(stats, skill):
		return 0
	if get_raise_state(stats, skill) != 1:
		return 0
	var room: int = skill.get_max_level() - int(stats.skills.get(skill.id, 0))
	return maxi(mini(get_book_sp(stats, get_book(skill.id)), room), 0)


## Spends [param count] SP of [param skill]'s book on it. Refused (false, nothing changed) unless
## [method get_raisable] allows that many.
static func spend_sp(stats: CharacterStats, skill: SkillData, count: int) -> bool:
	if count < 1 or count > get_raisable(stats, skill):
		return false
	var book: int = get_book(skill.id)
	if book != 0:
		stats.sp[book] = int(stats.sp.get(book, 0)) - count
	stats.skills[skill.id] = int(stats.skills.get(skill.id, 0)) + count
	return true


## The SP job [param job] gains on reaching [param level].
static func get_sp_gain(job: int, level: int) -> int:
	var grade: int = get_job_grade(job)
	if grade == 0:
		return 0
	return JOB_SP_PER_LEVEL if level <= int(JOB_SP_LAST_LEVEL.get(grade, 0)) else 0
