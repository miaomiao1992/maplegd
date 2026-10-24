## Lakelis, KPQ's entrance in Kerning City (CW script "PQ_01_enter_800000"; field.md "Field effects and KPQ"): the
## party leader starts a run ([method PartyQuests.start_kpq]). The lines follow v40b's Lakelis (Development v40 Beta
## Edition, scripts/npc/9020000.js, AGPL-3.0) and KiniroMS's refusals by way of argonms (party1_enter.js), adapted
## to CW's rules (exactly 4 members, level 21+, channels 3-12), tagged TODO_DIALOG until CW's are transcribed.
extends NpcScript


func talk() -> void:
	var result: PartyQuests.StartResult = server.party_quests.start_kpq(session)
	match result:
		PartyQuests.StartResult.NO_PARTY, PartyQuests.StartResult.NOT_LEADER:
			await say(todo("How about you and your party members collectively beating a quest? Here you'll find "
					+ "obstacles and problems where you won't be able to beat it without great teamwork.  If you want "
					+ "to try it, please tell the #bleader of your party#k to talk to me."))
		PartyQuests.StartResult.WRONG_CHANNEL:
			await say(todo("This party quest can only be done on channels 3 to 12. Please change channels and try "
					+ "again."))
		PartyQuests.StartResult.NOT_FOUR:
			await say(todo("Your party is not a party of four. Please come back when you have four party members."))
		PartyQuests.StartResult.LEVEL:
			await say(todo("Someone in your party is below level 21. Please double-check."))
		PartyQuests.StartResult.FULL:
			await say(todo("Some other party has already gotten in to try clearing the quest. Please try again "
					+ "later."))
