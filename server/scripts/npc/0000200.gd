## The Henesys Regular Cab (CW script "cab_henesys_200"); see [RegularCab]. Its destinations and fares are CW's (the
## user's screenshot of a Henesys citizen's menu, 2026-10-30; docs/dialogue/regular_cab.md): Lith Harbor 800, Perion
## 1,200, Ellinia 1,000, Kerning City 1,200 and Sleepywood 2,500 mesos, before the citizen's discount.
extends RegularCab


func _init() -> void:
	town = Citizenship.HENESYS
	destinations = [[10000000, 800], [10004000, 1200], [10002000, 1000], [10003000, 1200], [10005000, 2500]]
