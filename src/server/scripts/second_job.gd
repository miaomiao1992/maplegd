## The 2nd-job advancement paths (decomp/spec/field.md "Ships and instanced maps" 2; docs/roadmap/cw-systems.md §4),
## by 1st-job class: the quest chain 20x00-20x03 (x00 at the town instructor, x01 the letter, x02 the test, x03 the
## Proof of a Hero back to town), the Job Instructor, the test map (instanced, 100 copies), the Dark Marble and the
## Proof of a Hero, and the branches with the names the stand-in dialog uses. The quests' scripts (x02s / f / e,
## x03e) and the test maps' guides read it.
class_name SecondJob
extends RefCounted

## Dark Marbles the test asks for.
const MARBLES: int = 30
## class job → its path.
const PATHS: Dictionary = {
	100: {
		"test_map": 80001300,
		"marble": 4031017,
		"proof": 4031018,
		"town_npc": 511,
		"instructor": 514,
		"branches": [[110, "Fighter"], [120, "Page"], [130, "Spearman"]],
	},
	200: {
		"test_map": 80001100,
		"marble": 4031019,
		"proof": 4031020,
		"town_npc": 313,
		"instructor": 319,
		"branches": [[210, "Fire/Poison Wizard"], [220, "Ice/Lightning Wizard"], [230, "Cleric"]],
	},
	300: {
		"test_map": 80001000,
		"marble": 4031021,
		"proof": 4031022,
		"town_npc": 221,
		"instructor": 227,
		"branches": [[310, "Hunter"], [320, "Crossbowman"]],
	},
	400: {
		"test_map": 80001200,
		"marble": 4031023,
		"proof": 4031024,
		"town_npc": 411,
		"instructor": 424,
		"branches": [[410, "Assassin"], [420, "Bandit"]],
	},
}


## The path of [param class_job] (100, 200, 300 or 400), empty for any other job.
static func get_class_path(class_job: int) -> Dictionary:
	return PATHS.get(class_job, { })
