## One key binding preset (decomp/spec/ui-windows.md 27-32): per scan code a [type, id] binding. The three default
## sets (classic, modern, compact) and their quick-slot keys come from the client's tables
## (decomp/decompiled/MapleStory/ui/character/keytables.txt). The right-hand Shift, Ctrl and Alt are aliases of the
## left-hand keys (they have no binding of their own).
class_name KeyMapData
extends Resource

## Binding types.
enum Type {
	NONE = 0,
	SKILL = 1,
	ITEM = 2,
	MENU = 4,
	ACTION = 5,
	FACE = 6,
}

## Menu functions (type 4) the clone acts on.
const MENU_EQUIP: int = 0
const MENU_ITEM: int = 1
const MENU_ABILITY: int = 2
const MENU_SKILL: int = 3
const MENU_WORLD_MAP: int = 5
## The user list on its Buddy and Party tabs (ui-windows.md 51).
const MENU_BUDDY: int = 4
const MENU_PARTY: int = 19
## MapleChat (default key "["; social.md "MapleChat" 6).
const MENU_MAPLE_CHAT: int = 6
## The Mailbox (default key ";"; ui-windows.md 28).
const MENU_MAILBOX: int = 58
## The Crafting Journal (default L).
const MENU_CRAFTING: int = 55
const MENU_MINIMAP: int = 7
const MENU_SET_KEY: int = 9
const MENU_QUEST: int = 8
## The channel window (default key ",").
const MENU_CHANNEL: int = 45
const MENU_CASH_SHOP: int = 22
const MENU_SHORTCUT: int = 14
const MENU_QUICK_SLOT: int = 15
## Toggles the chat log window's show / hide, like ChatLogMin / ChatLogMax ("Chat+").
const MENU_CHAT_EXPAND: int = 16
## The chat targets (on key-up only): All, the whisper name prompt, Party, Buddy (ui-windows.md "Menu functions in
## detail").
const MENU_CHAT_ALL: int = 10
const MENU_CHAT_WHISPER: int = 11
const MENU_CHAT_PARTY: int = 12
const MENU_CHAT_BUDDY: int = 13
## The menu functions that act when their key is let go.
const KEY_UP_MENUS: Array[int] = [MENU_CHAT_ALL, MENU_CHAT_WHISPER, MENU_CHAT_PARTY, MENU_CHAT_BUDDY]
## Hides all UI, the cursor too (F11 by default).
const MENU_PICTURE_MODE: int = 48
## Toggles the master mute.
const MENU_MUTE: int = 202
const MENU_KEYSET_1: int = 204
const MENU_KEYSET_2: int = 205
const MENU_KEYSET_3: int = 206
## Acts like Esc (decomp/spec/ui.md "Esc").
const MENU_ESCAPE: int = 401
## Confirm (the pad's X by default): a click over a window, else the open dialog's OK (ui.md "Controller" 5).
const MENU_CONFIRM: int = 400
const MENU_MENU: int = 46
## Takes a screenshot (ScrLk by default; ui-windows.md 73b).
const MENU_SCREENSHOT: int = 47
## Actions (type 5).
const ACTION_PICK_UP: int = 50
const ACTION_SIT: int = 51
const ACTION_ATTACK: int = 52
const ACTION_JUMP: int = 53
const ACTION_NPC_CHAT: int = 54
const ACTION_LEFT: int = 300
const ACTION_RIGHT: int = 301
const ACTION_UP: int = 302
const ACTION_DOWN: int = 303
## The face ids (type 6) F1-F7 carry.
const FIRST_FACE: int = 100

