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
