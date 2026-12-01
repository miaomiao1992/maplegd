## Shane, the Forest of Patience's entrance in Ellinia (CW script "patience_enter_306"), following Nexon's
## "herb_in" (OpenMG v12 Scripts/victoria1.s, translated): with Sabitrama's first herb quest (10509) started he lets
## the character into Step 1 for level × 100 mesos, free once it is done; with the second (10510) into Step 3 for
## level × 200, free once done. Without either he refuses. Lines tagged TODO_DIALOG.
extends NpcScript

const FIRST_QUEST: int = 10509
const SECOND_QUEST: int = 10510
const FIRST_PATH: int = 10002040
const SECOND_PATH: int = 10002042
const FIRST_PRICE_PER_LEVEL: int = 100
const SECOND_PRICE_PER_LEVEL: int = 200
const NOT_FREE: String = "I see... but you have to understand my side too, you can't stay here for free."
const NO_MONEY: String = (
	"Are you short on money? Make sure you have more than #r%d#k mesos on you. Don't expect " + "any discount from me."
)


func talk() -> void:
	var first: QuestRecords.State = get_quest_state(FIRST_QUEST)
	var second: QuestRecords.State = get_quest_state(SECOND_QUEST)
	if second == QuestRecords.State.STARTED:
		await _charge(
			get_level() * SECOND_PRICE_PER_LEVEL,
			SECOND_PATH,
			"It's you from the other day... Did "
			+ "#b#p603##k ask you for something else? What? You need to stay longer? Hmm... it's very dangerous "
			+ "in there, but... alright, for #r%d#k mesos I'll let you search everywhere. So, will you pay the "
			+ "entrance fee?",
		)
	elif second == QuestRecords.State.COMPLETED:
		await say(
			todo(
				"It's you from the other day... Is #p603# working hard on the anti-aging medicine? Anyway, I "
				+ "was a bit surprised you got through this place without trouble. As a reward, I'll let you stay a "
				+ "while without paying. You might even find some nice items along the way."
			)
		)
		warp(SECOND_PATH)
	elif first == QuestRecords.State.STARTED:
		await _charge(
			get_level() * FIRST_PRICE_PER_LEVEL,
			FIRST_PATH,
			"So you came here at #b#p603##k's request "
			+ "to pick medicinal herbs? Well... I inherited this land from my father, and I can't just let some "
			+ "stranger in here... But for #r%d#k mesos, it's a different story... So, do you want to pay the "
			+ "entrance fee?",
		)
	elif first == QuestRecords.State.COMPLETED:
		await say(
			todo(
				"It's you from the other day... Is #p603# working hard on the diet medicine? Anyway, I was a "
				+ "bit surprised you got through this place without trouble. As a reward, I'll let you stay a while "
				+ "without paying. You might even find some nice items along the way."
			)
		)
		warp(FIRST_PATH)
	else:
		await say(
			todo(
				"You want to go in? You must have heard there are precious medicinal herbs in here, huh? But I "
				+ "can't let a stranger like you, who doesn't even know I own this land, in here. Sorry, but that's "
				+ "all."
			)
		)


## Asks [param question] (with the price in it), takes [param price] mesos and sends the character to [param path].
func _charge(price: int, path: int, question: String) -> void:
	var answer: int = await ask_yes_no(todo(question % price))
	if answer == NO:
		await say(todo(NOT_FREE))
		return
	if answer != YES:
		return
	if not gain_mesos(-price):
		await say(todo(NO_MONEY % price))
		return
	warp(path)


static func get_teleports(_from_map: int) -> Array[int]:
	return [FIRST_PATH, SECOND_PATH]
