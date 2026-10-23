## One level of a mob skill ("Skill/MobSkill.img/<id>/level/<level>").
class_name MobSkillData
extends Resource

## Mob skill ids by what they do (the server's MobSkillType).
enum Kind {
	PHYSICAL_ATTACK_UP = 100,
	MAGIC_ATTACK_UP = 101,
	PHYSICAL_DEFENSE_UP = 102,
	MAGIC_DEFENSE_UP = 103,
	HEAL = 114,
	SUMMON = 200,
}

@export var skill_id: int = 0
@export var level: int = 0
@export var mp_cost: int = 0
## Cooldown after use, in seconds.
@export var interval: int = 0
## Only used while the mob's HP is at or below this percentage.
@export var hp: int = 100
## Effect values and duration (seconds), and the chance to apply, in percent.
@export var x: int = 0
@export var y: int = 0
@export var time: int = 0
@export var prop: int = 100
@export var count: int = 0
## Summons: the mob ids picked from, at most this many summoned mobs alive, and their spawn effect.
@export var summons: Array[int] = []
@export var limit: int = 0
@export var summon_effect: int = 0
## Area the skill affects around the mob (facing left), when it has one.
@export var has_area: bool = false
@export var area: Rect2i
## Shown on the mob using the skill, and on the mobs it affects.
@export var effect: SpriteAnimationData
@export var mob_effect: SpriteAnimationData
## Where [member mob_effect] sits on the mob ("pos": 0 its position, bottom-anchored; 1 position; 2 head; 3 body
## center).
@export var mob_effect_pos: int = 0
## Played once on the affected mob ("mob0", "mob1" …; the heal's sparkles, the area buffs' burst), each at its pos.
@export var mob_effects_once: Array[SpriteAnimationData] = []
@export var mob_effects_once_pos: Array[int] = []
## The art a disease loops on the character it hits ("affected"; buffs.md 9).
@export var affected: SpriteAnimationData
