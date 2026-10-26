## Key settings' messages (ui-windows.md "Client and server"): the presets, bindings and quick-slot keys.
## The ops stay in [Packet], the op registry.
class_name KeyMapPackets
extends RefCounted


## [param settings] travel as plain data ([method KeySettingsData.to_data]).
static func key_map(settings: KeySettingsData) -> Dictionary:
	return { "op": Packet.KEY_MAP, "settings": settings.to_data() }


static func change_key_map(preset: int, changes: Dictionary) -> Dictionary:
	return { "op": Packet.CHANGE_KEY_MAP, "preset": preset, "changes": changes }


static func select_key_preset(preset: int) -> Dictionary:
	return { "op": Packet.SELECT_KEY_PRESET, "preset": preset }


static func key_preset(preset: int) -> Dictionary:
	return { "op": Packet.KEY_PRESET, "preset": preset }


static func change_quick_slot_keys(keys: Array[int]) -> Dictionary:
	return { "op": Packet.CHANGE_QUICK_SLOT_KEYS, "keys": keys }
