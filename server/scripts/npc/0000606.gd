## The Hotel Receptionist at the Sleepywood Hotel (CW script "hotel_receptionist_606"), following Nexon's "hotel1"
## (OpenMG v12 Scripts/victoria3.s, translated): the Regular Sauna for 499 mesos, the VIP Sauna for 999. Lines
## tagged TODO_DIALOG.
extends NpcScript

const SLEEPYWOOD: int = 10005000
## [map, price] per menu item.
const SAUNAS: Array = [[10005002, 499], [10005003, 999]]
const OTHER: String = "We also offer other kinds of service. Please think it over and then decide."


func talk() -> void:
	if await say(
		todo(
			"Welcome. We're the #m%d# Hotel. Our hotel works hard to serve you better at all times. If " % SLEEPYWOOD
			+ "you're tired and worn out from hunting, how about a relaxing stay at our hotel?"
		),
		false,
		true,
	) != NEXT:
		return
	var choice: int = await ask_menu(
		todo(
			"We offer two kinds of room service. Please choose the one you prefer."
			+ "\r\n#L0##bRegular Sauna (499 mesos per use)#k#l\r\n#L1##bVIP Sauna (999 mesos per use)#k#l"
		)
	)
	if choice < 0 or choice >= SAUNAS.size():
		return
	var question: String = (
		"You've chosen the Regular Sauna. Your HP and MP will recover quickly, and you can even "
		+ "buy some items there. Are you sure you want to go in?"
		if choice == 0
		else "You've chosen the VIP "
		+ "Sauna. Your HP and MP will recover even faster than in the Regular Sauna, and you may even find a "
		+ "special item there. Are you sure you want to go in?"
	)
	var answer: int = await ask_yes_no(todo(question))
	if answer == NO:
		await say(todo(OTHER))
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
