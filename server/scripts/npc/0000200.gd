## The Henesys Regular Cab (CW script "cab_henesys_200"). Destinations and fares from Nexon's "taxi2"
## (OpenMG v12 Scripts/taxi.s); see [RegularCab].
extends RegularCab


func _init() -> void:
	town = Citizenship.HENESYS
	destinations = [[10000000, 800], [10004000, 1000], [10002000, 1000], [10003000, 1200]]
