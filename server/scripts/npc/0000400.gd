## The Kerning City Regular Cab (CW script "cab_kerningcity_400"). Destinations and fares from Nexon's "taxi3"
## (OpenMG v12 Scripts/taxi.s); see [RegularCab].
extends RegularCab


func _init() -> void:
	town = Citizenship.KERNING
	destinations = [[10000000, 1000], [10004000, 800], [10002000, 1200], [10001000, 1000]]
