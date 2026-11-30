## A cab driver's conversation: the greeting, a menu of destinations with their fares (Beginners pay a tenth), a
## Yes / No question, then the fare is paid and the character goes to the destination's "cab00" portal (the spawn
## point when the map has none; "cab00" is a guess from CW's town maps). No ends with a parting line; too few mesos
## with another. A town's own cab gives its citizens the grade's shop discount (cw-systems.md §19 and §25; on top of
## the Beginner fare, assumed) and says so after the menu line. Each cab extends this with its destinations.
## The greeting, menu, citizen discount, question, parting and too-few-mesos lines are CW's (live screenshots of the
## town cabs, 2026-10-30; docs/dialogue/regular_cab.md), as is the layout: the destinations in blue as
## "Lith Harbor(1200 mesos)", the fares without a comma, Next on the parting and too-few-mesos lines. The Sleepywood cab
## lists its destinations in the default gray with grouped fares ([member blue_items], [member grouped_fares]). The town
## cabs' Beginner menu wasn't recorded and is still a stand-in (tagged TODO_DIALOG; Nexon's taxi scripts, OpenMG v12
## Scripts/taxi.s, translated from the Portuguese). Phil's Beginner menu (live, 2026-11-02) writes the items as
## "Perion(120 Mesos)" ([member beginner_unit]).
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
## The destinations in blue (the town cabs) or the default gray (the Sleepywood cab).
var blue_items: bool = true
## Fares in the menu as "2,500" (the Sleepywood cab) rather than "2500".
var grouped_fares: bool = false
var greeting: String = (
	"Hi! I drive the Regular Cab. If you want to go from town to town safely and fast, then ride our cab. We'll "
	+ "gladly take you to your destination for an affordable price."
)
var beginner_menu: String = todo(
	"We have a special 90% discount for beginners. Choose your destination, for fees will change from place to place."
)
## The fare's unit in the Beginner menu's items ("Mesos" in Phil's, live; the town cabs' wasn't recorded).
var beginner_unit: String = "mesos"
var menu: String = "Choose your destination, for fees will change from place to place."
## Follows the menu line for the town's citizens, with the discount percent.
var citizen_line: String = (
	" Oh, by the way, #h #, aren't you a resident of this town? Based on your Citizen Rank, I'll give you a "
	+ "#r%d%%#k discount!"
)
## The Yes / No, with the destination map id and the fare.
var question: String = (
	"You don't have anything else to do here, huh? Do you really want to go to #b#m%d##k? It'll cost you #b%d mesos#k."
)
var declined: String = (
	"There's a lot to see in this town, too. Come back and find us when you need to go to a different town."
)
var no_mesos: String = (
	"You don't have enough mesos. Sorry to say this, but without them, you won't be able to ride the cab."
)


func talk() -> void:
	if await say(greeting, false, true) != NEXT:
		return
	await ride()


## The destination menu, the Yes / No and the ride.
func ride() -> void:
	var beginner: bool = get_job() == 0
	var text: String = beginner_menu if beginner else menu
	var discount: int = _citizen_discount()
	if discount > 0:
		text += citizen_line % discount
	for index: int in destinations.size():
		var item_fare: int = _fare(index, beginner)
		var shown: String = TextFormat.group_digits(item_fare) if grouped_fares else str(item_fare)
		var item: String = "#L%d##b#m%d#(%s %s)#k#l" if blue_items else "#L%d##m%d#(%s %s)#l"
		text += "\r\n" + item % [index, destinations[index][0], shown, beginner_unit if beginner else "mesos"]
	var choice: int = await ask_menu(text)
	if choice < 0 or choice >= destinations.size():
		return
	var fare: int = _fare(choice, beginner)
	var map_id: int = destinations[choice][0]
	var answer: int = await ask_yes_no(question % [map_id, fare])
	if answer == NO:
		await say(declined, false, true)
	elif answer == YES:
		if not gain_mesos(-fare):
			await say(no_mesos, false, true)
			return
		travel(map_id)


## Sends the character to [param map_id], at its cab stop when it has one.
func travel(map_id: int) -> void:
	var map: MapData = Assets.map(map_id) if Assets.has_map(map_id) else null
	warp(map_id, ARRIVAL_PORTAL if map != null and map.find_portal(ARRIVAL_PORTAL) != null else "")


func _fare(index: int, beginner: bool) -> int:
	@warning_ignore("integer_division")
	var fare: int = int(destinations[index][1]) / BEGINNER_DIVISOR if beginner else int(destinations[index][1])
	return Citizenship.apply_discount(fare, _citizen_discount())


## The citizen's discount percent at this cab (0 when the character isn't the town's citizen).
func _citizen_discount() -> int:
	if town == 0 or ServerCitizenship.get_active_town(get_character()) != town:
		return 0
	return Citizenship.get_shop_discount(int(ServerCitizenship.get_town(get_character(), town)["grade"]))


## None: a cab reaches every other town, and lines from each town to all the others would say nothing (by choice).
static func get_teleports(_from_map: int) -> Array[int]:
	return []
