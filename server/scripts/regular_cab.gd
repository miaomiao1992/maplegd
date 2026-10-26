## A cab driver's conversation, following Nexon's taxi scripts (OpenMG v12, Scripts/taxi.s, translated from the
## Portuguese): the greeting, a menu of destinations with their fares (Beginners pay a tenth), a Yes / No question, then
## the fare is paid and the character goes to the destination's "cab00" portal (the spawn point when the map has none;
## "cab00" is a guess from CW's town maps). No ends with a parting line; too few mesos with another. A town's own cab
## gives its citizens the grade's shop discount (cw-systems.md §19 and §25; on top of the Beginner fare, assumed). Each
## cab extends this with its destinations. CW's server scripts aren't public, so the lines are tagged TODO_DIALOG until
## the live dialog is transcribed.
class_name RegularCab
extends NpcScript

## Where cabs set passengers down in CW's town maps.
const ARRIVAL_PORTAL: String = "cab00"
## Beginners (job 0) pay this share of the fare.
const BEGINNER_DIVISOR: int = 10

## [map id, fare] per destination, in menu order.
var destinations: Array = []
## The citizenship town whose citizens ride at a discount (0 for none).
var town: int = 0
var greeting: String = todo(
	"Hi, I drive the Regular Cab. If you want to go from town to town safely and fast, then "
	+ "ride our cab. We'll gladly take you to your destination with an affordable price."
)
var beginner_menu: String = todo(
	"We have a special 90% discount for beginners. Choose your destination, for fees "
	+ "will change from place to place."
)
var menu: String = todo("Choose your destination, for fees will change from place to place.")
var declined: String = todo(
	"There's a lot to see in this town, too. Come back and find us when you need to go to " + "a different town."
)
var no_mesos: String = todo(
	"You don't have enough mesos. Sorry to say this, but without them, you won't be able to " + "ride the cab."
)


func talk() -> void:
	if await say(greeting, false, true) != NEXT:
		return
	var beginner: bool = get_job() == 0
	var text: String = (beginner_menu if beginner else menu) + "#b"
	for index: int in destinations.size():
		text += "\r\n#L%d##m%d# (%s mesos)#l" % [index, destinations[index][0], format_amount(_fare(index, beginner))]
	var choice: int = await ask_menu(text)
	if choice < 0 or choice >= destinations.size():
		return
	var fare: int = _fare(choice, beginner)
	var map_id: int = destinations[choice][0]
	var answer: int = await ask_yes_no(
		todo(
			"You don't have anything else to do here, huh? Do you really want to go "
			+ "to #b#m%d##k? It'll cost you #b%s mesos#k." % [map_id, format_amount(fare)]
		)
	)
	if answer == NO:
		await say(declined)
	elif answer == YES:
		if not gain_mesos(-fare):
			await say(no_mesos)
			return
		travel(map_id)


## Sends the character to [param map_id], at its cab stop when it has one.
func travel(map_id: int) -> void:
	var map: MapData = Assets.map(map_id) if Assets.has_map(map_id) else null
	warp(map_id, ARRIVAL_PORTAL if map != null and map.find_portal(ARRIVAL_PORTAL) != null else "")


func _fare(index: int, beginner: bool) -> int:
	@warning_ignore("integer_division")
	var fare: int = int(destinations[index][1]) / BEGINNER_DIVISOR if beginner else int(destinations[index][1])
	if town != 0 and ServerCitizenship.get_active_town(get_character()) == town:
		var grade: int = int(ServerCitizenship.get_town(get_character(), town)["grade"])
		fare = Citizenship.apply_discount(fare, Citizenship.get_shop_discount(grade))
	return fare


## [param amount] with thousands separators ("1,200", "-1,200").
static func format_amount(amount: int) -> String:
	var digits: String = str(absi(amount))
	var result: String = ""
	while digits.length() > 3:
		result = "," + digits.substr(digits.length() - 3) + result
		digits = digits.substr(0, digits.length() - 3)
	return ("-" if amount < 0 else "") + digits + result
