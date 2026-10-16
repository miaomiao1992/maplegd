## A skill a mob template can use ("info/skill/<n>"): which mob skill, at which level, and the "skill<action>"
## animation it plays.
class_name MobSkillEntry
extends Resource

@export var skill_id: int = 0
@export var level: int = 0
## Number of the "skill<n>" animation played while using it.
@export var action: int = 1
## Delay before the skill's effect, in ms.
@export var effect_after: int = 0
