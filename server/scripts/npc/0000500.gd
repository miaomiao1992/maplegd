## The Perion Regular Cab (CW script "cab_perion_500"); see [RegularCab]. Its destinations and fares are CW's (the
## user's screenshot, 2026-10-30; docs/dialogue/regular_cab.md): Lith Harbor 1,200, Henesys 1,200, Ellinia 1,000,
## Kerning City 800 and Sleepywood 2,500 mesos.
extends RegularCab


func _init() -> void:
	destinations = [[10000000, 1200], [10001000, 1200], [10002000, 1000], [10003000, 800], [10005000, 2500]]
