## Jane, in Lith Harbor (CW script "jane_103"; CW moved her potion trades into quests 10002-10005). Before quest 10002
## is done she says CW's line about her dream (the user's live screenshot, 2026-10-30; docs/dialogue/103.md); after
## it her String "d1" ([NpcStringTalk], tagged TODO_DIALOG: not recorded yet).
extends NpcStringTalk

const DREAM: String = (
	"My dream is to travel everywhere, much like you. My father, however, does not allow me to do it, because he "
	+ "thinks it's very dangerous. He may say yes, though, if I show him some sort of proof that I'm not the weak girl "
	+ "he thinks I am..."
)


func _init() -> void:
	done_quest = 10002


func talk() -> void:
	if get_quest_state(done_quest) == QuestRecords.State.COMPLETED:
		await super.talk()
		return
	await say(DREAM)
