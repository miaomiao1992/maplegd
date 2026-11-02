## Rain, in Amherst (CW script "npc_19"): three pages about Amherst, Southperry and Perion. All are CW's lines (the
## user's live screenshots, 2026-11-02; docs/dialogue/19.md).
extends NpcScript

const PAGES: Array[String] = [
	(
		"This is the town called #bAmherst#k, located at the northeast part of the Maple Island. You know that Maple "
		+ "Island is for Beginners, right? I'm glad there are only weak monsters around this place."
	),
	(
		"If you want to get stronger, then go to #bSouthperry#k, where there's a harbor, ride on the gigantic ship "
		+ "and head to the place called #bVictoria Island#k. It's incomparable in size compared to this tiny island."
	),
	(
		"On Victoria Island, you can choose your job. There's a place...#bPerion#k, was it...? A bare, desolate town "
		+ "where warriors live. They call it a 'highland'...what kind of a place could that be?"
	),
]


func talk() -> void:
	await say_pages(PAGES, false, false)
