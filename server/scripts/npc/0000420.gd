## The Construction Site B1 treasure chest (CW script "treasure_chest_420"), Nexon's "subway_get1": Shumi's Coin for
## his first quest (10312), else Bronze to Orihalcon Ore. See [SubwayChest].
extends SubwayChest


func _init() -> void:
	quest_id = 10312
	quest_item = 4031039
	ores = [4010000, 4010001, 4010002, 4010003, 4010004, 4010005]
	found_line = (
		"Looking closely into the #p420#, there seems to be a shiny object. You reached out and managed to "
		+ "grab a small coin."
	)
	full_line = (
		"Looking closely into the #p420#, there seems to be a shiny object, but since your Etc. inventory "
		+ "is full, you can't reach it."
	)
	already_line = "You already have the coin. You looked further and found nothing."
