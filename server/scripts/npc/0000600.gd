## The Sleepywood Regular Cab (CW script "cab_sleepywood_600"), new in CW; see [RegularCab]. Its destinations, fares
## and lines are CW's (the user's live recording, 2026-10-29; docs/dialogue/600.md): Henesys, Ellinia, Kerning City and
## Perion, 2,500 mesos each. The Beginner menu and the too-few-mesos line weren't recorded (still stand-ins).
extends RegularCab


func _init() -> void:
	destinations = [[10001000, 2500], [10002000, 2500], [10003000, 2500], [10004000, 2500]]
	greeting = (
		"How's it going? I drive the Regular Cab. If you want to go from town to town safely and fast, then ride our "
		+ "cab. We'll gladly take you to your destination for an affordable price."
	)
	menu = "Choose your destination, for fees will change from place to place."
	declined = "There's a lot to see in this town, too. Come back and find us when you need to go to a different town."
	question = (
		"You don't have anything else to do here, huh? Do you really want to go to #b#m%d##k? It'll cost you "
		+ "#b%d mesos#k."
	)
