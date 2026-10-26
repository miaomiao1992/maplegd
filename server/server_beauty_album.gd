## The Beauty Album on the server (items.md "Beauty, crates and stamps" 5, 10): per tab (0 hair, 1 face, 2 skin) the
## open slot count (3 at first, max 24 / 24 / 12) and the saved looks. Requests ([constant Packet.BEAUTY_ALBUM]):
## SAVE the current look into an open empty slot, APPLY a saved look (a swap: the current one takes its slot),
## DELETE, and FILM (a film from the Cash tab opens one more slot of its tab). Town maps only (SP 6240), 3 s apart
## (SP 261). Every answer sends the album ([constant Packet.BEAUTY_ALBUM_STATE]) with its result. The album lives in
## [member ServerCharacter.social] ("beauty_album").
class_name ServerBeautyAlbum
extends RefCounted

const SAVE: int = 1
const APPLY: int = 2
const DELETE: int = 3
const FILM: int = 4
const KEY: String = "beauty_album"
const TABS: Array[String] = [Beauty.HAIR, Beauty.FACE, Beauty.SKIN]
const MAX_SLOTS: Array[int] = [24, 24, 12]
const FREE_SLOTS: int = 3
## The films and the tab each opens a slot in (5554000 skin isn't sold).
const FILMS: Dictionary[int, int] = { 5553000: 0, 5552000: 1, 5554000: 2 }
const GAP_MS: int = 3000
## Results: 0 done; the others name their notice (items.md 10).
const OK: int = 0
const NOT_IN_TOWN: int = 6240
const IN_USE: int = 6241
const EMPTY: int = 6242
const NOT_OPEN: int = 6243
const FILMS_FULL: int = 6244
const NO_ITEM: int = 6246
const TOO_SOON: int = 261
const FILM_USED: int = 6248


static func get_album(character: ServerCharacter) -> Dictionary:
	var album: Dictionary = character.social.get_or_add(KEY, { })
	for tab: int in TABS.size():
		var entry: Dictionary = album.get_or_add(str(tab), { })
		entry.get_or_add("open", FREE_SLOTS)
		entry.get_or_add("slots", { })
	return album


## Sends the album with [param result] for [param action] (0 for none).
static func send(session: ClientSession, action: int = 0, result: int = OK, tab: int = 0) -> void:
	session.send_to_client(Packet.beauty_album_state(action, result, tab, get_album(session.character)))


static func handle(server: GameServer, session: ClientSession, message: Dictionary) -> void:
	var action: int = int(message.get("action", 0))
	var tab: int = int(message.get("tab", 0))
	var slot: int = int(message.get("slot", 0))
	var character: ServerCharacter = session.character
	var last: int = int(character.social.get("beauty_album_ms", -GAP_MS))
	if server.now_ms - last < GAP_MS:
		send(session, action, TOO_SOON, tab)
		return
	character.social["beauty_album_ms"] = server.now_ms
	if action == FILM:
		send(session, action, _use_film(session, slot), tab)
		return
	if tab < 0 or tab >= TABS.size():
		return
	if session.field == null or session.field.data.info == null or not session.field.data.info.town:
		send(session, action, NOT_IN_TOWN, tab)
		return
	var entry: Dictionary = get_album(character)[str(tab)]
	var slots: Dictionary = entry["slots"]
	var key: String = Beauty.KEYS[TABS[tab]]
	if slot < 0 or slot >= int(entry["open"]):
		send(session, action, NOT_OPEN, tab)
		return
	var current: int = int(character.appearance.get(key, _default(key)))
	var result: int = OK
	match action:
		SAVE:
			if slots.has(str(slot)):
				result = IN_USE
			else:
				slots[str(slot)] = current
		APPLY:
			if not slots.has(str(slot)):
				result = EMPTY
			else:
				var saved: int = int(slots[str(slot)])
				slots[str(slot)] = current
				ServerBeauty.set_appearance(session, Beauty.apply(character.appearance, TABS[tab], saved))
		DELETE:
			if not slots.has(str(slot)):
				result = EMPTY
			else:
				slots.erase(str(slot))
	send(session, action, result, tab)


## A film from Cash-tab [param slot]: one more open slot in its tab.
static func _use_film(session: ClientSession, slot: int) -> int:
	var character: ServerCharacter = session.character
	var entry_item: Array = character.inventory.tabs[ItemData.Tab.CASH].get(slot, [])
	if entry_item.is_empty() or not FILMS.has(int(entry_item[0])):
		return NO_ITEM
	var tab: int = FILMS[int(entry_item[0])]
	var entry: Dictionary = get_album(character)[str(tab)]
	if int(entry["open"]) >= MAX_SLOTS[tab]:
		return FILMS_FULL
	var taken: Array = character.inventory.take(ItemData.Tab.CASH, slot, 1)
	session.send_to_client(
		Packet.inventory_operation(
			ItemData.Tab.CASH,
			{ slot: character.inventory.tabs[ItemData.Tab.CASH].get(slot, [int(entry_item[0]), 0]) },
		)
	)
	if taken.is_empty():
		return NO_ITEM
	entry["open"] = int(entry["open"]) + 1
	return FILM_USED


static func _default(key: String) -> int:
	match key:
		"hair":
			return 30000
		"face":
			return 20000
	return 0
