## The registrar's expansion dialog (an expand button in HomeDecoration; the user's live screenshots, Bianca 231): the
## category's next step, refused below its citizenship grade ("Citizenship Grade %s or higher is required to expand
## %s slots to %d.") or past its most; else "Expand %s slots to %d for %d mesos?" (Yes / No) and the mesos are paid.
## The texts are live; the free steps' wording ("Expand %s slots to %d?") and every later step are assumed.
class_name HousingExpansionScript
extends NpcScript

const GRADE_TEXT: String = "Citizenship Grade #b%s#k or higher is required to expand %s slots to #b%d#k."
const PRICE_TEXT: String = "Expand %s slots to #b%d#k for #b%d mesos#k?"
const FREE_TEXT: String = "Expand %s slots to #b%d#k?"
const FULL_TEXT: String = "You cannot expand %s slots any further."
const NO_MESOS: String = "You don't have enough mesos."

var housing: ServerHousing
var category: int = 0


func talk() -> void:
	var house: Dictionary = housing.get_house_here(session)
	if house.is_empty():
		return
	var limits: Array = ServerHousing.get_limits(house)
	var rule: Dictionary = ServerHousing.EXPANSIONS[category]
	var current: int = int(limits[category])
	var target: int = current + int(rule["step"])
	var name: String = ServerHousing.CATEGORY_NAMES[category]
	if target > int(rule["max"]):
		await say(todo(FULL_TEXT % name))
		return
	var steps_done: int = int((current - ServerHousing.START_LIMITS[category]) / float(rule["step"]))
	var grade: int = int(rule["grade"]) + int(rule["grade_step"]) * steps_done
	var town: int = int(house["town"])
	if (
		grade > 0
		and (
			ServerCitizenship.get_active_town(get_character()) != town
			or int(ServerCitizenship.get_town(get_character(), town)["grade"]) < grade
		)
	):
		# A Say with NEXT (live; audit P56-14), not OK.
		await say(GRADE_TEXT % [Citizenship.get_grade_name(grade), name, target], false, true)
		return
	var mesos: int = int(rule["mesos"])
	var question: String = PRICE_TEXT % [name, target, mesos] if mesos > 0 else todo(FREE_TEXT % [name, target])
	if await ask_yes_no(question) != YES:
		return
	if mesos > 0 and not gain_mesos(-mesos):
		await say(todo(NO_MESOS))
		return
	limits[category] = target
	house["limits"] = limits
	housing.save(int(house["owner"]))
	housing.on_enter(session)
