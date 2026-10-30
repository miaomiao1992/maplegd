## The citizenship town clerks (Arthur 229 Henesys, Roxy 425 Kerning City; characters.md "Citizenship" 5, 9): the
## oath for a newcomer, the transfer from the other town (free: the old one freezes), the reactivation of a town left
## before (for [constant ServerCitizenship.REACTIVATION_FEE]), the promotion once the level and contribution allow
## it, and the renunciation. Each goes through the contract dialog, then its result. A transfer, reactivation or
## renunciation that would leave the active town is refused while the account's house is in it (CW's server: "House
## exists in the user's current town - cannot inactivate.", the GM command's text at 0x1420F4A60): the house and its
## portal belong to the active town. CW's clerk lines are server-side: the menu and refusals are stand-ins
## (TODO_DIALOG).
class_name CitizenClerkScript
extends NpcScript

const MIN_LEVEL_LINE: String = "You must be at least level %d to become a citizen of %s."
const MENU: String = (
	"What can I do for you, citizen?\r\n#L0#I'd like to have my citizenship grade updated.#l\r\n"
	+ "#L1#I want to renounce my citizenship.#l"
)
const NOT_YET: String = "You aren't ready for the next grade yet. Grade %s needs level %d and %s contribution."
const TOP_GRADE: String = "You already hold the highest grade. Thank you for everything you do for %s!"
const NO_FEE: String = "You need %s mesos to reactivate your citizenship."
## The clerk's line after a signed contract (CW's is server-side; a stand-in).
const WELCOME: String = "Welcome, citizen of %s! May your deeds bring honor to our town."
const HOUSE_HELD: String = (
	"You own a house in %s, so you can't leave its citizenship. Relinquish your house at the housing registrar first."
)

## The clerk's town ([constant Citizenship.HENESYS] or [constant Citizenship.KERNING]).
var town: int = 0


func talk() -> void:
	var character: ServerCharacter = get_character()
	var town_name: String = Citizenship.TOWN_NAMES[town]
	var record: Dictionary = ServerCitizenship.get_town(character, town)
	var active: int = ServerCitizenship.get_active_town(character)
	if int(record["state"]) == Citizenship.NEVER and get_level() < Citizenship.get_required_level(1):
		await say(todo(MIN_LEVEL_LINE % [Citizenship.get_required_level(1), town_name]))
		return
	if active == town:
		await _serve_citizen(record)
		return
	if await _is_held_by_house(active):
		return
	if int(record["state"]) != Citizenship.NEVER:
		if get_mesos() < ServerCitizenship.REACTIVATION_FEE:
			await say(todo(NO_FEE % TextFormat.group_digits(ServerCitizenship.REACTIVATION_FEE)))
			return
		if await contract(
			Citizenship.CONTRACT_REACTIVATION,
			{ "town": town, "grade": int(record["grade"]), "fee": ServerCitizenship.REACTIVATION_FEE },
		) == YES:
			await _welcome(ServerCitizenship.reactivate(session, town, false))
		return
	if active != 0:
		if await contract(Citizenship.CONTRACT_TRANSFER, { "town": town, "old_town": active }) == YES:
			await _welcome(ServerCitizenship.join(session, town, false))
		return
	if await contract(Citizenship.CONTRACT_OATH, { "town": town }) == YES:
		await _welcome(ServerCitizenship.join(session, town, false))


## Whether the account's house in [param active] (the active town, 0 for none) keeps the character from leaving it:
## then the clerk says so.
func _is_held_by_house(active: int) -> bool:
	if active == 0 or server.get_housing().get_house_town(session) != active:
		return false
	await say(todo(HOUSE_HELD % Citizenship.TOWN_NAMES[active]))
	return true


## A signed oath / transfer / reactivation ([param joined]): the stamp, then the clerk's welcome line once the
## contract has closed, and only then the CitizenshipGet effect and sound (the user, live 2026-10-28; the client
## holds both until the contract window closes). A refusal just closes the contract.
func _welcome(joined: bool) -> void:
	contract_result(joined)
	if not joined:
		return
	session.send_to_client(UserEffectPackets.citizenship_effect(UserEffectPackets.CITIZENSHIP_GET, town, 0))
	await say(todo(WELCOME % Citizenship.TOWN_NAMES[town]))


func _serve_citizen(record: Dictionary) -> void:
	var choice: int = await ask_menu(todo(MENU))
	var grade: int = int(record["grade"])
	if choice == 0:
		if grade >= Citizenship.MAX_GRADE:
			await say(todo(TOP_GRADE % Citizenship.TOWN_NAMES[town]))
			return
		if not Citizenship.can_promote(grade, get_level(), int(record["contribution"])):
			await say(
				todo(
					NOT_YET
					% [
						Citizenship.get_grade_name(grade + 1),
						Citizenship.get_required_level(grade + 1),
						TextFormat.group_digits(Citizenship.get_required_contribution(grade + 1)),
					]
				)
			)
			return
		if await contract(Citizenship.CONTRACT_GRADE_UPDATE, { "town": town, "grade": grade + 1 }) == YES:
			contract_result(ServerCitizenship.promote(server, session))
	elif choice == 1:
		if await _is_held_by_house(town):
			return
		if await contract(Citizenship.CONTRACT_RENUNCIATION, { "town": town, "grade": grade }) == YES:
			ServerCitizenship.renounce(session)
			contract_result(true)
