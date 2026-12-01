## The HUD's notices: the fading quest-complete and request notices stacked in the Notices layer, the scrolling
## notice (ticker) in the Windows layer, and the field timer under everything (FieldOverlay's first child).
class_name FadeNoticeStack
extends RefCounted

## The scrolling notice, made on first use.
var ticker: NoticeTicker
## The field timer while one runs.
var field_timer: FieldTimer
## The Notices, Windows and FieldOverlay layers and the HUD's root (the screen size, the sounds).
var _notices: Control
var _window_layer: Control
var _overlay_layer: Control
var _root: Control


func _init(notices: Control, window_layer: Control, overlay_layer: Control, root: Control) -> void:
	_notices = notices
	_window_layer = window_layer
	_overlay_layer = overlay_layer
	_root = root


## Shows the scrolling notice [param text] above the windows open now ("" hides it).
func show_ticker(text: String) -> void:
	if ticker == null:
		if text.is_empty():
			return
		ticker = NoticeTicker.create()
		_window_layer.add_child(ticker)
	_window_layer.move_child(ticker, -1)
	ticker.show_text(text)


## Shows a fading "Quest Complete!" notice for quest [param quest_name], above the ones already showing.
func show_quest_complete(quest_name: String) -> void:
	_notices.add_child(QuestCompleteNotice.create(quest_name, _root.size, _count_fade_notices()))
	# Every fading request notice plays Invite as it's made (quests.md 16; audio.md 11).
	Sfx.play(_root, "UI/Invite")


## Shows a request notice ([RequestNotice]) with [param first] and [param second] lines and [param icon], above the
## fade notices already showing, with the Invite sound unless [param silent] (the MapleChat invite; audio.md 11);
## connect to its [signal RequestNotice.answered].
func show_request_notice(
	first: String,
	second: String,
	icon: String,
	background: String = RequestNotice.BACKGROUND,
	buttons: bool = true,
	silent: bool = false,
) -> RequestNotice:
	var notice: RequestNotice = RequestNotice.create(
		first,
		second,
		icon,
		_root.size,
		_count_fade_notices(),
		background,
		buttons,
	)
	_notices.add_child(notice)
	if not silent:
		Sfx.play(_root, "UI/Invite")
	return notice


## Shows the field timer (one at a time), [param seconds] long on the clock [param get_now] (field ms).
func show_field_timer(seconds: int, get_now: Callable) -> void:
	remove_field_timer()
	field_timer = FieldTimer.create()
	field_timer.get_now = get_now
	_overlay_layer.add_child(field_timer)
	_overlay_layer.move_child(field_timer, 0)
	field_timer.start(seconds)


func remove_field_timer() -> void:
	if field_timer != null:
		field_timer.queue_free()
		field_timer = null


## How many fade notices (quest complete, requests) show now: each new one sits 5 px higher (ui.md 31d).
func _count_fade_notices() -> int:
	return (
		_notices
		.get_children()
		.filter(
			func(node: Node) -> bool:
				return ((node is QuestCompleteNotice or node is RequestNotice) and not node.is_queued_for_deletion()),
		)
		.size()
	)
