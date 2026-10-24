## KPQ's next00 portal on each stage (field.md "Field effects and KPQ": pt 14, script PQ_01_nextstage_portal): once
## the stage is cleared it leads to the next stage of the same run; before that nothing happens (assumed: CW's
## refusal, if any, is server-side).
extends PortalScript


func enter() -> void:
	var run: KerningPartyQuest = server.party_quests.get_run_of_map(get_map_id())
	if run == null:
		return
	var stage: int = run.get_stage(get_map_id())
	if stage >= 1 and stage < KerningPartyQuest.BONUS_STAGE and run.cleared.get(stage, false):
		warp(run.get_map(stage + 1))
