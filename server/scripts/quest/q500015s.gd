## Moon Bunny's Rice Cake, the start (CW script "q500015s"): Tory in Henesys Park asks for a clear of the party
## quest. A permanent event quest (by choice): CW's script is server-side, so this stand-in follows the quest's own
## text (M). Lines tagged TODO_DIALOG (docs/dialogue/q500015.md). The quest has no end script: it completes at Tory
## once the server's "cleared once" mark is set ([method ServerQuests.complete], [MoonBunnyPartyQuest]).
extends EventQuestScript


func talk() -> void:
	if (
		await say(
			todo("Hi there, I'm Tory. I'm bored. Anything fun to do? Oh! I know just the thing for you."),
			false,
			true,
		)
		!= NEXT
	):
		return
	if await ask_accept(
		todo(
			"The Moon Bunny is making rice cakes on #b#m%d##k. " % MoonBunnyPartyQuest.STAGE_MAP
			+ "Could you clear #bMoon Bunny's Rice Cake#k once with a party? "
			+ "I'll give you a #b#t%d##k for it." % MoonBunnyPartyQuest.QUEST_REWARD
		)
	) != YES:
		return
	start_quest()
