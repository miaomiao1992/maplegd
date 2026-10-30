## The Kerning City Regular Cab (CW script "cab_kerningcity_400"); see [RegularCab]. Its destinations and fares are
## CW's (the user's screenshot, 2026-10-30; docs/dialogue/regular_cab.md): Lith Harbor 1,000, Perion 800, Ellinia
## 1,200, Henesys 1,200 and Sleepywood 2,500 mesos. Its citizen discount line is assumed to be the Henesys cab's.
extends RegularCab


func _init() -> void:
	town = Citizenship.KERNING
	destinations = [[10000000, 1000], [10004000, 800], [10002000, 1200], [10001000, 1200], [10005000, 2500]]