## The default sets: scan code → [type, id].
const CLASSIC: Dictionary[int, Array] = {
	1: [4, 46],
	9: [4, 13],
	10: [4, 12],
	11: [4, 10],
	16: [4, 8],
	17: [4, 5],
	18: [4, 0],
	23: [4, 1],
	24: [4, 4],
	25: [4, 19],
	26: [4, 6],
	27: [4, 15],
	29: [5, 52],
	31: [4, 2],
	35: [4, 11],
	37: [4, 3],
	38: [4, 55],
	39: [4, 58],
	40: [4, 16],
	43: [4, 9],
	44: [5, 50],
	45: [5, 51],
	50: [4, 7],
	51: [4, 45],
	56: [5, 53],
	57: [5, 54],
	59: [6, 100],
	60: [6, 101],
	61: [6, 102],
	62: [6, 103],
	63: [6, 104],
	64: [6, 105],
	65: [6, 106],
	67: [4, 22],
	68: [4, 14],
	70: [4, 47],
	72: [5, 302],
	75: [5, 300],
	77: [5, 301],
	80: [5, 303],
	87: [4, 48],
}
const MODERN: Dictionary[int, Array] = {
	1: [4, 46],
	9: [4, 13],
	10: [4, 12],
	11: [4, 10],
	17: [5, 302],
	21: [4, 2],
	22: [4, 0],
	23: [4, 1],
	24: [4, 4],
	25: [4, 19],
	26: [4, 6],
	27: [4, 15],
	29: [5, 52],
	30: [5, 300],
	31: [5, 303],
	32: [5, 301],
	33: [5, 54],
	35: [4, 11],
	36: [4, 8],
	37: [4, 3],
	38: [4, 55],
	39: [4, 58],
	40: [4, 16],
	43: [4, 9],
	44: [5, 50],
	45: [5, 51],
	49: [4, 7],
	50: [4, 5],
	51: [4, 45],
	57: [5, 53],
	59: [6, 100],
	60: [6, 101],
	61: [6, 102],
	62: [6, 103],
	63: [6, 104],
	64: [6, 105],
	65: [6, 106],
	67: [4, 22],
	68: [4, 14],
	70: [4, 47],
	87: [4, 48],
}
const COMPACT: Dictionary[int, Array] = {
	1: [4, 46],
	9: [4, 13],
	10: [4, 12],
	11: [4, 10],
	21: [4, 2],
	22: [4, 0],
	23: [4, 1],
	24: [4, 4],
	25: [4, 19],
	26: [4, 6],
	27: [4, 15],
	29: [5, 52],
	35: [4, 11],
	36: [4, 8],
	37: [4, 3],
	38: [4, 55],
	39: [4, 58],
	40: [4, 16],
	43: [4, 9],
	44: [5, 50],
	45: [5, 51],
	49: [4, 7],
	50: [4, 5],
	51: [4, 45],
	56: [5, 53],
	57: [5, 54],
	59: [6, 100],
	60: [6, 101],
	61: [6, 102],
	62: [6, 103],
	63: [6, 104],
	64: [6, 105],
	65: [6, 106],
	67: [4, 22],
	68: [4, 14],
	72: [5, 302],
	75: [5, 300],
	77: [5, 301],
	80: [5, 303],
	87: [4, 48],
	88: [4, 47],
}
## The default quick-slot keys (scan codes, slot order).
const CLASSIC_QUICK_SLOTS: Array[int] = [
	42,
	82,
	71,
	73,
	29,
	83,
	79,
	81,
	2,
	3,
	4,
	5,
	16,
	17,
	18,
	19,
	6,
	7,
	8,
	9,
	20,
	30,
	31,
	32,
	10,
	11,
	33,
	34,
	37,
	38,
	49,
	50,
]
const MODERN_QUICK_SLOTS: Array[int] = [
	16,
	18,
	19,
	20,
	44,
	45,
	46,
	47,
	2,
	3,
	4,
	5,
	29,
	56,
	44,
	45,
	6,
	7,
	8,
	9,
	46,
	22,
	23,
	36,
	10,
	11,
	37,
	38,
	24,
	25,
	49,
	50,
]
const COMPACT_QUICK_SLOTS: Array[int] = [
	16,
	17,
	18,
	19,
	30,
	31,
	32,
	33,
	2,
	3,
	4,
	5,
	29,
	56,
	44,
	45,
	6,
	7,
	8,
	9,
	46,
	22,
	23,
	36,
	10,
	11,
	37,
	38,
	24,
	25,
	49,
	50,
]
## The right-hand keys are aliases of the left-hand ones.
const SHARED_KEYS: Dictionary[int, int] = {
	ScanCodes.RIGHT_SHIFT: 42,
	ScanCodes.RIGHT_CTRL: 29,
	ScanCodes.RIGHT_ALT: 56,
}
## The default sets by [enum KeySettingsData.DefaultSet].
const DEFAULT_SETS: Array[Dictionary] = [CLASSIC, MODERN, COMPACT]
const DEFAULT_QUICK_SLOTS: Array[Array] = [CLASSIC_QUICK_SLOTS, MODERN_QUICK_SLOTS, COMPACT_QUICK_SLOTS]

## The controller map's codes (ui.md "Controller" 2, 4; decomp/decompiled/MapleStory/ui/controller/padmap.txt): the
## base buttons 0-11 (A, B, X, Y, LB, RB, D-pad up / down / left / right, Menu, View), then the LT layer's A, B, X, Y
## and D-pad at 24-31 and the RT layer's at 32-39.
enum Pad {
	A,
	B,
	X,
	Y,
	LB,
	RB,
	UP,
	DOWN,
	LEFT,
	RIGHT,
	MENU,
	VIEW,
}
const PAD_LT_LAYER: int = 24
const PAD_RT_LAYER: int = 32
## The buttons a trigger layer rebinds, in their layer order (code = layer + index).
const PAD_LAYERED: Array[int] = [Pad.A, Pad.B, Pad.X, Pad.Y, Pad.UP, Pad.DOWN, Pad.LEFT, Pad.RIGHT]
## The client's default controller map (padmap.txt).
const PAD_DEFAULT: Dictionary[int, Array] = {
	0: [Type.ACTION, ACTION_JUMP],
	1: [Type.MENU, MENU_ESCAPE],
	2: [Type.MENU, MENU_CONFIRM],
	3: [Type.ACTION, ACTION_ATTACK],
	4: [Type.ACTION, ACTION_SIT],
	5: [Type.ACTION, ACTION_PICK_UP],
	6: [Type.MENU, MENU_EQUIP],
	7: [Type.MENU, MENU_SKILL],
	8: [Type.MENU, MENU_ABILITY],
	9: [Type.MENU, MENU_ITEM],
	10: [Type.MENU, MENU_MENU],
	11: [Type.MENU, MENU_SHORTCUT],
	24: [Type.ACTION, ACTION_JUMP],
	28: [Type.MENU, MENU_WORLD_MAP],
	29: [Type.MENU, MENU_SET_KEY],
	30: [Type.MENU, MENU_QUEST],
	31: [Type.MENU, MENU_CRAFTING],
	32: [Type.ACTION, ACTION_JUMP],
	36: [Type.MENU, MENU_CASH_SHOP],
	37: [Type.MENU, MENU_PARTY],
	38: [Type.MENU, MENU_CHANNEL],
	39: [Type.MENU, MENU_BUDDY],
}

