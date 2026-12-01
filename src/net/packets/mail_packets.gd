## The Mailbox's messages (ui-windows.md 77-79; ops [constant Packet.MAIL], [constant Packet.MAIL_LIST],
## [constant Packet.MAIL_RESULT]): a request's actions, a claim's results and their builders.
class_name MailPackets
extends RefCounted

## A request's "action": claim the mail, or delete it (letters).
const CLAIM: int = 1
const DELETE: int = 2
## A claim's "result".
const RESULT_FAILED: int = 0
const RESULT_ITEM: int = 12
const RESULT_MESOS: int = 14
const RESULT_EXP: int = 15
const RESULT_NO_ITEM: int = 23


static func mail(mail_id: int, action: int) -> Dictionary:
	return { "op": Packet.MAIL, "mail_id": mail_id, "action": action }


## The list, or new mail to [param append]; [param open] also opens the Mailbox window (an NPC that opens it).
static func mail_list(mails: Array[Dictionary], append: bool, open: bool = false) -> Dictionary:
	return { "op": Packet.MAIL_LIST, "mails": mails.duplicate(true), "append": append, "open": open }


static func mail_result(result: int, mail_id: int, sent_mail: Dictionary = { }) -> Dictionary:
	return { "op": Packet.MAIL_RESULT, "result": result, "mail_id": mail_id, "mail": sent_mail.duplicate(true) }
