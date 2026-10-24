## A right-click menu (ui-windows.md 52 "Context menus"; UI/ContextMenu.img/ContextMenu): 100 wide and 15 × n + 24
## tall, at the cursor (x, y − 15); its items are the art's 85 × 14 buttons ("BtMemo", "BtEditGroup"…) at
## (9, 5 + 15i). The frame is "t2", then "c" for each further item, then "s" (assumed from the pieces' heights: they
## add up to the spec's height). A click on an item runs it and closes the menu; a click elsewhere or Esc closes it.
class_name UiContextMenu
extends Control

const UI_NAME: String = "ContextMenu"
const ROOT: String = "ContextMenu/"
const WIDTH: float = 100.0
const ITEM_AT := Vector2(9, 5)
const ITEM_PITCH: float = 15.0
const OFFSET := Vector2(0, -15)

## [art name, Callable] per item, top to bottom.
var items: Array[Array] = []


## A menu of [param menu_items] ([art name, Callable] each) for the cursor at [param at].
static func open(menu_items: Array[Array], at: Vector2) -> UiContextMenu:
	var menu := UiContextMenu.new()
	menu.items = menu_items
	menu.position = (at + OFFSET).floor()
	return menu


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	size = Vector2(WIDTH, ITEM_PITCH * items.size() + 24.0)
	if layout == null:
		return
	var y: float = 0.0
	var pieces: Array[String] = ["t2"]
	for index: int in range(1, items.size()):
		pieces.append("c")
	pieces.append("s")
	for piece: String in pieces:
		var rect: TextureRect = UiSceneBuilder.make_canvas(layout, ROOT + piece)
		rect.position = Vector2(0, y)
		add_child(rect)
		y += rect.size.y
	for index: int in items.size():
		var button: TextureButton = UiSceneBuilder.make_state_button(layout, ROOT + str(items[index][0]))
		button.position = ITEM_AT + Vector2(0, ITEM_PITCH * index)
		Hud.add_button_sounds(button)
		var action: Callable = items[index][1]
		button.pressed.connect(func() -> void:
			queue_free()
			action.call())
		add_child(button)


func _input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and not get_global_rect().has_point(click.global_position):
		queue_free()
	elif event.is_action_pressed(&"ui_cancel"):
		queue_free()
		get_viewport().set_input_as_handled()
