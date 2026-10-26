## The housing NPCs (decomp/spec/housing.md "Data"; CW's scripts are server-side, the lines are stand-ins tagged
## TODO_DIALOG): the estate agents (Tommy 230, Jack 426) sell the town's house for [constant ServerHousing.PRICE]
## mesos (the user, live), the registrars (Bianca 231, Scarlett 427) give it up again (every item unplaced first), the
## doorbells (236, 432) open Visit Neighbors (the user, live), and a house mailbox (237, 433) opens Home Management for
## the owner (the user, live).
class_name HousingNpcScript
extends NpcScript

enum Role {
	AGENT,
	REGISTRAR,
	DOORBELL,
	MAILBOX,
}

const AGENT_OFFER: String = "Looking for a place of your own? A house in %s costs #b%d mesos#k. Would you like to buy it?"
const AGENT_RULES: String = (
	"Only a citizen of %s of the #bVisitor#k grade or higher can buy a house here. You may own only one house."
)
const AGENT_DONE: String = "Congratulations! The house is yours. Ring the doorbell to visit your new home."
const NO_MESOS: String = "You don't have enough mesos."
const REGISTRAR_MENU: String = "I keep the town's house records. What can I do for you?\r\n#L0#I want to give up my house.#l"
const REGISTRAR_CONFIRM: String = "Are you sure you want to give up your house? This can't be undone."
const REGISTRAR_DONE: String = "Your house has been returned to the town."
const REMOVE_ITEMS: String = "Remove all placed items before removing the house."
const NO_HOUSE: String = "You do not own a house."

var role: Role = Role.AGENT
var town: int = 0


func talk() -> void:
	var housing: ServerHousing = server.get_housing()
	match role:
		Role.DOORBELL:
			housing.show_neighbors(session)
		Role.MAILBOX:
			housing.show_management(session)
		Role.AGENT:
			await _sell(housing)
		Role.REGISTRAR:
			await _register(housing)


func _sell(housing: ServerHousing) -> void:
	var town_name: String = Citizenship.TOWN_NAMES[town]
	var character: ServerCharacter = get_character()
	if (
		not housing.get_house(ServerHousing.get_owner_key(session)).is_empty()
		or ServerCitizenship.get_active_town(character) != town
		or int(ServerCitizenship.get_town(character, town)["grade"]) < ServerHousing.MIN_GRADE
	):
		await say(todo(AGENT_RULES % town_name))
		return
	if await ask_yes_no(todo(AGENT_OFFER % [town_name, ServerHousing.PRICE])) != YES:
		return
	if get_mesos() < ServerHousing.PRICE:
		await say(todo(NO_MESOS))
		return
	if housing.buy(session, town):
		await say(todo(AGENT_DONE))


func _register(housing: ServerHousing) -> void:
	if await ask_menu(todo(REGISTRAR_MENU)) != 0:
		return
	if housing.get_house(ServerHousing.get_owner_key(session)).is_empty():
		await say(NO_HOUSE)
		return
	if await ask_yes_no(todo(REGISTRAR_CONFIRM)) != YES:
		return
	match housing.relinquish(session):
		ServerHousing.RESULT_OK:
			await say(todo(REGISTRAR_DONE))
		ServerHousing.RESULT_REMOVE_ITEMS:
			await say(REMOVE_ITEMS)
