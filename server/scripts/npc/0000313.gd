## Grendel the Really Old, the Magician Instructor (Magic Library, Ellinia; CW script "magician_313"). A new Magician
## gets a Beginner's Wooden Wand (docs/roadmap/cw-systems.md §4). The lines are v40b's (Development v40 Beta Edition,
## scripts/npc/1032001.js, AGPL-3.0), tagged TODO_DIALOG until the live CW dialog is transcribed. With A Strange and
## Familiar Wood (500000) started and its spore held, he analyzes it first: quest 500000's npcSpeech, a stand-in (M;
## the spore is taken and the progress marked for Arwen's end script).
extends FirstJobInstructor

const SPORE_QUEST: int = 500000
const SPORE: int = 4031080
const ANALYZED: String = "1"


func _init() -> void:
	job = 200
	# Beginner's Wooden Wand.
	starting_items = [1372008]
	greeting = todo("So you decided to become a #rMagician#k?")
	too_low = todo("Train a bit more and I can show you the way of the #rMagician#k.")
	final_choice = todo("It is an important and final choice. You will not be able to turn back.")
	offer = todo("Do you want to become a #rMagician#k?")
	declined = todo("Make up your mind and visit me again.")
	advanced = todo("So be it! Now go, and go with pride.")


func talk() -> void:
	var quests: QuestRecords = session.character.quests
	if (
		quests.get_state(SPORE_QUEST) == QuestRecords.State.STARTED
		and quests.started[SPORE_QUEST] != ANALYZED and count_item(SPORE) > 0
	):
		await say(
			todo(
				"Hmm, a #b#t%d##k... This is no ordinary spore. Its magic feels old, as if it came from " % SPORE
				+ "deep beneath the World Tree. Tell #p304# what I found."
			)
		)
		if take_item(SPORE):
			quests.apply(SPORE_QUEST, QuestRecords.State.STARTED, ANALYZED)
			session.send_to_client(QuestPackets.quest_record(SPORE_QUEST, QuestRecords.State.STARTED, ANALYZED))
		return
	await super()
