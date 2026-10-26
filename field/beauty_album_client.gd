## The client's half of the Beauty Album (items.md "Beauty, crates and stamps" 5): the album the server sends (on
## entering, after every request), the window (the Equipment window's Beauty Album button; leaving its Beauty tab
## closes it), the requests with their questions, the result notices, and the films ("Use %s? This tab's slots will
## increase from %d to %d." SP 6247; full: SP 6244).
class_name BeautyAlbumClient
extends RefCounted

const NOTICES: Dictionary[int, String] = {
	ServerBeautyAlbum.NOT_IN_TOWN: "You can only use this in town.",
	ServerBeautyAlbum.IN_USE: "This slot is already in use.",
	ServerBeautyAlbum.EMPTY: "This slot is empty.",
	ServerBeautyAlbum.NOT_OPEN: "This slot is not available yet.",
	ServerBeautyAlbum.FILMS_FULL: "You cannot add any more Films.",
	ServerBeautyAlbum.NO_ITEM: "You do not have the required item.",
	ServerBeautyAlbum.FILM_USED: "A new Beauty Album slot has been unlocked.",
}
const TOO_SOON: String = "Try again in %d sec."
const FILM_QUESTION: String = "Use %s?\r\nThis tab's slots will increase from %d to %d."

var album: Dictionary = { }
var _hud: Hud
var _send: Callable
## {"look", "gender", "equipment" (the Equipment window), "now_ms"} for the local character.
var _get_self: Callable
var _window: BeautyAlbumWindow
var _last_request_ms: int = -ServerBeautyAlbum.GAP_MS


func _init(hud: Hud, send: Callable, get_self: Callable) -> void:
	_hud = hud
	_send = send
	_get_self = get_self


func toggle() -> void:
	if is_instance_valid(_window):
		close()
		return
	_window = BeautyAlbumWindow.create()
	_window.action_requested.connect(_request)
	_window.question_wanted.connect(
		func(text: String, on_yes: Callable) -> void:
			_hud.ask_yes_no(text, on_yes),
	)
	_window.close_requested.connect(close)
	_hud.show_beauty_album(_window)
	_refresh()


func close() -> void:
	if is_instance_valid(_window):
		_window.queue_free()
	_window = null


## The look changed (a salon, a coupon, an applied slot): the saved looks are redrawn on it.
func refresh() -> void:
	_refresh()


func handle(message: Dictionary) -> bool:
	if int(message.get("op", -1)) != Packet.BEAUTY_ALBUM_STATE:
		return false
	album = (message.get("album", { }) as Dictionary).duplicate(true)
	_refresh()
	var result: int = int(message.get("result", 0))
	if result == ServerBeautyAlbum.TOO_SOON:
		_hud.show_notice(TOO_SOON % ceili(ServerBeautyAlbum.GAP_MS / 1000.0))
	elif NOTICES.has(result):
		_hud.show_notice(NOTICES[result])
	return true


## A film from Cash-tab [param slot]: asks, then sends it (refused while its tab is full).
func use_film(slot: int, item_id: int) -> void:
	var tab: int = ServerBeautyAlbum.FILMS.get(item_id, -1)
	if tab < 0:
		return
	var open: int = int((album.get(str(tab), { }) as Dictionary).get("open", ServerBeautyAlbum.FREE_SLOTS))
	if open >= ServerBeautyAlbum.MAX_SLOTS[tab]:
		_hud.show_notice(NOTICES[ServerBeautyAlbum.FILMS_FULL])
		return
	var item: ItemData = Assets.item(item_id)
	_hud.ask_yes_no(
		FILM_QUESTION % [item.item_name if item != null else "", open, open + 1],
		func() -> void:
			_send.call(Packet.beauty_album(ServerBeautyAlbum.FILM, tab, slot)),
	)


func _request(action: int, tab: int, slot: int) -> void:
	var now: int = Time.get_ticks_msec()
	if now - _last_request_ms < ServerBeautyAlbum.GAP_MS:
		_hud.show_notice(TOO_SOON % ceili((ServerBeautyAlbum.GAP_MS - (now - _last_request_ms)) / 1000.0))
		return
	_last_request_ms = now
	_send.call(Packet.beauty_album(action, tab, slot))


func _refresh() -> void:
	if not is_instance_valid(_window):
		return
	var self_info: Dictionary = _get_self.call()
	_window.set_album(album, self_info.get("look", []), int(self_info.get("gender", 0)))
