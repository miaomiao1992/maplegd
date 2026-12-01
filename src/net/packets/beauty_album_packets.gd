## The Beauty Album's messages ([ServerBeautyAlbum]) and the character's own new look.
## The ops stay in [Packet], the op registry.
class_name BeautyAlbumPackets
extends RefCounted


static func beauty_album(action: int, tab: int, slot: int) -> Dictionary:
	return { "op": Packet.BEAUTY_ALBUM, "action": action, "tab": tab, "slot": slot }


static func beauty_album_state(action: int, result: int, tab: int, album: Dictionary) -> Dictionary:
	return {
		"op": Packet.BEAUTY_ALBUM_STATE,
		"action": action,
		"result": result,
		"tab": tab,
		"album": album.duplicate(true),
	}


static func appearance_changed(values: Dictionary) -> Dictionary:
	return { "op": Packet.APPEARANCE, "appearance": values }
