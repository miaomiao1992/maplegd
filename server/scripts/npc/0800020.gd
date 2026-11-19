## Timmy of the Moon Bunny's Rice Cake party quest (CW script "PQ_02_bonus_800020"; field.md "Field effects and KPQ"
## 4), one script on every map he stands on (see [MoonBunnyPartyQuest]); whoever he sends away loses its leftover
## seeds and rice cakes:
## - The run's Shortcut (80003100): he lets a character leave for Back to Town.
## - Pig Town (80003200): he sends the character on to the shared Shortcut (80003400) before the time is up.
## - Back to Town (80003300): he sends the character back to Henesys Park.
## CW's lines aren't known: every line is a stand-in tagged TODO_DIALOG until CW's are transcribed
## (docs/dialogue/PQ_02_bonus_800020.md).
extends NpcScript


func talk() -> void:
	var map_id: int = session.field.map_id if session.field != null else 0
	match Assets.get_map_template(map_id):
		MoonBunnyPartyQuest.LOBBY_MAP:
			var question: String = todo(
				"Hello there, I'm Timmy. If you leave now, you can't come back to your party. Do you want to leave?"
			)
			if await ask_yes_no(question) == YES:
				_send(map_id - MoonBunnyPartyQuest.LOBBY_MAP + MoonBunnyPartyQuest.EXILE_MAP)
		MoonBunnyPartyQuest.BONUS_MAP:
			if await ask_yes_no(todo("Have you had enough of the pigs? Do you want to leave this map?")) == YES:
				_send(MoonBunnyPartyQuest.EXCHANGE_MAP)
		MoonBunnyPartyQuest.EXILE_MAP:
			await say(todo("That's too bad. I'll take you back to town. See you next time."))
			_send(MoonBunnyPartyQuest.HENESYS_PARK)


## Takes the character's seeds and rice cakes and sends it to [param map_id].
func _send(map_id: int) -> void:
	MoonBunnyPartyQuest.take_quest_items(session)
	warp(map_id)
