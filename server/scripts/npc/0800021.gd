## Growlie of the Moon Bunny's Rice Cake party quest (CW script "PQ_02_growlie_800021"; field.md "Field effects and
## KPQ" 4), on Primrose Hill (see [MoonBunnyPartyQuest]): the leader hands him the rice cakes, which clears the
## stage ([method MoonBunnyPartyQuest.hand_in_cakes]); he also lets a character leave for Back to Town (the hill has
## no other way out). CW's lines aren't known: every line is a stand-in tagged TODO_DIALOG until CW's are transcribed
## (docs/dialogue/PQ_02_growlie_800021.md).
extends NpcScript

const HAND_IN: int = 0
const LEAVE: int = 1


func talk() -> void:
	var map_id: int = session.field.map_id if session.field != null else 0
	var run: MoonBunnyPartyQuest = server.party_quests.get_moon_bunny_run(map_id)
	if run != null and run.phase == MoonBunnyPartyQuest.Phase.CLEARED:
		await say(todo("Mmmm... delicious! Thanks to you, I'm full. I'll send you somewhere nice in a moment."))
		return
	var choice: int = await ask_menu(
		todo(
			"Growl! I'm Growlie, and I'm hungry. I won't eat ya if you bring me #b%d #t%d#s#k~\r\n"
			% [MoonBunnyPartyQuest.CAKES_NEEDED, MoonBunnyPartyQuest.RICE_CAKE]
			+ "#L%d##bI brought the #t%d#s.#l\r\n" % [HAND_IN, MoonBunnyPartyQuest.RICE_CAKE]
			+ "#L%d#I want to leave.#l#k" % LEAVE
		)
	)
	if choice == LEAVE:
		if await ask_yes_no(todo("If you leave now, you can't come back to your party. Do you want to leave?")) == YES:
			MoonBunnyPartyQuest.take_quest_items(session)
			warp(map_id - MoonBunnyPartyQuest.STAGE_MAP + MoonBunnyPartyQuest.EXILE_MAP)
		return
	if choice != HAND_IN:
		return
	var result: MoonBunnyPartyQuest.HandInResult = (
		run.hand_in_cakes(session) if run != null else MoonBunnyPartyQuest.HandInResult.NOT_RUNNING
	)
	match result:
		MoonBunnyPartyQuest.HandInResult.CLEARED:
			await say(todo("Mmmm... delicious! Thanks to you, I'm full. I'll send you somewhere nice in a moment."))
		MoonBunnyPartyQuest.HandInResult.NOT_LEADER:
			await say(todo("Have the #bleader of your party#k bring me the #t%d#s." % MoonBunnyPartyQuest.RICE_CAKE))
		MoonBunnyPartyQuest.HandInResult.TOO_FEW:
			await say(
				todo(
					"That's not enough! Bring me #b%d #t%d#s#k."
					% [MoonBunnyPartyQuest.CAKES_NEEDED, MoonBunnyPartyQuest.RICE_CAKE]
				)
			)
		MoonBunnyPartyQuest.HandInResult.NOT_RUNNING:
			await say(todo("There's nothing for me to eat here anymore."))
