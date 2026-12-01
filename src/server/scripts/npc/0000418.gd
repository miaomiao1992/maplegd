## The Ticket Gate at the subway ticketing booth (CW script "the_ticket_gate_418"), Nexon's "subway_in" (OpenMG v12
## Scripts/victoria3.s, translated; CW has no New Leaf City tickets): a menu of the Construction Site tickets the
## character holds; the picked one is taken and the character goes to that floor's Area 1. Lines tagged
## TODO_DIALOG.
extends NpcScript

## [ticket, floor name, Area 1 map] per floor.
const FLOORS: Array[Array] = [
	[4031036, "Construction Site B1", 10003100],
	[4031037, "Construction Site B2", 10003103],
	[4031038, "Construction Site B3", 10003106],
]


func talk() -> void:
	var menu: String = ""
	for index: int in FLOORS.size():
		if count_item(FLOORS[index][0]) > 0:
			menu += "\r\n#b#L%d# %s#l#k" % [index, FLOORS[index][1]]
	if menu.is_empty():
		await say(todo("Here is the ticket reader. You won't be allowed in without a ticket."))
		return
	var picked: int = await ask_menu(
		todo("Here is the ticket reader. You'll be taken inside right away. Which ticket " + "would you like to use?")
		+ menu
	)
	if picked < 0 or picked >= FLOORS.size():
		return
	if not take_item(FLOORS[picked][0]):
		await say(todo("Insert the #b#t%d##k into the ticket reader." % FLOORS[picked][0]))
		return
	warp(FLOORS[picked][2])


static func get_teleports(_from_map: int) -> Array[int]:
	var maps: Array[int] = []
	for floor_row: Array in FLOORS:
		maps.append(int(floor_row[2]))
	return maps
