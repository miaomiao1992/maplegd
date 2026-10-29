## Citizenship (server/server_citizenship.gd, quest/citizenship.gd;
## characters.md "Citizenship"): the quest-ex record, joining and moving
## towns, contribution, reactivation, promotion with the Citizen of Honor
## announcement, renouncing, and the grade tables.
extends "res://test/fixtures/cw_test.gd"

const Social = preload("res://test/integration/social/social_helpers.gd")
const Harness = preload("res://test/fixtures/server_harness.gd")
const HENESYS: int = Citizenship.HENESYS
const KERNING: int = Citizenship.KERNING

var harness: Harness
var ann: ClientSession
var ben: ClientSession


func before_each() -> void:
	harness = Harness.new(2)
	ann = Social.join_all(harness, ["Ann"])[0]
	ben = Social.join_all(harness, ["Ben"], Harness.HENESYS, 0, 1)[0]
	ann.character.stats.level = 12
	Social.drain(harness, [ann, ben])


func record() -> String:
	return ServerCitizenship.get_text(ann.character)


func test_joining_needs_level_12() -> void:
	ann.character.stats.level = 11
	assert_false(ServerCitizenship.join(ann, HENESYS))
	assert_eq(record(), "")
	ann.character.stats.level = 12
	assert_true(ServerCitizenship.join(ann, HENESYS))
	assert_eq(record(), "ct1=0;gr1=1;st1=1")
	assert_eq(
		Harness.take(ann),
		[
			QuestPackets.quest_ex(Citizenship.RECORD, "ct1=0;gr1=1;st1=1"),
			UserEffectPackets.citizenship_effect(UserEffectPackets.CITIZENSHIP_GET, HENESYS, 0),
		],
	)


func test_joining_an_unknown_or_the_active_town_fails() -> void:
	assert_false(ServerCitizenship.join(ann, 3))
	ServerCitizenship.join(ann, HENESYS)
	assert_false(ServerCitizenship.join(ann, HENESYS))


func test_moving_banks_the_old_town() -> void:
	ServerCitizenship.join(ann, HENESYS)
	ServerCitizenship.add_contribution(ann, 300)
	ServerCitizenship.join(ann, KERNING)
	assert_eq(ServerCitizenship.get_active_town(ann.character), KERNING)
	assert_eq(
		ServerCitizenship.get_town(ann.character, HENESYS),
		{ "state": Citizenship.INACTIVE, "grade": 1, "contribution": 300 },
	)
	assert_eq(record(), "ct1=300;ct2=0;gr1=1;gr2=1;st1=2;st2=1")


func test_contribution_goes_to_the_active_town_with_its_effect() -> void:
	ServerCitizenship.join(ann, HENESYS)
	Harness.take(ann)
	ServerCitizenship.add_contribution(ann, 25)
	assert_eq(int(ServerCitizenship.get_town(ann.character, HENESYS)["contribution"]), 25)
	assert_eq(
		Harness.with_op(Harness.take(ann), Packet.USER_EFFECT),
		[UserEffectPackets.citizenship_effect(UserEffectPackets.CITIZENSHIP_GET, HENESYS, 25)],
	)


## Contribution stops at the next grade's requirement until a promotion (the user, live 2026-10-29).
func test_contribution_stops_at_the_grade_maximum() -> void:
	ServerCitizenship.join(ann, HENESYS)
	var top: int = Citizenship.get_required_contribution(2)
	ServerCitizenship.add_contribution(ann, top - 10)
	Harness.take(ann)
	ServerCitizenship.add_contribution(ann, 50)
	assert_eq(int(ServerCitizenship.get_town(ann.character, HENESYS)["contribution"]), top)
	assert_eq(
		Harness.with_op(Harness.take(ann), Packet.USER_EFFECT),
		[UserEffectPackets.citizenship_effect(UserEffectPackets.CITIZENSHIP_GET, HENESYS, 10)],
		"the line shows what was taken in",
	)
	ServerCitizenship.add_contribution(ann, 50)
	assert_eq(Harness.with_op(Harness.take(ann), Packet.USER_EFFECT), [], "nothing more while full")


func test_contribution_needs_a_joined_town_and_a_positive_amount() -> void:
	ServerCitizenship.add_contribution(ann, 25)
	assert_eq(record(), "")
	ServerCitizenship.join(ann, HENESYS)
	ServerCitizenship.add_contribution(ann, 10, KERNING)
	ServerCitizenship.add_contribution(ann, 0)
	assert_eq(record(), "ct1=0;gr1=1;st1=1")


