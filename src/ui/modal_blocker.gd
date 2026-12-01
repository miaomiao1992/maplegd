## A screen-wide click blocker under one modal dialog (the HUD's Modals layer): it takes the mouse until the dialog
## closes, then frees itself. A centered dialog stays centered on every resize; an NPC dialog places itself.
class_name ModalBlocker
extends Control

## The dialog it holds.
var dialog: Control


## Puts [param held] over a new blocker added to [param layer]; [param centered] centers it now and on each resize.
static func open(layer: Control, held: Control, centered: bool) -> ModalBlocker:
	var blocker := ModalBlocker.new()
	blocker.mouse_filter = Control.MOUSE_FILTER_STOP
	blocker.set_anchors_preset(Control.PRESET_FULL_RECT)
	blocker.dialog = held
	layer.add_child(blocker)
	blocker.add_child(held)
	if centered:
		blocker.resized.connect(blocker.center)
		blocker.center()
	held.tree_exited.connect(blocker.queue_free)
	return blocker


## Centers the dialog on the blocker.
func center() -> void:
	dialog.position = ((size - dialog.size) / 2.0).floor()


## Whether its dialog is still up (neither it nor the blocker leaving).
func is_open() -> bool:
	return (
		is_inside_tree() and not is_queued_for_deletion()
		and is_instance_valid(dialog) and not dialog.is_queued_for_deletion()
	)
