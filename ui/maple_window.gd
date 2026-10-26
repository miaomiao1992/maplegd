## A HUD window: dragged by its title strip with [WindowPlacement]'s snapping (decomp/spec/ui.md 9), placed once
## when it is first shown, and with an optional option saved next to its position (ui.md 10).
##
## The drag lives in the window's own [method Control._gui_input] (the window calls [method handle_title_drag], or
## [method try_start_drag] / [method drag_to] after its own hit tests) rather than in a child control over the
## strip: the window only gets the presses its children (close buttons, tabs, fields) didn't stop, and a window
## whose tabs or rows reach into the strip still checks them before the drag, as it always did.
class_name MapleWindow
extends Control

## Left presses above this height (window coordinates) start a drag ([method try_start_drag]).
var drag_height: float = 20.0
## Whether the window has its first position (its own default, or a saved one the HUD restored): later shows
## keep wherever it is.
var placed: bool = false

## The cursor's offset in the window when the drag began; null while the window isn't dragged.
var _grab: Variant = null


## Whether the window is being dragged.
func is_dragging() -> bool:
	return _grab != null


## Starts dragging the window, grabbed at [param at] (window coordinates).
func start_drag(at: Vector2) -> void:
	_grab = at


## Starts dragging when [param at] is on the title strip (above [member drag_height]); returns whether it did.
func try_start_drag(at: Vector2) -> bool:
	if at.y >= drag_height:
		return false
	_grab = at
	return true


## Lets go of the window.
func end_drag() -> void:
	_grab = null


## Moves the window by drag step [param motion] while it is dragged; false (nothing moved) when it isn't dragged
## or [param motion] is null.
func drag_to(motion: InputEventMouseMotion) -> bool:
	if motion == null or _grab == null:
		return false
	position = _get_drag_position(motion, _grab)
	return true


## The title-bar input most windows share: every left press or release lets go, a left press on the strip grabs,
## and each left click is accepted; a drag step moves the window and is accepted.
func handle_title_drag(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.button_index == MOUSE_BUTTON_LEFT:
		end_drag()
		if click.pressed:
			try_start_drag(click.position)
		accept_event()
	if drag_to(event as InputEventMouseMotion):
		accept_event()


## The option saved with the window's position (WindowPlacement's uiOpt<id>), null when it has none.
func get_saved_option() -> Variant:
	return null


## Applies the window's saved option [param _value] (null when none is saved) as the HUD restores it.
func apply_saved_option(_value: Variant) -> void:
	pass


## Where drag step [param motion] puts the window, grabbed at [param grab]: snapped by [method WindowPlacement.drag].
func _get_drag_position(motion: InputEventMouseMotion, grab: Vector2) -> Vector2:
	return WindowPlacement.drag(self, motion, grab)
