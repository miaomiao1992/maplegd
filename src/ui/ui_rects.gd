## Hit tests that hold at any UI scale. [method Control.get_global_rect] pairs a canvas position with the control's
## unscaled size, so under the HUD's 2× UI scale (ui.md 13-14: a window at least 1440 px tall) it covers a quarter
## of what is drawn; these go through the control's own transform instead.
class_name UiRects
extends RefCounted


## [param control]'s drawn rectangle in canvas coordinates (its global transform applied to its size).
static func global_rect(control: Control) -> Rect2:
	return control.get_global_transform() * Rect2(Vector2.ZERO, control.size)


## Whether the mouse is over [param control].
static func has_mouse(control: Control) -> bool:
	return Rect2(Vector2.ZERO, control.size).has_point(control.get_local_mouse_position())


## Whether mouse event [param event] (as [method Node._input] gets it, in viewport coordinates) is over
## [param control].
static func has_event(control: Control, event: InputEventMouse) -> bool:
	var local := control.make_input_local(event) as InputEventMouse
	return local != null and Rect2(Vector2.ZERO, control.size).has_point(local.position)


## [param point] (canvas coordinates, e.g. [method CanvasItem.get_global_mouse_position]) over [param control].
static func has_global_point(control: Control, point: Vector2) -> bool:
	return Rect2(Vector2.ZERO, control.size).has_point(control.get_global_transform().affine_inverse() * point)
