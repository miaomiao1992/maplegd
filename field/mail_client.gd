## The client's side of the Mailbox (ui-windows.md 77-79): the mail the server pushes (the whole list on entering,
## new mail appended), the status bar's new-mail alert, the window (the Mailbox key, the Shortcut menu's Mailbox),
## claiming (a free slot in the item's tab, a question for items) and deleting letters, and the result notices.
## Each request needs the character alive and 500 ms since the last.
class_name MailClient
extends FieldClient

const NO_SLOTS: String = "The inventory does not have enough free slots.\r\nPlease double check and try again."
const CLAIM_QUESTION: String = "Are you sure you want to claim the item on this character?"
const DELETE_QUESTION: String = "Are you sure you want to delete this mail?"
## A claim or delete while dead (SP 2746; ui-windows.md 79).
const DEAD: String = "You have made an incorrect request."
const GOT_ITEM: String = "You received a game item."
const GOT_MESOS: String = "You have received the Mesos.\r\n( %s meso )"
const GOT_EXP: String = "You have received the EXP.\r\n( %d exp )"
const NO_ITEM: String = "You were unable to receive a game item."
const FAILED: String = "Failed to receive reward. Please try again."
const REQUEST_GAP_MS: int = 500

var mails: Array = []
var _window: MailboxWindow
var _last_request_ms: int = -REQUEST_GAP_MS


## The Mailbox key or menu entry: opens or closes the window.
func toggle() -> void:
	if is_instance_valid(_window):
		_window.close_requested.emit()
		return
	_window = MailboxWindow.create()
	_window.set_mails(mails, false)
	_window.claim_requested.connect(_claim)
	_window.delete_requested.connect(_delete)
	var window: MailboxWindow = _window
	_window.close_requested.connect(
		func() -> void:
			window.queue_free()
			if _window == window:
				_window = null,
	)
	hud.show_room(_window)


## The Mailbox key.
func bind_hud() -> void:
	hud.mailbox_wanted.connect(toggle)


## The Mailbox messages from the server.
func register(router: MessageRouter) -> void:
	router.on(Packet.MAIL_LIST, _on_mail_list)
	router.on(Packet.MAIL_RESULT, _show_result)


func _on_mail_list(message: Dictionary) -> void:
	var append: bool = bool(message.get("append", false))
	if append:
		mails.append_array(message.get("mails", []))
	else:
		mails = (message.get("mails", []) as Array).duplicate(true)
	_refresh(append)
	if bool(message.get("open", false)) and not is_instance_valid(_window):
		toggle()


func _refresh(keep_selection: bool) -> void:
	if hud.status_bar != null:
		hud.status_bar.set_unread_mail(mails.size())
	if is_instance_valid(_window):
		_window.set_mails(mails, keep_selection)


func _remove(mail_id: int) -> void:
	var index: int = mails.find_custom(
		func(mail: Dictionary) -> bool:
			return int(mail["id"]) == mail_id,
	)
	if index >= 0:
		mails.remove_at(index)
	_refresh(true)
	if mails.is_empty() and is_instance_valid(_window):
		_window.close_requested.emit()


func _can_request() -> bool:
	if field.player_stats.hp <= 0:
		hud.show_notice(DEAD)
		return false
	var now: int = Time.get_ticks_msec()
	if now - _last_request_ms < REQUEST_GAP_MS:
		return false
	_last_request_ms = now
	return true


## Claims [param mail]: an item needs a free slot in its tab and asks first; other mail goes at once.
func _claim(mail: Dictionary) -> void:
	if int(mail["type"]) == Mail.TYPE_LETTER:
		return
	if int(mail["type"]) == Mail.TYPE_ITEM:
		var tab: int = ItemData.get_tab(int(mail["item_id"]))
		var held: Dictionary = field.inventory.get(tab, { })
		var used: int = held.keys().filter(
			func(slot: Variant) -> bool:
				return int(slot) > 0,
		).size()
		if used >= ItemWindow.get_slot_count(tab):
			hud.show_notice(NO_SLOTS)
			return
		hud.ask_yes_no(
			CLAIM_QUESTION,
			func() -> void:
				if _can_request():
					send(MailPackets.mail(int(mail["id"]), MailPackets.CLAIM)),
		)
		return
	if _can_request():
		send(MailPackets.mail(int(mail["id"]), MailPackets.CLAIM))


## Deletes letter [param mail] after the question; it leaves the list before the request.
func _delete(mail: Dictionary) -> void:
	hud.ask_yes_no(
		DELETE_QUESTION,
		func() -> void:
			if _can_request():
				_remove(int(mail["id"]))
				send(MailPackets.mail(int(mail["id"]), MailPackets.DELETE)),
	)


func _show_result(message: Dictionary) -> void:
	var result: int = int(message.get("result", 0))
	var mail: Dictionary = message.get("mail", { })
	var text: String = FAILED
	match result:
		MailPackets.RESULT_ITEM:
			text = GOT_ITEM
		MailPackets.RESULT_MESOS:
			text = GOT_MESOS % TextFormat.group_digits(int(mail.get("mesos", 0)))
		MailPackets.RESULT_EXP:
			text = GOT_EXP % int(mail.get("exp", 0))
		MailPackets.RESULT_NO_ITEM:
			text = NO_ITEM
	if result in [MailPackets.RESULT_ITEM, MailPackets.RESULT_MESOS, MailPackets.RESULT_EXP]:
		_remove(int(message.get("mail_id", 0)))
	hud.show_notice(text)
