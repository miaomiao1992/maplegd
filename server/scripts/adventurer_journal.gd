## The Marks We Leave Behind's lines and trail (event quests 600004-600010; the user's live recordings 2026-10-29,
## todo-dialogue/marks_we_leave_behind): Jay's talk, each Adventurer's Journal page read (the player speaks), what
## each hidden portal finds, and Mong from Kong's sale of page 5. Reading a page completes its mark's quest when no
## NPC ends it (the Fourth Mark ends at Mong) and opens that mark's yellow portal; the portal swaps the page for the
## next one (or the last page for the Mark of the Beta) once.
class_name AdventurerJournal
extends RefCounted

const JOURNAL: int = 2430047
const MARK_OF_THE_BETA: int = 1002994
## "OBTAINED!" (UI/QuestIcon.img/4) over the item got.
const OBTAINED: String = "%s\r\n\r\n#fUI/QuestIcon.img/4/0#\r\n#i%d# #b#e#t%d# x1#n#k"

## Jay's talk (q600004s): the pages before the question, the question, then after a Yes (the journal is given as
## the last page shows).
const JAY_BEFORE: Array[String] = [
	(
		"I was pulling the old boards off the wall and this dropped out. Not hidden, exactly more like someone shoved "
		+ "it in there and never came back for it."
	),
	(
		"It's a #rjournal#k. Whoever wrote it walked all of #bVictoria Island#k, back when half of it didn't have a "
		+ "name yet. Most of the pages are torn out, though. I've read what's left about forty times."
	),
	"The last line goes:\r\n\r\n#b#e\"Every hero leaves a mark. But only those who follow the trail will find it.\"#n#k",
]
const JAY_QUESTION: String = (
	"...I've been staring at that sentence for three days. I'm not the one who's supposed to follow it.\r\n"
	+ "But #byou#k might be. #bWill you take it?#k"
)
const JAY_AFTER: Array[String] = [
	(
		"Then it's yours. Careful with the spine, it's older than both of us.\r\nI don't know where the trail starts. "
		+ "Neither did I know journals could make a person restless, and yet here we are."
	),
	(
		"Take it. And listen whoever wrote this #bdidn't leave a name#k anywhere. Not once, in any of the pages I "
		+ "have. If you find something out there anything come back and tell me. I'd like to know how the story ends, "
		+ "even if it isn't mine."
	),
]
const JAY_GIVE: String = "...Well, maybe that's the point. Names wear off. Marks don't."

## Each page read: its quest and its pages (the first one has no Back; Next on the last finishes reading).
const PAGES: Dictionary[int, Array] = {
	2430047: [
		600005,
		[
			"(You gently brush away the layer of dust settled over the worn leather cover and open the journal.)",
			(
				"#r[Every hero leaves a mark. But only those who follow the trail will find it.]#k\r\n\r\n"
				+ "Before setting out on a longer journey across Victoria Island, I wanted to seek out the quiet "
				+ "places that travelers often overlook. I ventured off the beaten track looking for a haven of my "
				+ "own, guided only by the salty breeze and distant grunting from beyond the shrubs.\r\n\r\n"
				+ "#r#e'Where the sea meets a shore guarded by little snouts.'#n#k"
			),
			(
				"Let's search along the secluded shores of Victoria Island. I will follow the scent of the tide and "
				+ "the distant chorus of snorting beasts."
			),
		],
	],
	2430048: [
		600006,
		[
			(
				"Heavy rain began to pour as dusk settled over the grassy hills. Far from the lights of town and "
				+ "without an inn in sight, I stumbled upon a solitary house tucked away from the path. The door was "
				+ "unlocked, yet no voice answered my call.\r\n\r\nFeeling like a quiet trespasser, I dried my cloak "
				+ "and rested until dawn before slipping away into the morning fog. I tucked the next page away in "
				+ "that empty room.\r\n\r\n#r#e'I spent one night beneath a stranger's roof.'#n#k"
			),
			(
				"A stranger's roof... It sounds like an unattended house tucked away somewhere near the grassy "
				+ "outskirts. Let's search for an unfamiliar dwelling where an uninvited guest might have spent the "
				+ "night. Then let's investigate the area around that house."
			),
		],
	],
	2430049: [
		600007,
		[
			(
				"Leaving the quiet plains behind, I lost myself beneath the sprawling canopy of the ancient woods. "
				+ "Towering green giants stretched so high they seemed to swallow the sky. Weary from the winding "
				+ "paths below, I climbed high above the moss-covered roots to rest in the quiet boughs.\r\n\r\n"
				+ "Up where the wind whispers through ancient leaves, I left my next note in the branches of a quiet "
				+ "tree.\r\n\r\n#r#e'The forest remembers what the traveler forgets.'#n#k"
			),
			(
				"A forest that remembers... Let's head deep into the ancient woods and search among the high "
				+ "branches of the trees."
			),
		],
	],
	2430050: [
		600008,
		[
			(
				"Descending from the towering canopy, the air turned cool and damp with smog. I wandered into a city "
				+ "veiled in deep fog and twilight, where footsteps fell silent and unseen eyes watched from every "
				+ "alley. In a place where trust is scarce, only the clinking of coin seems to loosen cautious "
				+ "tongues.\r\n\r\nI slipped into the dark underbelly of the town and entrusted my next page to a "
				+ "hand waiting in the gloom—for a humble handful of mesos.\r\n\r\n"
				+ "#r#e'Where shadows gather, leave no coin unturned.'#n#k"
			),
			(
				"Shadows and coins... It sounds like dealing with shady folks in a dark corner. Let's look around "
				+ "some alleyways to find the next trail."
			),
		],
	],
	2430051: [
		600009,
		[
			(
				"Leaving the dim alleys behind, the paved trails soon gave way to cracked earth and jagged red rocks. "
				+ "Far beyond the fences that keep travelers safe, the heavy stomping of hooves and fierce snorts "
				+ "echoed across the arid canyon. I had wandered deep into the territory of untamed beasts.\r\n\r\n"
				+ "Startled by a sudden charge, I dropped my journal, and the brittle parchment tore away into the "
				+ "dust.\r\n\r\n#r#e'Beyond the familiar path, the wild ones roam.'#n#k"
			),
			(
				"Beyond the familiar path... It sounds like the rocky lands where savage beasts roam free. Let's track "
				+ "down the wild ones."
			),
		],
	],
	2430052: [
		600010,
		[
			(
				"My long journey across Victoria Island was finally drawing to a close. Turning away from the sunlit "
				+ "surface, I descended deep underground where darkness swallowed the light. Down in the damp "
				+ "caverns, countless tiny creatures marched steadily along the rock walls, quietly carving out "
				+ "forgotten trails.\r\n\r\nFollowing those quiet guides deeper into the earth, I found a secret "
				+ "haven untouched by time and left my greatest treasure there.\r\n\r\n"
				+ "#r#e'Beneath the earth, even the smallest footsteps may lead the way.'#n#k"
			),
			(
				"Small footsteps beneath the earth... Let's follow them deep underground, all the way to the final "
				+ "treasure."
			),
		],
	],
}

