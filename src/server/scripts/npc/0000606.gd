## The Hotel Receptionist at the Sleepywood Hotel (CW script "hotel_receptionist_606"): the Regular Sauna for 499
## mesos, the VIP Sauna for 999. The lines are CW's (live recordings, 2026-10-29; docs/dialogue/606.md), but the
## too-few-mesos line, which follows Nexon's "hotel1" (OpenMG v12 Scripts/victoria3.s) and is tagged TODO_DIALOG.
extends NpcScript

## [map, price] per menu item.
const SAUNAS: Array = [[10005002, 499], [10005003, 999]]
const WELCOME: String = (
	"Welcome to the Sleepywood Hotel. Our hotel works hard to bring you the best service at all times. If you're "
	+ "tired and worn out from hunting, how about a relaxing stay here?"
)
const MENU: String = (
	"We offer two kinds of rooms for service. Please choose the one of your liking.\r\n"
	+ "#L0##bRegular sauna (499 Mesos per use)#k#l\r\n#L1##bVIP sauna (999 Mesos per use)#k#l"
)
const REGULAR: String = (
	"You've chosen the regular sauna. Your HP and MP will recover fast and you can even purchase some items "
	+ "there. Are you sure you want to go in?"
)
const VIP: String = (
	"You've chosen the VIP sauna. Your HP and MP will recover even faster than that of the regular sauna, and "
	+ "you can even find a special item in there. Are you sure you want to go in?"
)
const OTHER: String = "We offer other kinds of services, too, so please think carefully and then make your decision."


func talk() -> void:
	if await say(WELCOME, false, true) != NEXT:
		return
	var choice: int = await ask_menu(MENU)
	if choice < 0 or choice >= SAUNAS.size():
		return
	var answer: int = await ask_yes_no(REGULAR if choice == 0 else VIP)
	if answer == NO:
		# Live shows Next on this last page.
		await say(OTHER, false, true)
		return
	if answer != YES:
		return
	var price: int = int(SAUNAS[choice][1])
	if not gain_mesos(-price):
		await say(
			todo(
				"I'm sorry. It looks like you don't have the money. Staying at our hotel costs at least %d " % price
				+ "mesos."
			)
		)
		return
	warp(int(SAUNAS[choice][0]))


static func get_teleports(_from_map: int) -> Array[int]:
	var maps: Array[int] = []
	for sauna: Array in SAUNAS:
		maps.append(int(sauna[0]))
	return maps
