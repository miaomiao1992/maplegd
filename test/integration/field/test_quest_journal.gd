## The Marks We Leave Behind (600004-600010; server_quests.gd): beta accounts only, one character per account.
extends "res://test/fixtures/cw_test.gd"

const Harness = preload("res://test/fixtures/server_harness.gd")

var harness: Harness


func before_each() -> void:
	harness = Harness.new()


func _join(character_name: String, account_data: Dictionary) -> ClientSession:
	var session: ClientSession = harness.join(character_name, Harness.HENESYS, Harness.make_stats(character_name, 30))
	session.account_id = 1
	session.account_data = account_data
	return session


func test_closed_without_beta() -> void:
	assert_false(ServerQuests.is_journal_open(_join("Plain", { })))
	assert_false(ServerQuests.is_journal_open(_join("Off", { "beta": false })))


func test_open_to_one_character_of_a_beta_account() -> void:
	var account: Dictionary = { "beta": true }
	var first: ClientSession = _join("First", account)
	var second: ClientSession = _join("Second", account)
	assert_true(ServerQuests.is_journal_open(first))
	assert_true(ServerQuests.is_journal_open(second), "open to all until one takes it")
	assert_true(ServerQuests.start(first, Assets.quest(600004), { }, true, true))
	assert_eq(int(account[ServerQuests.JOURNAL_CHARACTER_KEY]), first.character.id)
	assert_true(ServerQuests.is_journal_open(first))
	assert_false(ServerQuests.is_journal_open(second))


func test_a_holder_of_its_records_takes_it() -> void:
	var account: Dictionary = { "beta": true }
	var holder: ClientSession = _join("Holder", account)
	holder.character.quests.apply(600005, QuestRecords.State.COMPLETED, "")
	var other: ClientSession = _join("Other", account)
	assert_true(ServerQuests.is_journal_open(holder))
	assert_eq(int(account[ServerQuests.JOURNAL_CHARACTER_KEY]), holder.character.id)
	assert_false(ServerQuests.is_journal_open(other))


func _next(session: ClientSession) -> void:
	harness.send(session, NpcPackets.npc_dialog_reply(NpcDialogs.SAY, NpcDialogs.NEXT))
	harness.step(session)


## The trail (the user's live recordings, 2026-10-29): reading page 1 to its last Next completes The First Mark,
## whose portal then swaps page 1 for page 2 once, as its "OBTAINED!" page shows.
func test_reading_a_page_then_its_portal() -> void:
	var session: ClientSession = _join("Trail", { "beta": true })
	session.character.quests.apply(600004, QuestRecords.State.COMPLETED, "")
	var page_slot: int = int(session.character.inventory.add(2430047, 1, 1).keys()[0])
	harness.send(session, InventoryPackets.script_item(ItemData.Tab.USE, page_slot, 2430047))
	harness.step(session)
	for page: int in 3:
		_next(session)
	assert_eq(session.character.quests.get_state(600005), QuestRecords.State.COMPLETED, "read: the mark is done")
	assert_eq(session.character.inventory.count_item(2430047), 1, "the page is kept")
	var portal: JournalPortal = load("res://server/scripts/portal/pt_600005.gd").new()
	portal.session = session
	portal.server = harness.server
	portal.enter()
	harness.step(session)
	_next(session)
	assert_eq(session.character.inventory.count_item(2430048), 1, "page 2 found")
	assert_eq(session.character.inventory.count_item(2430047), 0, "page 1 goes")
	assert_true(AdventurerJournal.is_found(session.character.quests.ex, 600005), "the portal closes")