## Each portal's find: its quest → [the page held, the item found, the find line, the line as it's got].
const FINDS: Dictionary[int, Array] = {
	600005: [2430047, 2430048, "lying on the ground."],
	600006: [2430048, 2430049, "lying on the ground."],
	600007: [2430049, 2430050, "behind the tree."],
	600009: [2430051, 2430052, "behind the tree."],
}
const FOUND_PAGE: String = "Searching through the thick bushes, I found the #i%d# #b#t%d##k %s"
const READ_PAGE: String = "Let's take a look at what is written inside the #i%d# #t%d#."
## The last portal (600010): the Mark of the Beta.
const FOUND_MARK: String = "I found it... This is the #i%d# #r#e#t%d##n#k!"
const GOT_MARK: String = (
	"As I gently lift the bandana, a faint whisper seems to echo softly across the quiet chamber:\r\n\r\n"
	+ "#r#e'May this mark forever remind you that every step you take carves the future of Maple World.'#n#k\r\n\r\n"
	+ "The long journey has finally come to an end.\r\nI will wear this mark with pride, as a true pioneer.\r\n\r\n"
	+ "#fUI/QuestIcon.img/4/0#\r\n#i%d##b#t%d# x1#k"
)

## Mong from Kong (q600008e): page 5 for 10 mesos.
const MONG_PITCH: String = (
	"Heh, I recognize that look in your eye. You're tracking down something ancient, aren't you? As it happens, I "
	+ "picked up a strange piece of scribble from an eccentric wanderer quite some time ago. But nothing in this city "
	+ "comes for free, friend."
)
const MONG_PRICE: String = "Hand over a humble fee of #r10 Mesos#k, and this piece of junk is all yours."
const MONG_NO: String = "Tch, cheapskate. If 10 mesos is too steep for you, go back to picking apples in the meadows."
const MONG_YES: String = "Wise decision. Hold your horses while I count the coin."
const MONG_GIVE: String = (
	"Clink! Ten clean mesos. A deal's a deal. Here's that wrinkled scrap of paper. Don't go around telling people "
	+ "where you got it."
)


## The "OBTAINED!" page for [param item_id] after [param text].
static func obtained(text: String, item_id: int) -> String:
	return OBTAINED % [text, item_id, item_id]


## Whether portal quest [param quest_id]'s find was already taken (its quest-ex record says so).
static func is_found(ex: Dictionary, quest_id: int) -> bool:
	return str(ex.get(quest_id, "")) == "1"
