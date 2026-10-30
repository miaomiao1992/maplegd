## The Beauty Album on the server (items.md "Beauty, crates and stamps" 5, 10): per tab (0 hair, 1 face, 2 skin) the
## open slot count (3 at first, max 24 / 24 / 12) and the saved looks. Requests ([constant Packet.BEAUTY_ALBUM]):
## SAVE the current look into an open empty slot, APPLY a saved look (a swap: the current one takes its slot),
## DELETE, and FILM (a film from the Cash tab opens one more slot of its tab). Town maps only (SP 6240), 3 s apart
## (SP 261; films aren't held). Every answer sends the album ([constant Packet.BEAUTY_ALBUM_STATE]) with its
## result. The album lives in [member ServerCharacter.social] ("beauty_album").
class_name ServerBeautyAlbum
extends RefCounted

const KEY: String = "beauty_album"


static func get_album(character: ServerCharacter) -> Dictionary:
	var album: Dictionary = character.social.get_or_add(KEY, { })
	for tab: int in BeautyAlbum.TABS.size():
		var entry: Dictionary = album.get_or_add(str(tab), { })
		entry.get_or_add("open", BeautyAlbum.FREE_SLOTS)
		entry.get_or_add("slots", { })
	return album


## Sends the album with [param result] for [param action] (0 for none).
static func send(session: ClientSession, action: int = 0, result: int = BeautyAlbum.OK, tab: int = 0) -> void:
	session.send_to_client(BeautyAlbumPackets.beauty_album_state(action, result, tab, get_album(session.character)))


static func handle(server: GameServer, session: ClientSession, message: Dictionary) -> void:
	var action: int = int(message.get("action", 0))
	var tab: int = int(message.get("tab", 0))
	var slot: int = int(message.get("slot", 0))
	var character: ServerCharacter = session.character
	# A film is an item use, not an album request: the 3 s gap doesn't hold it (the user, 2026-10-30).
	if action == BeautyAlbum.FILM:
		send(session, action, _use_film(session, slot), tab)
		return
	var last: int = int(character.social.get("beauty_album_ms", -BeautyAlbum.GAP_MS))
	if server.now_ms - last < BeautyAlbum.GAP_MS:
		send(session, action, BeautyAlbum.TOO_SOON, tab)
		return
	character.social["beauty_album_ms"] = server.now_ms
	if tab < 0 or tab >= BeautyAlbum.TABS.size():
		return
	if session.field == null or session.field.data.info == null or not session.field.data.info.town:
		send(session, action, BeautyAlbum.NOT_IN_TOWN, tab)
		return
	var entry: Dictionary = get_album(character)[str(tab)]
	var slots: Dictionary = entry["slots"]
	var key: String = Beauty.KEYS[BeautyAlbum.TABS[tab]]
	if slot < 0 or slot >= int(entry["open"]):
		send(session, action, BeautyAlbum.NOT_OPEN, tab)
		return
	var current: int = int(character.appearance.get(key, _default(key)))
	var result: int = BeautyAlbum.OK
	match action:
		BeautyAlbum.SAVE:
			if slots.has(str(slot)):
				result = BeautyAlbum.IN_USE
			else:
				slots[str(slot)] = current
		BeautyAlbum.APPLY:
			if not slots.has(str(slot)):
				result = BeautyAlbum.EMPTY
			else:
				var saved: int = int(slots[str(slot)])
				slots[str(slot)] = current
				ServerBeauty.set_appearance(session, Beauty.apply(character.appearance, BeautyAlbum.TABS[tab], saved))
		BeautyAlbum.DELETE:
			if not slots.has(str(slot)):
				result = BeautyAlbum.EMPTY
			else:
				slots.erase(str(slot))
	send(session, action, result, tab)


## A film from Cash-tab [param slot]: one more open slot in its tab.
static func _use_film(session: ClientSession, slot: int) -> int:
	var character: ServerCharacter = session.character
	var entry_item: Array = character.inventory.tabs[ItemData.Tab.CASH].get(slot, [])
	if entry_item.is_empty() or not BeautyAlbum.FILMS.has(int(entry_item[0])):
		return BeautyAlbum.NO_ITEM
	var tab: int = BeautyAlbum.FILMS[int(entry_item[0])]
	var entry: Dictionary = get_album(character)[str(tab)]
	if int(entry["open"]) >= BeautyAlbum.MAX_SLOTS[tab]:
		return BeautyAlbum.FILMS_FULL
	var taken: Array = GameServer.consume(session, ItemData.Tab.CASH, slot)
	if taken.is_empty():
		return BeautyAlbum.NO_ITEM
	entry["open"] = int(entry["open"]) + 1
	return BeautyAlbum.FILM_USED


static func _default(key: String) -> int:
	match key:
		"hair":
			return 30000
		"face":
			return 20000
	return 0
