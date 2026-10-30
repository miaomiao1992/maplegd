## The Mailbox (server/server_mail.gd, ui-windows.md 77-79): mail records,
## pushing new mail, claiming items / mesos / EXP, the one-of-a-kind and
## full-tab refusals, and deleting letters.
extends "res://test/fixtures/cw_test.gd"

const Social = preload("res://test/integration/social/social_helpers.gd")
const Harness = preload("res://test/fixtures/server_harness.gd")
const FieldHelpers = preload("res://test/integration/field/field_helpers.gd")

var harness: Harness
var ann: ClientSession


func before_each() -> void:
	GameServer.unix_time_override = -1.0
	harness = Harness.new()
	ann = Social.join_all(harness, ["Ann"], Harness.HENESYS, 100)[0]


func send_mail(mail_type: int, contents: Dictionary) -> int:
	ServerMail.send(ann.character, ServerMail.make(mail_type, "Maple Admin", "Gift", "Enjoy", contents), ann)
	return int(ann.character.mail[-1]["id"])


func claim(mail_id: int, action: int = MailPackets.CLAIM) -> Array[Dictionary]:
	harness.send(ann, MailPackets.mail(mail_id, action))
	return harness.step(ann)


func mail_result(messages: Array[Dictionary]) -> int:
	return int(Harness.first_op(messages, Packet.MAIL_RESULT).get("result", -1))


func test_a_new_mail_record_has_every_field_and_lasts_30_days() -> void:
	var mail: Dictionary = ServerMail.make(Mail.TYPE_ITEM, "Sender", "Title", "Body", { "item_id": 4000001 })
	assert_eq(int(mail["expires"]) - int(mail["received"]), 30 * 24 * 60 * 60)
	mail.erase("received")
	mail.erase("expires")
	assert_eq(
		mail,
		{
			"type": Mail.TYPE_ITEM,
			"sender": "Sender",
			"title": "Title",
			"body": "Body",
			"item_id": 4000001,
			"count": 0,
			"mesos": 0,
			"exp": 0,
		},
	)


func test_sending_numbers_the_mail_and_pushes_it() -> void:
	ServerMail.send(ann.character, ServerMail.make(Mail.TYPE_LETTER, "A", "B", "C"), ann)
	ServerMail.send(ann.character, ServerMail.make(Mail.TYPE_LETTER, "A", "B", "C"))
	assert_eq(int(ann.character.mail[0]["id"]), 1)
	assert_eq(int(ann.character.mail[1]["id"]), 2)
	var pushed: Array[Dictionary] = Harness.with_op(Harness.take(ann), Packet.MAIL_LIST)
	assert_eq(pushed.size(), 1, "only with a session")
	assert_true(bool(pushed[0]["append"]))
	assert_eq(int(pushed[0]["mails"][0]["id"]), 1)


func test_claiming_an_item_adds_it_and_removes_the_mail() -> void:
	var mail_id: int = send_mail(Mail.TYPE_ITEM, { "item_id": Social.SNAIL_SHELL, "count": 25 })
	Harness.take(ann)
	var replies: Array[Dictionary] = claim(mail_id)
	assert_eq(mail_result(replies), MailPackets.RESULT_ITEM)
	assert_eq(ann.character.inventory.count_item(Social.SNAIL_SHELL), 25)
	assert_eq(ann.character.mail, [] as Array[Dictionary])
	assert_eq(int(Harness.first_op(replies, Packet.MAIL_RESULT)["mail"]["count"]), 25)


func test_a_claimed_equip_without_stats_gets_fresh_ones() -> void:
	var mail_id: int = send_mail(Mail.TYPE_ITEM, { "item_id": Social.SWORD, "count": 1 })
	claim(mail_id)
	var held: Array = ann.character.inventory.tabs[ItemData.Tab.EQUIP].values()[0]
	assert_eq(held.size(), 3)
	assert_eq(held[2], EquipSlots.make_stats(Assets.item(Social.SWORD).info))


func test_claiming_mesos_is_capped() -> void:
	var mail_id: int = send_mail(Mail.TYPE_MESOS, { "mesos": 500 })
	assert_eq(mail_result(claim(mail_id)), MailPackets.RESULT_MESOS)
	assert_eq(ann.character.stats.meso, 600)
	ann.character.stats.meso = ServerCharacter.MESO_CAP - 10
	claim(send_mail(Mail.TYPE_MESOS, { "mesos": 500 }))
	assert_eq(ann.character.stats.meso, ServerCharacter.MESO_CAP)


