## A character's key settings (decomp/spec/ui-windows.md 26-32, "Client and server"): three keyboard presets, the
## active one (CW keeps it in QuestEx 100972 "no"), and the quick slot's 32 keys (one list, in slot order). The
## server keeps them; the client's copy follows its messages. A new character gets the classic set in every preset.
class_name KeySettingsData
extends Resource

const PRESETS: int = 3
## The "preset" a key-map change names to change the controller map.
const CONTROLLER_PRESET: int = 3
## The controller map's codes (pad codes; ui.md "Controller" 4).
const CONTROLLER_CODES: int = 40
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
## The pet's HP and MP potions (item ids, 0 for none; the Equipment window's pethp / petmp slots): CW keeps them with
## the key map (FuncKeyMapped, ui-drawing.md "Equipment").
@export var pet_potions: Array[int] = [0, 0]
## The controller map (pad code → [type, id]; ui.md "Controller" 4): CW's 4th key map.
@export var controller: KeyMapData = KeyMapData.make_pad_default()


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


## The settings as plain data (each preset's bindings, the active preset, the quick slot keys): what a message or
## the database carries.
func to_data() -> Dictionary:
	var preset_data: Array = []
	for preset: KeyMapData in presets:
		preset_data.append(preset.bindings.duplicate(true))
	return {
		"presets": preset_data,
		"active": active,
		"quick_slot_keys": quick_slot_keys.duplicate(),
		"pet_potions": pet_potions.duplicate(),
		"controller": controller.bindings.duplicate(true),
	}


## Settings from [param data] ([method to_data]'s form).
static func from_data(data: Dictionary) -> KeySettingsData:
	var settings := KeySettingsData.new()
	for bindings: Dictionary in data.get("presets", []):
		var preset := KeyMapData.new()
		for scan: Variant in bindings:
			preset.bindings[int(scan)] = (bindings[scan] as Array).duplicate()
		settings.presets.append(preset)
	settings.active = int(data.get("active", 0))
	settings.quick_slot_keys.assign(data.get("quick_slot_keys", []))
	if data.has("controller"):
		settings.controller = KeyMapData.new()
		var pad: Dictionary = data["controller"]
		for code: Variant in pad:
			settings.controller.bindings[int(code)] = (pad[code] as Array).duplicate()
	var potions: Array = data.get("pet_potions", [0, 0])
	settings.pet_potions.assign([int(potions[0]), int(potions[1])] if potions.size() == 2 else [0, 0])
	return settings


## A deep copy.
func copy() -> KeySettingsData:
	var settings := KeySettingsData.new()
	for preset: KeyMapData in presets:
		settings.presets.append(preset.copy())
	settings.active = active
	settings.quick_slot_keys = quick_slot_keys.duplicate()
	settings.pet_potions = pet_potions.duplicate()
	settings.controller = controller.copy()
	return settings
