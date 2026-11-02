## Bari, on Maple Island (CW script "npc_14"; new in CW): two pages about Southperry and the ship's fare. Both are CW's
## lines (the user's live screenshots, 2026-11-02; docs/dialogue/14.md).
extends NpcScript

const PAGES: Array[String] = [
	(
		"This town is called #bSouthperry#k, located east of Maple Island. Don't you want to make the job advancement "
		+ "and battle much stronger monsters? Then get on the ship around here and head over to #bVictoria Island#k."
	),
	(
		"You'll need 150 Mesos, but that's not much... You can collect them by taking out the monsters around the "
		+ "island. You can even sell items at stores around town."
	),
]


func talk() -> void:
	await say_pages(PAGES, false, false)
