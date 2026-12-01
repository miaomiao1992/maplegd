## The Construction Site B3 treasure chest (CW script "treasure_chest_422"), Nexon's "subway_get3": Shumi's Sack of
## Cash for his third quest (10314), else Gold, Diamond or Black Crystal Ore. See [SubwayChest].
extends SubwayChest


func _init() -> void:
	quest_id = 10314
	quest_item = 4031041
	ores = [4010006, 4020007, 4020008]
	found_line = (
		"Looking closely into the #p422#, there seems to be a sack of something with a shiny object in it. "
		+ "You reached out and managed to grab a heavy sack of coins."
	)
	full_line = (
		"Looking closely into the #p422#, there seems to be a sack of something with a shiny object in it, "
		+ "but since your Etc. inventory is full, you can't reach it."
	)
	already_line = "You already have the sack of coins. You looked further and found nothing."
