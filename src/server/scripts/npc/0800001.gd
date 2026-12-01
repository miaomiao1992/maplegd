## Cloto, KPQ's stage keeper (CW script "PQ_01_play_800001"; field.md "Field effects and KPQ"), on stages 1-5 (see
## [KerningPartyQuest]):
## - Stage 1: the leader hands in a pass per other member; each other member gets a question and trades the answer's
##   number of coupons for a pass.
## - Stages 2-4: the leader asks her to check the three members on the ropes / platforms / barrels.
## - Stage 5: the leader hands in the 10 passes; afterwards each member gets a Companion's Magic Box and goes on to
##   the bonus stage.
## The lines follow KiniroMS by way of argonms (party1_play.js), tagged TODO_DIALOG until CW's are transcribed.
extends NpcScript

const REWARD_BOX: int = 2430000
const CLEARED: String = "You all have cleared the quest for this stage. Use the portal to move to the next stage..."
const ASK_LEADER: String = "Please have the party leader talk to me."
## Stages 2-4: what the spots are, what members do on them, and what doesn't count.
const STAGE_NAMES: Array[String] = ["2nd", "3rd", "4th"]
const SPOTS: Array[String] = ["ropes", "platforms", "barrels"]
const VERBS: Array[String] = ["hang", "stand", "stand"]
const DONTS: Array[String] = [
	"hang on the ropes too low",
	"stand too close to the edges",
	"stand too close to the edges",
]

var _run: KerningPartyQuest
var _stage: int = 0


func talk() -> void:
	var map_id: int = session.field.map_id if session.field != null else 0
	_run = server.party_quests.get_run_of_map(map_id)
	if _run == null:
		return
	_stage = _run.get_stage(map_id)
	var leader: bool = get_character().id == _run.get_leader_id()
	match _stage:
		1:
			if leader:
				await _stage_one_leader()
			else:
				await _stage_one_member()
		2, 3, 4:
			await _spot_stage(leader)
		5:
			await _last_stage(leader)


func _stage_one_leader() -> void:
	if _run.cleared.get(1, false):
		await say(todo(CLEARED))
		return
	var key: String = "1-leader"
	if not _run.introduced.get(key, false):
		_run.introduced[key] = true
		await say(
			todo(
				"Hello. Welcome to the first stage. Look around and you'll see Ligators wandering around. When "
				+ "you defeat them, they will cough up a #bcoupon#k. Every member of the party other than the leader "
				+ "should talk to me, get a question, and gather up the same number of #bcoupons#k as the answer to "
				+ "the question I'll give to them.\r\nIf you gather up the right amount of #bcoupons#k, I'll give the "
				+ "#bpass#k to that player. Once all the party members other than the leader gather up the #bpasses#k "
				+ "and give them to the leader, the leader will hand over the #bpasses#k to me, clearing the stage in "
				+ "the process. The faster you take care of the stages, the more stages you'll be able to challenge. "
				+ "So I suggest you take care of things quickly and swiftly. Well then, best of luck to you."
			)
		)
		return
	var needed: int = _run.members.size() - 1
	if count_item(KerningPartyQuest.PASS) < needed:
		await say(
			todo(
				(
					"I'm sorry, but you are short on the number of passes. You need to give me the right number "
					+ "of passes; it should be the number of members of your party minus the leader, #b%d passes#k to "
					+ "clear the stage. Tell your party members to solve the questions, gather up the passes, and give "
					+ "them to you."
				)
				% needed
			)
		)
		return
	take_item(KerningPartyQuest.PASS, needed)
	_run.clear(1)
	await say(
		todo(
			(
				"You gathered up #b%d passes#k! Congratulations on clearing the stage! I'll make the portal "
				+ "that sends you to the next stage. There's a time limit on getting there, so please hurry. "
				+ "Best of luck to you all!"
			)
			% needed
		)
	)


func _stage_one_member() -> void:
	var character_id: int = get_character().id
	if _run.cleared.get(1, false):
		await say(todo(CLEARED))
		return
	if not _run.questions.has(character_id):
		_run.questions[character_id] = randi() % KerningPartyQuest.QUESTIONS.size()
		await say(
			todo(
				"Here, you need to collect #bcoupons#k by defeating the same number of Ligators as the answer "
				+ "to the questions asked individually."
			),
			false,
			true,
		)
		await say(todo("Here's the question. " + KerningPartyQuest.QUESTIONS[_run.questions[character_id]]), true)
		return
	if _run.passed.get(character_id, false):
		await say(
			todo(
				"Please hand your pass to your leader and have your leader contact me once all passes are "
				+ "collected in order to advance to the next stage."
			)
		)
		return
	var question: int = _run.questions[character_id]
	var answer: int = KerningPartyQuest.ANSWERS[question]
	if count_item(KerningPartyQuest.COUPON) != answer:
		await say(
			todo(
				(
					"I'm sorry, but that is not the right answer! Please have the correct number of coupons in "
					+ "your inventory. Here's the question again : #b%s#k"
				)
				% KerningPartyQuest.QUESTIONS[question]
			)
		)
		return
	take_item(KerningPartyQuest.COUPON, answer)
	give_item(KerningPartyQuest.PASS)
	_run.passed[character_id] = true
	await say(
		todo(
			"That's the right answer! For that you have just received a #bpass#k. Please hand it to the "
			+ "leader of the party."
		)
	)


