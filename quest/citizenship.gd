## Citizenship's shared rules (characters.md "Citizenship" 1-2, 7; CW-only): the state lives in quest-ex record
## [constant RECORD] ("st<t>" 0 never joined / 1 active / other inactive, "gr<t>" grade 1-10, "ct<t>" the
## contribution since the last promotion; t = 1 Henesys, 2 Kerning City), the grade names (SP 6063-6072), the next
## grade's level and contribution, and the perks: the shop discount (2 × grade + 3 %, 25 % at grade 10) and the
## storage discount (5 × grade %).
class_name Citizenship
extends RefCounted

const RECORD: int = 510000
const HENESYS: int = 1
const KERNING: int = 2
const TOWNS: Array[int] = [HENESYS, KERNING]
const TOWN_NAMES: Dictionary[int, String] = { HENESYS: "Henesys", KERNING: "Kerning City" }
## Each town's own map (Return Scroll to My Home's continent check; housing.md 3).
const TOWN_MAPS: Dictionary[int, int] = { HENESYS: 10001000, KERNING: 10003000 }
const NEVER: int = 0
const ACTIVE: int = 1
const INACTIVE: int = 2
const MAX_GRADE: int = 10
## The contribution each grade needs, grades 1-10 (CW 1.1.0, the 2026-10-29 patch; characters.md).
const REQUIRED_CONTRIBUTION: Array[int] = [0, 1500, 3500, 4000, 4500, 5000, 5500, 6000, 6500, 8500]
const NO_GRADE: String = "-"
const GRADE_NAMES: Array[String] = [
	"Traveler",
	"Visitor",
	"Helpful Stranger",
	"Recognized Guest",
	"Town Resident",
	"Trusted Neighbor",
	"Distinguished Citizen",
	"Town Patron",
	"Guardian of the Village",
	"Citizen of Honor",
]
## The contract dialogs the clerk opens (NPC dialog types 67-71; [CitizenshipContractWindow]): the oath, a
## transfer, a reactivation, a renunciation and a grade update.
const CONTRACT_OATH: int = 67
const CONTRACT_TRANSFER: int = 68
const CONTRACT_REACTIVATION: int = 69
const CONTRACT_RENUNCIATION: int = 70
const CONTRACT_GRADE_UPDATE: int = 71
## The quest window's reward icon (quests.md, the reward lines).
const REWARD_ICON: String = "#fUI/QuestIcon.img/39/0#"


## [param town]'s {"state", "grade", "contribution"} in record text [param text].
static func get_town(text: String, town: int) -> Dictionary:
	var values: Dictionary = QuestRecords.parse_ex(text)
	return {
		"state": int(values.get("st%d" % town, NEVER)),
		"grade": int(values.get("gr%d" % town, 0)),
		"contribution": int(values.get("ct%d" % town, 0)),
	}


## The home name of each citizenship record of the Character Info reply (characters.md "Citizenship" 6, v2.0.0;
## record i = town i + 1): [param home_name] in the record of [param home_town], "" in the others.
static func get_home_names(home_town: int, home_name: String) -> Array[String]:
	var names: Array[String] = []
	for town: int in TOWNS:
		names.append(home_name if town == home_town else "")
	return names


## The active town (the first with state 1), 0 for none.
static func get_active_town(text: String) -> int:
	for town: int in TOWNS:
		if int(get_town(text, town)["state"]) == ACTIVE:
			return town
	return 0


## The active town's grade, 0 without one.
static func get_active_grade(text: String) -> int:
	var town: int = get_active_town(text)
	return int(get_town(text, town)["grade"]) if town != 0 else 0


static func get_grade_name(grade: int) -> String:
	return GRADE_NAMES[grade - 1] if grade >= 1 and grade <= MAX_GRADE else NO_GRADE


## The level grade [param grade] needs: 5g + 7 (12 … 57).
static func get_required_level(grade: int) -> int:
	return 5 * grade + 7


## The contribution grade [param grade] needs, counted from the last promotion (it resets to 0 then: live): CW 1.1.0's
## table ([constant REQUIRED_CONTRIBUTION]; before it, (g + 4) × (250g − 250), + 500 at 10).
static func get_required_contribution(grade: int) -> int:
	return REQUIRED_CONTRIBUTION[clampi(grade, 1, MAX_GRADE) - 1]


## The most contribution a grade-[param grade] citizen can hold: the next grade's requirement (the top grade's own
## at grade 10); more is lost until a promotion (live).
static func get_max_contribution(grade: int) -> int:
	return get_required_contribution(mini(maxi(grade, 1) + 1, MAX_GRADE))


## Whether a grade-[param grade] citizen at [param level] with [param contribution] may be promoted.
static func can_promote(grade: int, level: int, contribution: int) -> bool:
	return (
		grade >= 1 and grade < MAX_GRADE and level >= get_required_level(grade + 1)
		and contribution >= get_required_contribution(grade + 1)
	)


## The progress toward the next grade's contribution, 0-100 (100 at the top grade).
static func get_progress(grade: int, contribution: int) -> float:
	if grade >= MAX_GRADE:
		return 100.0
	var target: int = get_required_contribution(grade + 1)
	return clampf(contribution * 100.0 / target, 0.0, 100.0) if target > 0 else 100.0


## The shop discount for grade [param grade], percent: 2g + 3, 25 at grade 10.
static func get_shop_discount(grade: int) -> int:
	if grade <= 0:
		return 0
	return 25 if grade >= MAX_GRADE else 2 * grade + 3


## The storage put discount for grade [param grade], percent: 5g.
static func get_storage_discount(grade: int) -> int:
	return 5 * grade if grade > 0 else 0


## A quest's "citizenshipContr" reward ({"town", "amount"} or {"town", "amountFormula"}, the formula in the grade
## the character holds in that town: "100 + ( ( citizenshipGrade - 1 ) x 25 )"): the amount, 0 for none.
static func get_reward(reward: Variant, grade: int) -> int:
	if reward is not Dictionary:
		return 0
	var data: Dictionary = reward
	if data.has("amount"):
		return int(data["amount"])
	var formula: String = str(data.get("amountFormula", ""))
	if formula.is_empty():
		return 0
	var expression := Expression.new()
	if expression.parse(formula.replace(" x ", " * "), PackedStringArray(["citizenshipGrade"])) != OK:
		return 0
	var result: Variant = expression.execute([grade])
	return int(result) if not expression.has_execute_failed() else 0


## The town of a "citizenshipContr" reward, 0 for none.
static func get_reward_town(reward: Variant) -> int:
	return int((reward as Dictionary).get("town", 0)) if reward is Dictionary else 0


## [param price] after [param percent] off, rounded half up.
static func apply_discount(price: int, percent: int) -> int:
	return floori(price * (100 - percent) / 100.0 + 0.5)
