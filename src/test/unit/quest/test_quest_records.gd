## QuestRecords (states, updates, mob progress strings), RecurringQuests
## (pools from the converted groups, offered lists), Citizenship (record
## text, grades, requirements, discounts, rewards) and QuestData helpers.
extends "res://test/fixtures/cw_test.gd"


func test_record_states_and_updates() -> void:
	var records := QuestRecords.new()
	assert_eq(records.get_state(1000), QuestRecords.State.NOT_STARTED)
	records.apply(1000, QuestRecords.State.STARTED, 5)
	assert_eq(records.get_state(1000), QuestRecords.State.STARTED)
	assert_eq(records.started[1000], "5", "progress kept as text")
	records.apply(1000, QuestRecords.State.COMPLETED, "1700000000")
	assert_eq(records.get_state(1000), QuestRecords.State.COMPLETED)
	assert_eq(records.completed[1000], 1700000000)
	assert_false(records.started.has(1000))
	records.apply(1000, QuestRecords.State.STARTED, "")
	assert_eq(records.get_state(1000), QuestRecords.State.STARTED, "started wins")
	records.apply(1000, QuestRecords.State.NOT_STARTED, false)
	assert_eq(records.get_state(1000), QuestRecords.State.COMPLETED, "completion kept")
	records.apply(1000, QuestRecords.State.NOT_STARTED, true)
	assert_eq(records.get_state(1000), QuestRecords.State.NOT_STARTED)


func test_mob_progress_strings() -> void:
	assert_eq(QuestRecords.get_mob_count("008012", 0), 8)
	assert_eq(QuestRecords.get_mob_count("008012", 1), 12)
	assert_eq(QuestRecords.get_mob_count("008012", 2), 0, "past the end")
	assert_eq(QuestRecords.get_mob_count("", 0), 0)
	assert_eq(QuestRecords.set_mob_count("", 1, 7, 3), "000007000")
	assert_eq(QuestRecords.set_mob_count("001002", 0, 1500, 2), "999002", "clamped to 999")
	assert_eq(QuestRecords.set_mob_count("001002", 1, -4, 2), "001000")
	assert_eq(QuestRecords.set_mob_count("001002003", 1, 50, 2), "001050003", "longer kept")


func test_recurring_groups() -> void:
	var groups: Array = RecurringQuests.get_groups()
	assert_eq(groups.size(), 5)
	var summary: Array = []
	for group: Dictionary in groups:
		summary.append(
			[
				group["info"],
				group["type"],
				int(group["qr_id"]),
				group["qr_key"],
				group["list"],
				group["do_not_repeat"],
			]
		)
	assert_snapshot("quest/recurring_groups", summary)
	assert_eq(str(RecurringQuests.get_group(80010)["qr_key"]), "craftingWeekly")
	assert_eq(RecurringQuests.get_group(1000), { })


func test_offered_pool_quests() -> void:
	var group: Dictionary = RecurringQuests.get_group(506001)
	var ex: Dictionary = { 510001: "q1_w=1;q1_d=506004|506001" }
	assert_eq(RecurringQuests.get_offered(group, ex), PackedInt32Array([506004, 506001]))
	assert_true(RecurringQuests.is_offered(506001, ex))
	assert_false(RecurringQuests.is_offered(506002, ex))
	assert_true(RecurringQuests.is_offered(1000, { }), "outside the pools")
	assert_eq(RecurringQuests.get_offered(group, { }), PackedInt32Array())


func test_record_text_round_trip() -> void:
	var values: Dictionary = QuestRecords.parse_ex("st1=1;gr1=4;ct1=2500;junk;x=a=b")
	assert_eq(values, { "st1": "1", "gr1": "4", "ct1": "2500", "x": "a=b" })
	assert_eq(QuestRecords.format_ex(values), "ct1=2500;gr1=4;st1=1;x=a=b", "keys sorted")
	assert_eq(QuestRecords.parse_ex(""), { })
	assert_eq(QuestRecords.format_ex({ }), "")


func test_towns_and_active_grade() -> void:
	var text: String = "st1=2;gr1=3;ct1=900;st2=1;gr2=6;ct2=7000"
	assert_eq(
		Citizenship.get_town(text, Citizenship.HENESYS),
		{ "state": 2, "grade": 3, "contribution": 900 },
	)
	assert_eq(Citizenship.get_active_town(text), Citizenship.KERNING)
	assert_eq(Citizenship.get_active_grade(text), 6)
	assert_eq(Citizenship.get_active_town(""), 0)
	assert_eq(Citizenship.get_active_grade("st1=2;gr1=3"), 0)
	assert_eq(Citizenship.get_town("", Citizenship.HENESYS)["state"], Citizenship.NEVER)


