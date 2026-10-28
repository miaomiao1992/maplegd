## Esc's stack (decomp/spec/ui.md "Esc"): the open windows in the order they opened, each with how it closes (the
## same path as its X). Clicking a window doesn't reorder it. Opening a window plays MenuUp, closing it MenuDown
## (audio.md 11).
class_name EscapeStack
extends RefCounted

## The open windows, oldest first.
var windows: Array[Control] = []
## How each window closes.
var _close: Dictionary[Control, Callable] = { }
## The node the sounds play on.
var _sound_node: Node


func _init(sound_node: Node) -> void:
	_sound_node = sound_node


## Puts [param window] on the stack each time it shows (closed by [param close]) and takes it off when it hides.
## Without [param open_sound] it opens silently (it still plays MenuDown as it closes).
func track(window: Control, close: Callable, open_sound: bool = true) -> void:
	_close[window] = close
	window.visibility_changed.connect(
		func() -> void:
			windows.erase(window)
			if open_sound or not window.visible:
				_play_menu_sound(window.visible)
			if window.visible:
				windows.append(window),
	)


## Puts [param window] (a room, a Cash Shop dialog) on the stack until it leaves the tree; Esc runs
## [param on_escape]. With [param sounds] it plays MenuUp now and MenuDown as it leaves.
func push(window: Control, on_escape: Callable, sounds: bool = true) -> void:
	_close[window] = on_escape
	windows.append(window)
	if sounds:
		_play_menu_sound(true)
	window.tree_exiting.connect(
		func() -> void:
			windows.erase(window)
			_close.erase(window)
			if sounds:
				_play_menu_sound(false),
	)


func is_empty() -> bool:
	return windows.is_empty()


## The most recently opened window still open, or null.
func get_top() -> Control:
	return null if windows.is_empty() else windows[-1]


## Closes the most recently opened window the way its X does; false when none is open.
func close_top() -> bool:
	if windows.is_empty():
		return false
	_close[windows[-1]].call()
	return true


## Closes every window, one after another (a map's "close all windows on entry" limit).
func close_all() -> void:
	while not windows.is_empty():
		var top: Control = windows[-1]
		# MapleChat stays: its close asks before leaving the room (assumed). A trade ends with the map anyway.
		if not top is MapleChatWindow:
			_close[top].call()
		windows.erase(top)


func _play_menu_sound(up: bool) -> void:
	Sfx.play(_sound_node, "UI/MenuUp" if up else "UI/MenuDown")
