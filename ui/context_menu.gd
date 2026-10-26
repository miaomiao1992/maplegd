## A right-click menu (ui-windows.md 52 "Context menus"; UI/ContextMenu.img/ContextMenu): 100 wide and 15 × n + 24
## tall, at the cursor (x, y − 15); its items are the art's 85 × 14 buttons ("BtMemo", "BtEditGroup"…) at
## (9, 5 + 15i). The frame: "t2" at (0, 0) (the top border, the left pointer notch and item 0's row), "c" at
## (3, 20 + 15i) for items 1 … n − 2, and "s" at (3, 15n − 10) (the last item's row and the bottom border); the
## window's bottom 15 px stay transparent. A one-item menu is "wh" alone. A click on an item runs it and closes the
## menu; a click elsewhere or Esc closes it.
## The user menu (a right-click on another character; ui.md 30) is [method open_user]: 107 × (15n + 26) with its
## top-left at the cursor (kept 1 px inside the screen), "t" (100 × 22) at (0, 0), "c" at (0, 22 + 15i) for
## i < n − 1, "s" at (0, 15n + 7), and its buttons at (9, 22 + 15k).
class_name UiContextMenu
extends Control

const UI_NAME: String = "ContextMenu"
const ROOT: String = "ContextMenu/"
const WIDTH: float = 100.0
const ITEM_AT := Vector2(9, 5)
const ITEM_PITCH: float = 15.0
const OFFSET := Vector2(0, -15)
const USER_WIDTH: float = 107.0
const USER_ITEM_AT := Vector2(9, 22)
const SCREEN_INSET: float = 1.0

## [art name, Callable] per item, top to bottom.
var items: Array[Array] = []
## The user menu's frame and placement.
var user_frame: bool = false


## A menu of [param menu_items] ([art name, Callable] each) for the cursor at [param at].
static func open(menu_items: Array[Array], at: Vector2) -> UiContextMenu:
	var menu := UiContextMenu.new()
	menu.items = menu_items
	menu.position = (at + OFFSET).floor()
	return menu


## The user menu of [param menu_items] with its top-left at [param at], kept inside [param screen].
static func open_user(menu_items: Array[Array], at: Vector2, screen: Vector2) -> UiContextMenu:
	var menu := UiContextMenu.new()
	menu.items = menu_items
	menu.user_frame = true
	var menu_size := Vector2(USER_WIDTH, ITEM_PITCH * menu_items.size() + 26.0)
	menu.position = at.clamp(Vector2.ONE * SCREEN_INSET, screen - menu_size - Vector2.ONE * SCREEN_INSET).floor()
	return menu


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	size = Vector2(WIDTH, ITEM_PITCH * items.size() + 24.0)
	if user_frame:
		size = Vector2(USER_WIDTH, ITEM_PITCH * items.size() + 26.0)
	if layout == null:
		return
	var pieces: Array[Array] = []
	var count: int = items.size()
	if user_frame:
		pieces.append(["t", Vector2.ZERO])
		for index: int in count - 1:
			pieces.append(["c", Vector2(0, 22 + ITEM_PITCH * index)])
		pieces.append(["s", Vector2(0, ITEM_PITCH * count + 7)])
	elif count == 1:
		pieces.append(["wh", Vector2.ZERO])
	else:
		pieces.append(["t2", Vector2.ZERO])
		for index: int in range(1, count - 1):
			pieces.append(["c", Vector2(3, 20 + ITEM_PITCH * (index - 1))])
		pieces.append(["s", Vector2(3, ITEM_PITCH * count - 10)])
	for piece: Array in pieces:
		var rect: TextureRect = UiSceneBuilder.make_canvas(layout, ROOT + str(piece[0]))
		rect.position = piece[1]
		add_child(rect)
	for index: int in items.size():
		var button: TextureButton = UiSceneBuilder.make_state_button(layout, ROOT + str(items[index][0]))
		button.position = (USER_ITEM_AT if user_frame else ITEM_AT) + Vector2(0, ITEM_PITCH * index)
		Hud.add_button_sounds(button)
		var action: Callable = items[index][1]
		button.pressed.connect(
			func() -> void:
				queue_free()
				action.call(),
		)
		add_child(button)


func _input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and not get_global_rect().has_point(click.global_position):
		queue_free()
	elif event.is_action_pressed(&"ui_cancel"):
		queue_free()
		get_viewport().set_input_as_handled()
