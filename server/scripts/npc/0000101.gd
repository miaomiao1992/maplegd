## Phil, Lith Harbor's cab driver (CW script "npc_101"). Destinations and fares from Nexon's "rithTeleport"
## (OpenMG v12 Scripts/victoria0.s), whose town guide menu isn't carried over yet; see [RegularCab].
extends RegularCab


func _init() -> void:
	destinations = [[10004000, 1200], [10002000, 1200], [10001000, 800], [10003000, 1000]]
	greeting = todo(
		"Do you want to head over to some other town? With a little money involved, I can make it "
		+ "happen. It's a tad expensive, but I run a special 90% discount for beginners."
	)
	beginner_menu = todo("There's a special 90% discount for all beginners. Alright, where would you want to go?")
	menu = todo(
		"Oh, you aren't a beginner, huh? Then I'm afraid I may have to charge you full price. Where would "
		+ "you like to go?"
	)
