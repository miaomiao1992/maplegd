## The HUD windows' saved positions ([WindowPlacement], ui.md 10-11): a window's position is saved for each
## resolution when it closes (and on exit and before a resolution change), and it is put at the saved one when it is
## first shown at a resolution (after its own first placement). Other windows snap to it.
class_name PlacementTracker
extends RefCounted

## The HUD's root: its size is the screen the positions are saved for.
var _root: Control
## Windows with a saved position: window → its id; the ones restored at the current resolution.
var _ids: Dictionary[Control, int] = { }
var _restored: Dictionary[Control, bool] = { }


func _init(root: Control) -> void:
	_root = root


## Tracks [param window] as window [param id].
func track(window: Control, id: int) -> void:
	_ids[window] = id
	WindowPlacement.register(window)
	window.visibility_changed.connect(
		func() -> void:
			if not window.visible:
				save(window, _root.size)
			elif not _restored.has(window):
				restore.call_deferred(window),
	)
	if window.visible:
		restore.call_deferred(window)


## Puts [param window] at its saved position for the current resolution, if it has one (else it keeps its own).
func restore(window: Control) -> void:
	if not is_instance_valid(window) or _restored.has(window):
		return
	var saved: Variant = WindowPlacement.load_saved(_ids[window], _root.size)
	var maple_window := window as MapleWindow
	if saved != null:
		# The window's own first placement must not run again over it.
		if maple_window != null:
			maple_window.placed = true
		window.position = saved
	# A window's saved option (the quest helper's collapsed state, uiOpt13; the minimap's state, uiOpt4).
	if maple_window != null:
		maple_window.apply_saved_option(WindowPlacement.load_option(_ids[window], _root.size, null))
	_restored[window] = true


## Saves [param window]'s position for the [param screen] resolution as it closes (ui.md 10): every window shown at
## this resolution, except one still at its cascade default (rule 11's table).
func save(window: Control, screen: Vector2) -> void:
	if not is_instance_valid(window) or not _restored.has(window):
		return
	var id: int = _ids[window]
	if window.position != WindowPlacement.get_cascade_default(id, screen):
		WindowPlacement.save(id, window.position, screen)


## Saves every shown window's position for the [param screen] resolution (the game closing, or a resolution change).
func save_shown(screen: Vector2) -> void:
	for window: Control in _restored.keys():
		if is_instance_valid(window) and window.visible:
			save(window, screen)


## A new resolution has positions of its own: shown windows take theirs now, hidden ones when next shown.
func restore_for_new_resolution() -> void:
	var old_restored: Array[Control] = _restored.keys()
	_restored.clear()
	for window: Control in old_restored:
		if is_instance_valid(window) and window.visible:
			restore.call_deferred(window)
