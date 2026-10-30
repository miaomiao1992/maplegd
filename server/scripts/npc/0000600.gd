## The Sleepywood Regular Cab (CW script "cab_sleepywood_600"), new in CW; see [RegularCab]. Its destinations, fares
## and lines are CW's (the user's live recording, 2026-10-29, and screenshot, 2026-10-30; docs/dialogue/600.md):
## Henesys, Ellinia, Kerning City and Perion, 2,500 mesos each, listed in the default gray with grouped fares unlike
## the town cabs. The Beginner menu wasn't recorded (still a stand-in); the too-few-mesos line is assumed to be the
## town cabs'.
extends RegularCab


func _init() -> void:
	destinations = [[10001000, 2500], [10002000, 2500], [10003000, 2500], [10004000, 2500]]
	blue_items = false
	grouped_fares = true
	greeting = (
		"How's it going? I drive the Regular Cab. If you want to go from town to town safely and fast, then ride our "
		+ "cab. We'll gladly take you to your destination for an affordable price."
	)