## Scan code → [type, id] (a controller map: pad code → [type, id]).
@export var bindings: Dictionary[int, Array] = { }


## A key map with default set [param default_set] ([enum KeySettingsData.DefaultSet]).
static func make_default(default_set: int) -> KeyMapData:
	var key_map := KeyMapData.new()
	var source: Dictionary = DEFAULT_SETS[default_set]
	for scan: int in source:
		key_map.bindings[scan] = (source[scan] as Array).duplicate()
	return key_map


## The default controller map.
static func make_pad_default() -> KeyMapData:
	var key_map := KeyMapData.new()
	for code: int in PAD_DEFAULT:
		key_map.bindings[code] = (PAD_DEFAULT[code] as Array).duplicate()
	return key_map


## Pad code of [param button] ([enum Pad]) in trigger [param layer] (0, [constant PAD_LT_LAYER] or
## [constant PAD_RT_LAYER]); the buttons a layer doesn't rebind keep their own code.
static func get_pad_code(button: int, layer: int) -> int:
	var index: int = PAD_LAYERED.find(button)
	return button if layer == 0 or index < 0 else layer + index


## Whether pad [param code] of controller map [param map] is a trigger-layer slot holding Jump drawn gray: Jump
## already sits on an earlier code (ui.md "Controller" 7e; the user saw it gray in the cross-style quick slot too).
static func is_gray_jump(map: KeyMapData, code: int) -> bool:
	if code < PAD_LT_LAYER or map.get_binding(code) != [Type.ACTION, ACTION_JUMP]:
		return false
	var codes: Array[int] = map.find(Type.ACTION, ACTION_JUMP)
	return not codes.is_empty() and codes.min() < code


## Whether pad [param code] of [param map] is a trigger-layer Jump under a base button holding Jump: it can't be
## overwritten (ui.md "Controller" 7f).
static func is_locked_jump(map: KeyMapData, code: int) -> bool:
	if code < PAD_LT_LAYER:
		return false
	var layer: int = PAD_RT_LAYER if code >= PAD_RT_LAYER else PAD_LT_LAYER
	var index: int = code - layer
	if index >= PAD_LAYERED.size():
		return false
	var jump: Array = [Type.ACTION, ACTION_JUMP]
	return map.get_binding(code) == jump and map.get_binding(PAD_LAYERED[index]) == jump


## The base button of trigger-layer pad [param code] (the code itself when it isn't a layer slot).
static func get_base_code(code: int) -> int:
	if code < PAD_LT_LAYER:
		return code
	var layer: int = PAD_RT_LAYER if code >= PAD_RT_LAYER else PAD_LT_LAYER
	var index: int = code - layer
	return PAD_LAYERED[index] if index < PAD_LAYERED.size() else code


## Binds Jump on [param button] of [param map] in its base layer and its LT / RT copies (ui.md "Controller" 7f);
## returns the codes written.
static func put_jump_copies(map: KeyMapData, button: int) -> Array[int]:
	var written: Array[int] = []
	if button not in PAD_LAYERED:
		return written
	for layer: int in [PAD_LT_LAYER, PAD_RT_LAYER]:
		var code: int = get_pad_code(button, layer)
		map.bindings[code] = [Type.ACTION, ACTION_JUMP]
		written.append(code)
	return written


## Default set [param default_set]'s quick-slot keys.
static func get_default_quick_slots(default_set: int) -> Array[int]:
	var keys: Array[int] = []
	keys.assign(DEFAULT_QUICK_SLOTS[default_set])
	return keys


## A copy of this key map.
func copy() -> KeyMapData:
	var key_map := KeyMapData.new()
	for scan: int in bindings:
		key_map.bindings[scan] = bindings[scan].duplicate()
	return key_map


## The binding of scan code [param scan] ([type, id]; [NONE, 0] when unbound).
func get_binding(scan: int) -> Array:
	return bindings.get(SHARED_KEYS.get(scan, scan), [Type.NONE, 0])


## The scan codes bound to [param type] [param id] (the right-hand Ctrl / Alt included).
func find(type: int, id: int) -> Array[int]:
	var scans: Array[int] = []
	for scan: int in bindings:
		if int(bindings[scan][0]) == type and int(bindings[scan][1]) == id:
			scans.append(scan)
			for shared: int in SHARED_KEYS:
				if SHARED_KEYS[shared] == scan:
					scans.append(shared)
	return scans