func _spot_stage(leader: bool) -> void:
	var index: int = _stage - 2
	if _run.cleared.get(_stage, false):
		await say(todo(CLEARED))
		return
	if not leader:
		await say(todo(ASK_LEADER))
		return
	var key: String = "%d-leader" % _stage
	if not _run.introduced.get(key, false):
		_run.introduced[key] = true
		var spots: String = SPOTS[index]
		var verb: String = VERBS[index]
		await say(
			todo(
				(
					"Hi. Welcome to the {stage} stage. Next to me, you'll see a number of {spots}. Out of "
					+ "these {spots}, #b3 are connected to the portal that sends you to the next stage#k. All "
					+ "you need to do is have #b3 party members find the correct {spots} and {verb} on "
					+ "them.#k\r\nBUT, it doesn't count as an answer if you {dont}; please be near the middle "
					+ "of the {spots} to be counted as a correct answer. Also, only 3 members of your party "
					+ "are allowed on the {spots}. Once they are {verb}ing on them, the leader of the party "
					+ "must #bdouble-click me to check and see if the answer's correct or not#k. Now, find the "
					+ "right {spots} to {verb} on!"
				).format({ "stage": STAGE_NAMES[index], "spots": spots, "verb": verb, "dont": DONTS[index] })
			)
		)
		return
	match _run.check_spots(_stage):
		KerningPartyQuest.SpotResult.RIGHT:
			_run.clear(_stage)
		KerningPartyQuest.SpotResult.WRONG:
			_run.fail(_stage)
		_:
			await say(
				todo(
					(
						"It looks like you haven't found the 3 {spots} just yet. Please think of a different "
						+ "combination of {spots}. Only 3 are allowed to {verb} on {spots}, and if you {dont} "
						+ "it may not count as an answer, so please keep that in mind. Keep going!"
					).format({ "spots": SPOTS[index], "verb": VERBS[index], "dont": DONTS[index] })
				)
			)


func _last_stage(leader: bool) -> void:
	if _run.cleared.get(5, false):
		await say(
			todo(
				"Incredible! You cleared all the stages to get to this point. Here's a small prize for your job "
				+ "well done. Before you accept it, however, please make sure your use and etc. inventories have "
				+ "empty slots available.\r\n#bYou will not receive a prize if you have no free slots!#k"
			)
		)
		if give_item(REWARD_BOX):
			warp(_run.get_map(KerningPartyQuest.BONUS_STAGE))
		else:
			await say(todo("Please check whether your inventory is full."))
		return
	if not leader:
		await say(
			todo(
				"Welcome to the 5th and final stage.  Walk around the map and you will be able to find some "
				+ "Boss monsters.  Defeat them all, gather up the #bpasses#k, and give them to your leader.  Once you "
				+ "are done, return to me to collect your reward."
			)
		)
		return
	if count_item(KerningPartyQuest.PASS) < KerningPartyQuest.BOSS_PASSES:
		await say(
			todo(
				"Hello. Welcome to the 5th and final stage. Walk around the map and you'll be able to find some "
				+ "Boss monsters. Defeat all of them, gather up #bthe passes#k, and please get them to me. Once you "
				+ "earn your pass, the leader of your party will collect them, and then get them to me once the "
				+ "#bpasses#k are gathered up. The monsters may be familiar to you, but they may be much stronger "
				+ "than you think, so please be careful. Good luck!"
			)
		)
		return
	take_item(KerningPartyQuest.PASS, KerningPartyQuest.BOSS_PASSES)
	_run.clear(5)
	await say(
		todo(
			"Here's the portal that leads you to the last, bonus stage. It's a stage that allows you to defeat "
			+ "regular monsters a little easier. You'll be given a set amount of time to hunt as much as possible, but "
			+ "you can always leave the stage in the middle of it through the NPC. Again, congratulations on "
			+ "clearing all the stages. Take care..."
		)
	)


## The bonus stage, which only the run's own copy of the map is (the viewer shows the template).
static func get_teleports(_from_map: int) -> Array[int]:
	return [KerningPartyQuest.STAGE_MAPS[KerningPartyQuest.BONUS_STAGE - 1]]