func test_claiming_exp_gives_it() -> void:
	var mail_id: int = send_mail(Mail.TYPE_EXP, { "exp": 5 })
	assert_eq(mail_result(claim(mail_id)), MailPackets.RESULT_EXP)
	assert_eq(ann.character.stats.experience, 5)


func test_a_full_tab_keeps_the_mail() -> void:
	Social.fill_tab(ann, ItemData.Tab.ETC, Social.BLUE_SHELL)
	var mail_id: int = send_mail(Mail.TYPE_ITEM, { "item_id": Social.SNAIL_SHELL, "count": 1 })
	assert_eq(mail_result(claim(mail_id)), MailPackets.RESULT_NO_ITEM)
	assert_eq(ann.character.mail.size(), 1)


func test_a_second_one_of_a_kind_item_keeps_the_mail() -> void:
	Social.give(ann, Social.ZAKUM_HELMET)
	var mail_id: int = send_mail(Mail.TYPE_ITEM, { "item_id": Social.ZAKUM_HELMET, "count": 1 })
	assert_eq(mail_result(claim(mail_id)), MailPackets.RESULT_NO_ITEM)
	assert_eq(ann.character.mail.size(), 1)


func test_a_letter_cannot_be_claimed_but_can_be_deleted() -> void:
	var letter: int = send_mail(Mail.TYPE_LETTER, { })
	assert_eq(mail_result(claim(letter)), MailPackets.RESULT_FAILED)
	assert_eq(ann.character.mail.size(), 1)
	assert_eq(claim(letter, MailPackets.DELETE), [] as Array[Dictionary])
	assert_eq(ann.character.mail.size(), 0)


func test_only_letters_can_be_deleted() -> void:
	var mail_id: int = send_mail(Mail.TYPE_MESOS, { "mesos": 1 })
	claim(mail_id, MailPackets.DELETE)
	assert_eq(ann.character.mail.size(), 1)


func test_unknown_mail_or_a_dead_character_fails() -> void:
	assert_eq(claim(42), [MailPackets.mail_result(MailPackets.RESULT_FAILED, 42)])
	var mail_id: int = send_mail(Mail.TYPE_MESOS, { "mesos": 1 })
	ann.character.stats.hp = 0
	assert_eq(mail_result(claim(mail_id)), MailPackets.RESULT_FAILED)


func test_the_whole_list_is_sent_on_entering_the_game() -> void:
	send_mail(Mail.TYPE_LETTER, { })
	Harness.take(ann)
	ServerMail.send_list(ann)
	var listed: Dictionary = Harness.first_op(Harness.take(ann), Packet.MAIL_LIST)
	assert_false(bool(listed["append"]))
	assert_eq((listed["mails"] as Array).size(), 1)


func after_each() -> void:
	GameServer.unix_time_override = -1.0


## A mail is dated by the server clock (GameServer.get_unix_time, ac2dff2).
func test_mail_dates_follow_the_server_clock() -> void:
	GameServer.unix_time_override = 1793030164.0
	var mail: Dictionary = ServerMail.make(Mail.TYPE_ITEM, "S", "T", "B", { }, 7)
	assert_eq(int(mail["received"]), 1793030164)
	assert_eq(int(mail["expires"]), 1793030164 + 7 * ServerMail.DAY_SECONDS)


## Fredrick, the Store Banker, opens the Mailbox (the user, live 2026-10-30).
func test_fredrick_opens_the_mailbox() -> void:
	const FREE_MARKET_ENTRANCE: int = 80002000
	const FREDRICK: int = 800008
	var bob: ClientSession = harness.join("Bob", FREE_MARKET_ENTRANCE)
	Harness.take(bob)
	harness.send(bob, FieldHelpers.talk(FREE_MARKET_ENTRANCE, FREDRICK))
	var listed: Dictionary = Harness.first_op(harness.step(bob), Packet.MAIL_LIST)
	assert_true(bool(listed.get("open", false)), "the window opens")
	assert_false(bool(listed["append"]), "with the whole list")
