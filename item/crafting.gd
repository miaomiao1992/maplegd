## Crafting's shared rules (ui-windows.md 84; cw-systems.md §26): the six professions (tab = profession index, skill
## 92000000 + 10000 × index, station NPC 800010 + index), the recipes of Etc/CraftRecipe.img (built into
## res://server/data/craft_recipes.json; key = idx + 1000 × (level + 10 × profession)), the most a character can
## craft, and the profession levels (ui-windows.md 84 "Deep dive"): EXP to the next level from the client's table and
## the character level the next level needs (5 × (level + 1); only the gauge's tooltip in the client, the server
## enforces it).
class_name Crafting
extends RefCounted

const DATA_PATH: String = "res://server/data/craft_recipes.json"
const PROFESSION_NAMES: Array[String] = [
	"Smithing",
	"Weaponcrafting",
	"Tailoring",
	"Woodcrafting",
	"Leatherworking",
	"Arcforge",
]
## The Icon/<name> art per profession.
const ICON_NAMES: Array[String] = [
	"smithing",
	"weaponcrafting",
	"tailoring",
	"woodcrafting",
	"leatherworking",
	"arcforge",
]
const SKILL_BASE: int = 92000000
const SKILL_STEP: int = 10000
const STATION_BASE: int = 800010
## How near the tool the character must stand: 90 px across, 50 up or down.
const TOOL_RANGE := Vector2(90, 50)
const MAX_COUNT: int = 9999
## The level cap: 9 since CW v2.0.0 (the server's). The data has level 10 recipes too, which aren't live: they are
## left out ([method _load]), so the menu doesn't list them and nothing crafts them. The client's EXP table covers
## levels 1-8.
const MAX_LEVEL: int = 9
const EXP_TABLE_LEVELS: int = 8
## The requests ([constant Packet.CRAFT] "action").
const START: int = 0
const CANCEL: int = 1
const FINISH: int = 3
## The reply codes (ui-windows.md 84).
const SUCCESS: int = 0
const UNKNOWN: int = 1
const TRY_AGAIN: int = 2
const MATERIALS: int = 3
const INVENTORY: int = 4
const BUSY: int = 5
const SKILL_LEVEL: int = 6
const MESOS: int = 7
const NOT_NEAR: int = 9
const UNAVAILABLE: int = 10

static var _recipes: Array = []
static var _by_key: Dictionary[int, Dictionary] = { }


static func get_skill(profession: int) -> int:
	return SKILL_BASE + SKILL_STEP * profession


## The profession of skill [param skill_id], -1 for any other skill.
static func get_profession_of_skill(skill_id: int) -> int:
	@warning_ignore("integer_division")
	var profession: int = (skill_id - SKILL_BASE) / SKILL_STEP if skill_id >= SKILL_BASE else -1
	return profession if profession < PROFESSION_NAMES.size() and get_skill(profession) == skill_id else -1


## The profession whose tool NPC [param npc_id] is, -1 for any other NPC.
static func get_profession_of_station(npc_id: int) -> int:
	var profession: int = npc_id - STATION_BASE
	return profession if profession >= 0 and profession < PROFESSION_NAMES.size() else -1


static func get_station(profession: int) -> int:
	return STATION_BASE + profession


## Whether [param at] is near enough to the tool standing at [param tool].
static func is_near(at: Vector2, tool: Vector2) -> bool:
	return absf(at.x - tool.x) <= TOOL_RANGE.x and absf(at.y - tool.y) <= TOOL_RANGE.y


## [param profession]'s recipes in the data's order (level, then index).
static func get_recipes(profession: int) -> Array[Dictionary]:
	_load()
	var list: Array[Dictionary] = []
	for recipe: Dictionary in _recipes:
		if int(recipe["profession"]) == profession:
			list.append(recipe)
	return list


## The recipe of [param key], {} when there is none.
static func get_recipe(key: int) -> Dictionary:
	_load()
	return _by_key.get(key, { })


## The most of [param recipe] a character can craft: each ingredient's held count ÷ its need, the additive's ÷ its
## count when [param additive] is checked and [param mesos] ÷ the fee, within [constant MAX_COUNT].
## [param count_of] gives the held count of an item id.
@warning_ignore_start("integer_division")
static func get_max_count(recipe: Dictionary, count_of: Callable, mesos: int, additive: bool) -> int:
	var most: int = MAX_COUNT
	for ingredient: Array in recipe["ingredients"]:
		most = mini(most, int(count_of.call(int(ingredient[0]))) / maxi(int(ingredient[1]), 1))
	if additive and int(recipe["additive"]) != 0:
		most = mini(most, int(count_of.call(int(recipe["additive"]))) / maxi(int(recipe["additive_count"]), 1))
	if int(recipe["meso"]) > 0:
		most = mini(most, mesos / int(recipe["meso"]))
	return maxi(most, 0)
@warning_ignore_restore("integer_division")


## EXP from [param level] to the next (the client's table): 50 at level 1, then ⌊previous × 1.32⌋ + 100 (50, 166,
## 319, 521, 787, 1138, 1602, 2214); 0 outside 1-8.
static func get_exp_needed(level: int) -> int:
	if level < 1 or level > EXP_TABLE_LEVELS:
		return 0
	var needed: int = 50
	for _step: int in level - 1:
		needed = floori(needed * 1.32) + 100
	return needed


## The character level profession level [param level] needs: 5 × [param level] (10 for level 2).
static func get_required_level(level: int) -> int:
	return 5 * level


## The gauge's percent toward the next level (100 at the cap).
static func get_progress(level: int, points: int) -> float:
	var needed: int = get_exp_needed(level)
	return clampf(points * 100.0 / needed, 0.0, 100.0) if needed > 0 else 100.0


static func _load() -> void:
	if not _recipes.is_empty():
		return
	var file := FileAccess.open(DATA_PATH, FileAccess.READ)
	if file == null:
		push_warning("Missing crafting recipes: " + DATA_PATH)
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		return
	for entry: Variant in (parsed as Dictionary).get("recipes", []):
		var recipe: Dictionary = entry
		# JSON numbers come back as floats.
		for key: String in [
			"key",
			"profession",
			"level",
			"index",
			"cooldown_sec",
			"process_ms",
			"additive",
			"additive_count",
			"meso",
			"result",
			"result_count",
			"exp",
			"skill",
			"skill_level",
		]:
			recipe[key] = int(recipe.get(key, 0))
		if int(recipe["level"]) > MAX_LEVEL:
			continue
		var ingredients: Array = []
		for pair: Variant in recipe.get("ingredients", []):
			ingredients.append([int((pair as Array)[0]), int((pair as Array)[1])])
		recipe["ingredients"] = ingredients
		_recipes.append(recipe)
		_by_key[int(recipe["key"])] = recipe
