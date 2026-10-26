## Jake, the subway ticket seller in Kerning City (CW script "jake_417"), Nexon's "subway_ticket" (OpenMG v12
## Scripts/victoria3.s, translated): from level 20 he sells the Construction Site tickets, more floors with level
## (B1 from 20, B2 from 30, B3 from 40) for 500 / 1,200 / 2,000 mesos. Lines tagged TODO_DIALOG.
extends NpcScript

const MIN_LEVEL: int = 20
## [ticket, floor name, price, level from] per floor.
const TICKETS: Array[Array] = [
	[4031036, "Construction Site B1", 500, 20],
	[4031037, "Construction Site B2", 1200, 30],
	[4031038, "Construction Site B3", 2000, 40],
]
const DECLINED: String = (
	"You can enter the site once you've bought a ticket. I heard there are strange devices "
	+ "everywhere in there, but precious, rare items wait for you at the end. So, let me know if you change your "
	+ "mind."
)


func talk() -> void:
	var level: int = get_level()
	if level < MIN_LEVEL:
		await say(
			todo(
				"You can go in if you've bought a ticket, but it doesn't look like you can. There are strange "
				+ "devices underground and they must be very hard for you to handle, so train, get ready and come "
				+ "back, okay?"
			)
		)
		return
	var menu: String = ""
	for index: int in TICKETS.size():
		if level >= int(TICKETS[index][3]):
			menu += "\r\n#b#L%d#%s#l" % [index, TICKETS[index][1]]
	var picked: int = await ask_menu(
		todo(
			"You need to buy a ticket to go in. Once you've bought it, you can enter "
			+ "through the #p418# on the right. What would you like to buy?"
		)
		+ menu
	)
	if picked < 0 or picked >= TICKETS.size() or level < int(TICKETS[picked][3]):
		return
	var ticket: Array = TICKETS[picked]
	var answer: int = await ask_yes_no(
		todo(
			(
				"Will you buy the ticket to #b%s#k? It will cost %d mesos. Before you buy "
				+ "it, make sure you have an empty slot in your Etc. inventory."
			)
			% [ticket[1], ticket[2]]
		)
	)
	if answer != YES:
		if answer == NO:
			await say(todo(DECLINED))
		return
	if get_mesos() < int(ticket[2]) or not give_item(ticket[0]):
		await say(todo("Are you short on money? Check whether you have an empty slot in your Etc. inventory."))
		return
	gain_mesos(-int(ticket[2]))
	await say(
		todo(
			(
				"You can insert the ticket into the #p418#. I heard there are some precious items in Area %d, but "
				+ "with traps everywhere, most people come back soon. Good luck."
			)
			% (picked + 1)
		)
	)