func test_reactivating_costs_the_fee() -> void:
	ServerCitizenship.join(ann, HENESYS)
	ServerCitizenship.join(ann, KERNING)
	ann.character.stats.meso = ServerCitizenship.REACTIVATION_FEE - 1
	assert_false(ServerCitizenship.reactivate(ann, HENESYS))
	ann.character.stats.meso = ServerCitizenship.REACTIVATION_FEE + 5
	assert_true(ServerCitizenship.reactivate(ann, HENESYS))
	assert_eq(ann.character.stats.meso, 5)
	assert_eq(ServerCitizenship.get_active_town(ann.character), HENESYS)


func test_promotion_needs_level_and_contribution() -> void:
	ServerCitizenship.join(ann, HENESYS)
	assert_false(ServerCitizenship.promote(harness.server, ann), "level 12, no contribution")
	ann.character.stats.level = 17
	ServerCitizenship.add_contribution(ann, Citizenship.get_required_contribution(2))
	Harness.take(ann)
	assert_true(ServerCitizenship.promote(harness.server, ann))
	assert_eq(int(ServerCitizenship.get_town(ann.character, HENESYS)["grade"]), 2)
	assert_eq(int(ServerCitizenship.get_town(ann.character, HENESYS)["contribution"]), 0, "starts again from 0")
	assert_eq(
		Harness.with_op(Harness.take(ann), Packet.USER_EFFECT),
		[UserEffectPackets.citizenship_effect(UserEffectPackets.CITIZENSHIP_GRADE_UP, HENESYS, 0)],
	)


func test_a_citizen_of_honor_is_announced_to_the_world() -> void:
	ServerCitizenship.join(ann, HENESYS)
	ServerCitizenship.set_town(ann, HENESYS, { "grade": 9, "contribution": 999999 })
	ann.character.stats.level = 57
	Social.drain(harness, [ann, ben])
	assert_true(ServerCitizenship.promote(harness.server, ann))
	var line: Dictionary = ChatPackets.notice_line(
		"Let us all congratulate Ann for becoming a Citizen of Honor in Henesys!"
	)
	assert_eq(Harness.with_op(Harness.take(ben), Packet.NOTICE_LINE), [line])
	assert_false(ServerCitizenship.promote(harness.server, ann), "grade 10 is the top")


func test_renouncing_banks_the_town() -> void:
	ServerCitizenship.join(ann, KERNING)
	ServerCitizenship.renounce(ann)
	assert_eq(ServerCitizenship.get_active_town(ann.character), 0)
	assert_eq(int(ServerCitizenship.get_town(ann.character, KERNING)["state"]), Citizenship.INACTIVE)
	assert_true(ServerCitizenship.has_joined(record()))
	assert_false(ServerCitizenship.has_joined(""))


func test_account_citizenship_without_a_store_is_the_characters_own() -> void:
	assert_false(ServerCitizenship.is_account_citizen(harness.server, ann))
	ServerCitizenship.join(ann, HENESYS)
	assert_true(ServerCitizenship.is_account_citizen(harness.server, ann))


func test_record_text_round_trips_sorted() -> void:
	var values: Dictionary = QuestRecords.parse_ex("st2=1;ct1=5;bad;gr1=3")
	assert_eq(values, { "st2": "1", "ct1": "5", "gr1": "3" })
	assert_eq(QuestRecords.format_ex(values), "ct1=5;gr1=3;st2=1")


func test_grade_tables() -> void:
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
	assert_eq(Citizenship.get_required_level(1), 12)
	assert_eq(Citizenship.get_required_level(10), 57)
	assert_eq(Citizenship.get_required_contribution(2), 1500)
	assert_eq(Citizenship.get_shop_discount(10), 25)
	assert_eq(Citizenship.get_shop_discount(4), 11)
	assert_eq(Citizenship.apply_discount(1000, 11), 890)
	assert_snapshot("social/citizenship_grades", table)


func test_contribution_reward_formulas() -> void:
	var formula: Dictionary = { "town": 1, "amountFormula": "100 + ( ( citizenshipGrade - 1 ) x 25 )" }
	assert_eq(Citizenship.get_reward(formula, 1), 100)
	assert_eq(Citizenship.get_reward(formula, 5), 200)
	assert_eq(Citizenship.get_reward({ "amount": 40 }, 9), 40)
	assert_eq(Citizenship.get_reward(null, 1), 0)
	assert_eq(Citizenship.get_reward_town(formula), 1)
