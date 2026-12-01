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
## Classic World: after using the skill the mob starts no attack or skill for this long, in ms (WZ "afterDelay";
## 0 for none).
@export var after_delay: int = 0
