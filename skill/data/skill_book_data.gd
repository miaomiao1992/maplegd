@tool
## A job's skill book (Skill/<job>.img): its name, icon and the skills it lists, in the image's order.
class_name SkillBookData
extends Resource

@export var job: int = 0
## Its name (String/Skill.img/<job>/bookName, e.g. "Beginner's Basics").
@export var book_name: String = ""
## "info/icon", drawn raw at the skill window's "bookIcon".
@export var icon: SpriteData
@export var skill_ids: Array[int] = []
