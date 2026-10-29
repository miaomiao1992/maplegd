## Chrishrama, Sleepywood's Arcforge master (CW script "chrishrama_602"). Once her apprenticeship (quest 80023) is
## done, her Arcforge questions menu and its five answers are CW's (the user's live recordings, 2026-10-29;
## docs/dialogue/602.md); before it she says her String line ([NpcStringTalk], tagged TODO_DIALOG).
extends NpcStringTalk

const APPRENTICE_QUEST: int = 80023
const MENU: String = (
	"Arcforge training is going well, I hope? If you have any questions about Arcforge, feel free to ask.\r\n"
	+ "#L0##bWhat is Arcforging?#l\r\n#L1#How can I raise my Arcforge skill level?#l\r\n"
	+ "#L2#How can I obtain materials needed for Arcforging?#l\r\n#L3#Please tell me about Arcane Station.#l\r\n"
	+ "#L4#Please tell me about Scroll Crafting Catalyst.#l#k"
)
const ANSWERS: Array[String] = [
	(
		"Arcforging is a craft that works with gemstones--crystallized forms of many powers. Through it, one can create "
		+ "equipment touched by magic, as well as scrolls that grant special abilities to gear. One must be able to see "
		+ "the flow of nature and handle it with care."
	),
	(
		"If you wish to raise your Arcforge skill level, the foundation is simple: continue crafting and gain experience "
		+ "through practice. There is no clearer path than repeated effort. At times, helping the villagers may lead "
		+ "them to share their knowledge with you."
	),
	(
		"Gemstones needed for Arcforging can often be obtained by defeating various monsters. They may also be rewards "
		+ "for helping villagers. Some materials may be gained through Tailoring or Weaponcrafting. But if such things "
		+ "feel troublesome, buying them from other adventurers might be the easiest way."
	),
	(
		"To create through any craft, the proper tools are required. For Arcforging, Arcane Station is essential. On "
		+ "Victoria Island, you will find Arcane Station here in Sleepywood."
	),
	(
		"I am surprised you have already heard of the Scroll Crafting Catalyst. When used to create scrolls, it allows "
		+ "far stronger results than ordinary work. Yet it is unstable--while the scroll becomes more powerful, the "
		+ "chance of success becomes lower. Such things always carry both gain and loss."
	),
]


func talk() -> void:
	if get_quest_state(APPRENTICE_QUEST) != QuestRecords.State.COMPLETED:
		await super()
		return
	var choice: int = await ask_menu(MENU)
	if choice < 0 or choice >= ANSWERS.size():
		return
	# Each answer has Next, which ends the chat (live).
	await say(ANSWERS[choice], false, true)
