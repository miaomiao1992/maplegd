## The Mailbox ("Maple Home Delivery"; ui-windows.md 77-79): mail the server sends a character (items, mesos, EXP or
## letters) waits in [member ServerCharacter.mail] until claimed or deleted. The client never asks for the list: the
## server pushes it whole on entering the game and appends new mail as it comes. Claiming gives the contents (an item
## needs room in its tab) and removes the mail; letters are deleted instead.
class_name ServerMail
extends RefCounted

## How long new mail stays by default (assumed: 30 days, like the live rewards' "28day(s)" a few days in).
const DEFAULT_DAYS: int = 30
const DAY_SECONDS: int = 24 * 60 * 60


## A new mail record (the client's fields): [param contents] may hold "item_id", "count", "stats", "mesos", "exp".
static func make(
	mail_type: int,
	sender: String,
	title: String,
	body: String,
	contents: Dictionary = { },
	days: int = DEFAULT_DAYS,
) -> Dictionary:
	var now: int = int(GameServer.get_unix_time())
	var mail: Dictionary = {
		"type": mail_type,
		"sender": sender,
		"title": title,
		"body": body,
		"received": now,
		"expires": now + days * DAY_SECONDS,
		"item_id": 0,
		"count": 0,
		"mesos": 0,
		"exp": 0,
	}
	mail.merge(contents, true)
	return mail


## Puts [param mail] in [param character]'s mailbox (with a fresh id) and, when [param session] is its client, shows
## it at once.
static func send(character: ServerCharacter, mail: Dictionary, session: ClientSession = null) -> void:
	var stored: Dictionary = mail.duplicate(true)
	stored["id"] = int(character.social.get("next_mail_id", 1))
	character.social["next_mail_id"] = int(stored["id"]) + 1
	character.mail.append(stored)
	if session != null:
		session.send_to_client(MailPackets.mail_list([stored], true))


## The whole list, on entering the game.
static func send_list(session: ClientSession) -> void:
	session.send_to_client(MailPackets.mail_list(session.character.mail, false))


## The whole list with the Mailbox window opened (Fredrick, the Store Banker; the user, live 2026-10-30).
static func open(session: ClientSession) -> void:
	session.send_to_client(MailPackets.mail_list(session.character.mail, false, true))


## A Mailbox request ([constant Packet.MAIL]: "mail_id", "action" claim / delete).
static func handle(server: GameServer, session: ClientSession, message: Dictionary) -> void:
	var character: ServerCharacter = session.character
	var mail_id: int = int(message.get("mail_id", 0))
	var index: int = character.mail.find_custom(
		func(entry: Dictionary) -> bool:
			return int(entry["id"]) == mail_id,
	)
	if index < 0 or character.stats.hp <= 0:
		session.send_to_client(MailPackets.mail_result(MailPackets.RESULT_FAILED, mail_id))
		return
	var mail: Dictionary = character.mail[index]
	if int(message.get("action", 0)) == MailPackets.DELETE:
		if int(mail["type"]) == Mail.TYPE_LETTER:
			character.mail.remove_at(index)
		return
	var result: int = _claim(server, session, mail)
	if result != MailPackets.RESULT_FAILED and result != MailPackets.RESULT_NO_ITEM:
		character.mail.remove_at(index)
	session.send_to_client(MailPackets.mail_result(result, mail_id, mail))


## Gives [param mail]'s contents; the result for the client's line.
static func _claim(server: GameServer, session: ClientSession, mail: Dictionary) -> int:
	var character: ServerCharacter = session.character
	match int(mail["type"]):
		Mail.TYPE_ITEM:
			var item: ItemData = Assets.item(int(mail["item_id"]))
			if item == null:
				return MailPackets.RESULT_FAILED
			if int(item.info.get("only", 0)) != 0 and character.inventory.has(item.id):
				return MailPackets.RESULT_NO_ITEM
			var stats: Dictionary = mail.get("stats", { })
			if stats.is_empty() and ItemData.get_tab(item.id) == ItemData.Tab.EQUIP:
				stats = EquipSlots.make_stats(item.info)
			if GameServer.give_item(session, item.id, maxi(int(mail["count"]), 1), stats).is_empty():
				return MailPackets.RESULT_NO_ITEM
			return MailPackets.RESULT_ITEM
		Mail.TYPE_MESOS:
			# Anything past the cap is lost.
			character.add_mesos(mini(int(mail["mesos"]), ServerCharacter.MESO_CAP - character.stats.meso))
			session.send_to_client(CharacterPackets.stat_changed(character.get_stat_values(["meso"])))
			return MailPackets.RESULT_MESOS
		Mail.TYPE_EXP:
			var changed: Array[String] = character.gain_exp(int(mail["exp"]), server.exp_table)
			session.send_to_client(CharacterPackets.stat_changed(character.get_stat_values(changed)))
			return MailPackets.RESULT_EXP
	return MailPackets.RESULT_FAILED
