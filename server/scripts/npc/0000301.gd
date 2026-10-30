## The Ellinia Regular Cab (CW script "cab_ellinia_301"); see [RegularCab]. Its destinations and fares are CW's (the
## user's screenshot, 2026-10-30; docs/dialogue/regular_cab.md): Lith Harbor 1,200, Perion 1,000, Henesys 1,000,
## Kerning City 1,200 and Sleepywood 2,500 mesos.
extends RegularCab


func _init() -> void:
	destinations = [[10000000, 1200], [10004000, 1000], [10001000, 1000], [10003000, 1200], [10005000, 2500]]
