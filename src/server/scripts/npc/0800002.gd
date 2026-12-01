## Nella, KPQ's exit (CW script "PQ_01_exit_800002"; field.md "Field effects and KPQ"), on every KPQ map: on a stage
## she lets the character leave for the exit map; on the exit map she sends it back to Kerning City and takes its
## coupons and passes. The lines follow KiniroMS by way of argonms (party1_out.js), tagged TODO_DIALOG until CW's
## are transcribed.
extends NpcScript

const KERNING_CITY: int = 10003000


func talk() -> void:
	var map_id: int = session.field.map_id if session.field != null else 0
	if map_id == KerningPartyQuest.EXIT_MAP:
		await say(todo("See you next time."))
		for item_id: int in [KerningPartyQuest.COUPON, KerningPartyQuest.PASS]:
			var held: int = count_item(item_id)
			if held > 0:
				take_item(item_id, held)
		warp(KERNING_CITY)
		return
	var run: KerningPartyQuest = server.party_quests.get_run_of_map(map_id)
	var bonus: bool = run != null and run.get_stage(map_id) == KerningPartyQuest.BONUS_STAGE
	var question: String = (
		todo("Are you ready to leave this map?")
		if bonus
		else todo(
			"Once you leave the map, "
			+ "you'll have to restart the whole quest if you want to try it again.  Do you still want to leave this "
			+ "map?"
		)
	)
	if await ask_yes_no(question) == YES:
		warp(KerningPartyQuest.EXIT_MAP)


static func get_teleports(_from_map: int) -> Array[int]:
	return [KERNING_CITY, KerningPartyQuest.EXIT_MAP]
