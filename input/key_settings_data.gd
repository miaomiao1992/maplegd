## A character's key settings (decomp/spec/ui-windows.md 26-32, "Client and server"): three keyboard presets, the
## active one (CW keeps it in QuestEx 100972 "no"), and the quick slot's 32 keys (one list, in slot order). The
## server keeps them; the client's copy follows its messages. A new character gets the classic set in every preset.
class_name KeySettingsData
extends Resource

const PRESETS: int = 3
## The default sets a preset can be reset to (the Default dialog's order).
enum DefaultSet {
	CLASSIC = 0,
	MODERN = 1,
	COMPACT = 2,
}

@export var presets: Array[KeyMapData] = []
@export var active: int = 0
## The quick slot's keys (scan codes), in slot order.
@export var quick_slot_keys: Array[int] = []


## Settings with the classic defaults.
static func classic() -> KeySettingsData:
	var settings := KeySettingsData.new()
	for index: int in PRESETS:
		settings.presets.append(KeyMapData.make_default(DefaultSet.CLASSIC))
	settings.quick_slot_keys = KeyMapData.get_default_quick_slots(DefaultSet.CLASSIC)
	return settings


## The active preset's key map.
func get_active() -> KeyMapData:
	return presets[clampi(active, 0, presets.size() - 1)]


## A deep copy (for messages).
func copy() -> KeySettingsData:
	var settings := KeySettingsData.new()
	for preset: KeyMapData in presets:
		settings.presets.append(preset.copy())
	settings.active = active
	settings.quick_slot_keys = quick_slot_keys.duplicate()
	return settings
