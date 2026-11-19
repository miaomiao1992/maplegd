## Tory of the Moon Bunny's Rice Cake party quest (CW script "PQ_02_enter_800019"; field.md "Field effects and KPQ"
## 4), one script on every map she stands on (see [MoonBunnyPartyQuest]):
## - Henesys Park: the party leader starts a run ([method PartyQuests.start_moon_bunny]); she also trades Primrose
##   Seeds (the seed's own text: "Tory in Henesys Park can exchange these for rewards.").
## - The run's Shortcut (80003100): she starts the stage for the leader.
## - The shared Shortcut (80003400): the Primrose Seed exchange (the prices are CW's, from the v2.0.0 patch notes), and
##   the way back to Henesys Park.
## CW's lines aren't known: every line is a stand-in tagged TODO_DIALOG until CW's are transcribed
## (docs/dialogue/PQ_02_enter_800019.md).
extends NpcScript

const ENTER: int = 0
const EXCHANGE: int = 1
const LEAVE: int = 2


func talk() -> void:
	var map_id: int = session.field.map_id if session.field != null else 0
	if map_id == MoonBunnyPartyQuest.HENESYS_PARK:
		await _talk_in_park()
	elif map_id == MoonBunnyPartyQuest.EXCHANGE_MAP:
		await _talk_at_exchange()
	elif Assets.get_map_template(map_id) == MoonBunnyPartyQuest.LOBBY_MAP:
		await _talk_in_lobby(map_id)


func _talk_in_park() -> void:
	var choice: int = await ask_menu(
		todo(
			"Hi there, I'm Tory. The Moon Bunny makes rice cakes on #b#m%d##k when the moon is full, and it needs "
			% MoonBunnyPartyQuest.STAGE_MAP
			+ "a party of %d to protect it.\r\n" % MoonBunnyPartyQuest.MEMBERS
			+ "#L%d##bI want to go to #m%d#.#l\r\n" % [ENTER, MoonBunnyPartyQuest.STAGE_MAP]
			+ "#L%d#I want to trade my #t%d#s.#l#k" % [EXCHANGE, MoonBunnyPartyQuest.PRIMROSE_SEED]
		)
	)
	if choice == EXCHANGE:
		await _exchange()
	elif choice == ENTER:
		await _enter()


func _enter() -> void:
	match server.party_quests.start_moon_bunny(session):
		PartyQuests.StartResult.NO_PARTY, PartyQuests.StartResult.NOT_LEADER:
			await say(todo("Please come with a party and have the #bleader of your party#k talk to me."))
		PartyQuests.StartResult.MEMBER_COUNT:
			await say(
				todo(
					"Your party needs exactly %d members, all of them here with you. " % MoonBunnyPartyQuest.MEMBERS
					+ "Please come back when it does."
				)
			)
		PartyQuests.StartResult.LEVEL:
			await say(
				todo("Someone in your party is below level %d. Please double-check." % MoonBunnyPartyQuest.MIN_LEVEL)
			)
		PartyQuests.StartResult.FULL:
			await say(todo("The hill is full of parties right now. Please try again later."))


func _talk_in_lobby(map_id: int) -> void:
	var run: MoonBunnyPartyQuest = server.party_quests.get_moon_bunny_run(map_id)
	if run == null or run.phase != MoonBunnyPartyQuest.Phase.LOBBY:
		await say(todo("The others have already left for the hill. #p%d# can take you back to town." % 800020))
		return
	if get_character().id != run.get_leader_id():
		await say(todo("Once everyone is ready, have the #bleader of your party#k talk to me."))
		return
	var answer: int = await ask_yes_no(
		todo(
			"Break the nuts for their seeds and plant each seed at the flower spot of its color. When all six bloom, "
			+ "the Moon Bunny will come. Protect it, and bring #b%d #t%d#s#k to #p%d#. "
			% [MoonBunnyPartyQuest.CAKES_NEEDED, MoonBunnyPartyQuest.RICE_CAKE, 800021]
			+ "Is your party ready to go?"
		)
	)
	if answer == YES:
		run.start_stage(session)


func _talk_at_exchange() -> void:
	var choice: int = await ask_menu(
		todo(
			"Welcome back! What would you like to do?\r\n"
			+ "#L%d##bI want to trade my #t%d#s.#l\r\n" % [EXCHANGE, MoonBunnyPartyQuest.PRIMROSE_SEED]
			+ "#L%d#I want to go back to #m%d#.#l#k" % [LEAVE, MoonBunnyPartyQuest.HENESYS_PARK]
		)
	)
	if choice == EXCHANGE:
		await _exchange()
	elif choice == LEAVE:
		MoonBunnyPartyQuest.take_quest_items(session)
		warp(MoonBunnyPartyQuest.HENESYS_PARK)


## The Primrose Seed exchange ([constant MoonBunnyPartyQuest.EXCHANGES]): one trade per choice.
func _exchange() -> void:
	var menu: String = todo("What would you like for your #b#t%d#s#k?" % MoonBunnyPartyQuest.PRIMROSE_SEED)
	for index: int in MoonBunnyPartyQuest.EXCHANGES.size():
		var offer: Array = MoonBunnyPartyQuest.EXCHANGES[index]
		menu += "\r\n#L%d##b#i%d# #t%d# x%d#k (%d #t%d#)#l" % [
			index,
			offer[0],
			offer[0],
			offer[1],
			offer[2],
			MoonBunnyPartyQuest.PRIMROSE_SEED,
		]
	var choice: int = await ask_menu(menu)
	if choice < 0 or choice >= MoonBunnyPartyQuest.EXCHANGES.size():
		return
	var picked: Array = MoonBunnyPartyQuest.EXCHANGES[choice]
	if count_item(MoonBunnyPartyQuest.PRIMROSE_SEED) < int(picked[2]):
		await say(todo("You don't have enough #t%d#s for that." % MoonBunnyPartyQuest.PRIMROSE_SEED))
	elif exchange(0, [[MoonBunnyPartyQuest.PRIMROSE_SEED, int(picked[2])]], int(picked[0]), int(picked[1])):
		await say(todo("Here you go! Enjoy."))
	else:
		await say(todo("Please make some room in your inventory first."))
