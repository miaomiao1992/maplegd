## A control whose look is child nodes on an internal "Canvas" holder ([method UiNodeCanvas.make_canvas]), made in
## [method Object._init] (a subclass's own [method Object._init] calls super() first): a subclass adds its pooled
## nodes once in [method _build_canvas] and fills or remakes them in [method _repaint], which runs at the end of the
## frame after [method queue_repaint] (once, however many changes). The first look is made at the end of the first
## frame.
class_name NodeCanvasControl
extends Control

## The internal holder of the look's nodes.
var _canvas: Control
var _repaint_queued: bool = false


## [param repaint_on_resize]: the look follows the size (as a drawn control redrew on a resize).
func _init(repaint_on_resize: bool = true) -> void:
	_canvas = UiNodeCanvas.make_canvas(self)
	_build_canvas()
	queue_repaint()
	if repaint_on_resize:
		resized.connect(queue_repaint)


## Fills the look's nodes at the end of the frame (once, however many changes).
func queue_repaint() -> void:
	if not _repaint_queued:
		_repaint_queued = true
		_run_repaint.call_deferred()


## Adds the nodes made once to [member _canvas] (none by default).
func _build_canvas() -> void:
	pass


## Fills (or makes again) the look's nodes on [member _canvas].
func _repaint() -> void:
	pass


func _run_repaint() -> void:
	_repaint_queued = false
	_repaint()
