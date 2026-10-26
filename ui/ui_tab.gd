## A window tab: a toggle button in its strip's [ButtonGroup], over the tab's click area. Its look is two child
## [TextureRect]s saved at their own places, [member normal_look] and [member selected_look] (CW's selected tab
## art sits higher and is taller), shown by the pressed state. A press emits [signal chosen] (a press on the shown
## tab too); when it selected a new tab and the window kept it (it may refuse and show another tab), the tab sound
## plays here. The window shows the current tab with [method show_selected] (no signal, no sound). Tabs have no
## hover or click button sounds.
class_name UiTab
extends TextureButton

## A press selected this tab: the window shows tab [param tab_index], or refuses by showing another one.
signal chosen(tab_index: int)

const SOUND: String = "UI/Tab"

## The tab's number in its strip.
@export var index: int = 0
## The look shown while the tab isn't selected, and while it is.
@export var normal_look: NodePath = ^"Normal"
@export var selected_look: NodePath = ^"Selected"
## Whether selecting it plays the tab sound.
@export var sound: bool = true

var _shown_selected: bool = false


func _init() -> void:
	toggle_mode = true
	action_mode = ACTION_MODE_BUTTON_PRESS
	focus_mode = FOCUS_NONE
	# Hud.add_button_sounds skips it: a tab only has the tab sound.
	set_meta(&"ui_sounds", true)


## A new strip: the tab buttons of [param tabs] in one [ButtonGroup], the first one selected.
static func group(tabs: Array) -> void:
	var strip := ButtonGroup.new()
	for tab: UiTab in tabs:
		tab.button_group = strip
		tab.set_pressed_no_signal(tab == tabs[0])


## Plays the tab sound (also for a tab change by key or controller).
static func play_sound(from: Node) -> void:
	Sfx.play(from, SOUND)


## Shows the tab selected or not, without [signal chosen] or the sound.
func show_selected(selected: bool) -> void:
	set_pressed_no_signal(selected)
	_show_look(selected)


func _toggled(toggled_on: bool) -> void:
	if not toggled_on:
		_show_look(false)
		return
	# A press on the tab already shown keeps it pressed (the strip doesn't unpress) and toggles it on again.
	var again: bool = _shown_selected
	chosen.emit(index)
	if button_pressed:
		_show_look(true)
		if sound and not again:
			play_sound(self)


func _show_look(selected: bool) -> void:
	_shown_selected = selected
	var normal := get_node_or_null(normal_look) as CanvasItem
	var picked := get_node_or_null(selected_look) as CanvasItem
	if normal != null:
		normal.visible = not selected
	if picked != null:
		picked.visible = selected