func test_grade_table() -> void:
	var table: Array = []
	for grade: int in range(0, 12):
		table.append(
			[
				grade,
				Citizenship.get_grade_name(grade),
				Citizenship.get_required_level(grade),
				Citizenship.get_required_contribution(grade),
				Citizenship.get_shop_discount(grade),
				Citizenship.get_storage_discount(grade),
			]
		)
	assert_eq(table[0][1], "-")
	assert_eq(table[1][1], "Traveler")
	assert_eq(table[10][1], "Citizen of Honor")
	assert_eq(table[2][2], 17, "5g + 7")
	# CW 1.1.0's table (the 2026-10-29 patch).
	assert_eq(table[2][3], 1500)
	assert_eq(table[4][3], 4000)
	assert_eq(table[10][3], 8500)
	assert_eq(table[9][4], 21, "2g + 3")
	assert_eq(table[10][4], 25)
	assert_eq(table[4][5], 20)
	assert_snapshot("quest/citizenship_grades", table)


func test_promotion_and_progress() -> void:
	assert_true(Citizenship.can_promote(1, 17, 1500))
	assert_false(Citizenship.can_promote(1, 16, 1500), "level")
	assert_false(Citizenship.can_promote(1, 17, 1499), "contribution")
	assert_false(Citizenship.can_promote(10, 99, 999999), "top grade")
	assert_false(Citizenship.can_promote(0, 99, 999999), "not a citizen")
	assert_eq(Citizenship.get_progress(1, 750), 50.0)
	assert_eq(Citizenship.get_progress(1, 9999), 100.0)
	assert_eq(Citizenship.get_progress(10, 0), 100.0)


func test_contribution_rewards() -> void:
	var formula: Dictionary = {
		"town": 1,
		"amountFormula": "100 + ( ( citizenshipGrade - 1 ) x 25 )",
	}
	assert_eq(Citizenship.get_reward(formula, 1), 100)
	assert_eq(Citizenship.get_reward(formula, 5), 200)
	assert_eq(Citizenship.get_reward({ "town": 2, "amount": 40 }, 9), 40)
	assert_eq(Citizenship.get_reward({ "town": 2 }, 9), 0)
	assert_eq(Citizenship.get_reward(7, 1), 0)
	assert_eq(Citizenship.get_reward({ "amountFormula": "1 +" }, 1), 0, "bad formula")
	assert_eq(Citizenship.get_reward_town(formula), 1)
	assert_eq(Citizenship.get_reward_town(null), 0)


func test_discounts_round_half_up() -> void:
	assert_eq(Citizenship.apply_discount(1000, 25), 750)
	assert_eq(Citizenship.apply_discount(10, 5), 10, "9.5 rounds up")
	assert_eq(Citizenship.apply_discount(13, 7), 12)
	assert_eq(Citizenship.apply_discount(99, 0), 99)


func test_quest_data_npcs_and_entries() -> void:
	var quest: QuestData = Assets.quest(10000)
	assert_eq(quest.quest_name, "Olaf's First Training")
	assert_eq(quest.get_start_npc(), 107)
	assert_eq(quest.get_complete_npc(), 107)
	var mobs: Array[Dictionary] = QuestData.get_entries(quest.complete_check, "mob")
	assert_eq(mobs, [{ "id": 6, "count": 8 }, { "id": 7, "count": 8 }] as Array[Dictionary])
	var unordered: Dictionary = {
		"item": { "10": { "id": 3 }, "2": { "id": 2 }, "x": { }, "0": 5 }
	}
	assert_eq(
		QuestData.get_entries(unordered, "item"),
		[{ "id": 2 }, { "id": 3 }] as Array[Dictionary],
	)
	assert_eq(QuestData.get_entries({ "item": 4 }, "item"), [] as Array[Dictionary])
	assert_eq(QuestData.new().get_start_npc(), 0)


func test_reward_rows_fit_job_and_gender() -> void:
	assert_true(QuestData.fits_entry({ }, 0, 0))
	assert_true(QuestData.fits_entry({ "gender": 2 }, 0, 1))
	assert_false(QuestData.fits_entry({ "gender": 0 }, 0, 1))
	# Job masks: bit 1 warrior, bit 2 magician.
	assert_true(QuestData.fits_entry({ "job": 2 }, 110, 0))
	assert_false(QuestData.fits_entry({ "job": 2 }, 200, 0))
	assert_true(QuestData.fits_entry({ "job": 1 }, 0, 0))
	assert_true(QuestData.fits_entry({ "job": 0 }, 412, 0), "no mask")


func test_say_lines() -> void:
	assert_eq(
		QuestData.get_lines({ "0": "a", "1": "b", "3": "d", "yes": "y" }),
		PackedStringArray(["a", "b"]),
	)
	assert_eq(QuestData.get_lines("x"), PackedStringArray())
	var quest: QuestData = Assets.quest(1000)
	assert_gt(QuestData.get_lines(quest.say.get("0", { })).size(), 0)
