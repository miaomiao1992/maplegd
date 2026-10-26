## The Construction Site B2 treasure chest (CW script "treasure_chest_421"), Nexon's "subway_get2": Shumi's Roll of
## Cash for his second quest (10313), else Garnet to Topaz Ore. See [SubwayChest].
extends SubwayChest


func _init() -> void:
	quest_id = 10313
	quest_item = 4031040
	ores = [4020000, 4020001, 4020002, 4020003, 4020004, 4020005, 4020006]
	found_line = (
		"Looking closely into the #p421#, there seems to be a stack of papers in there. You reached out "
		+ "and... aha! A huge stack of money."
	)
	full_line = (
		"Looking closely into the #p421#, there seems to be a stack of papers, but since your Etc. "
		+ "inventory is full, you can't reach it."
	)
	already_line = "You already have the stack of money. You looked further and found nothing."
