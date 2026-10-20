## The game's mouse cursor (decomp/spec/ui.md 29): UI/Cursor.img's animated states drawn above everything else,
## each frame at the mouse − its origin, at the HUD's UI scale, with the system cursor hidden. [method set_state]
## switches the state (restarting its animation) and [method restore] goes back to the previous one. The art is
## loaded once the client's assets are known (the field sets [member Assets.root]); until then the system cursor
## shows.
## Assumed until the RE answers: when each state is used (only the normal one so far), the loop and restart.
class_name GameCursor
extends CanvasLayer

const UI_NAME: String = "Cursor"
## Above every other layer.
const LAYER: int = 128
const NORMAL: int = 0

var state: int = NORMAL

var _previous: int = NORMAL
var _layout: UiLayoutData
var _sprite := UiAnimation.new()


func _ready() -> void:
	layer = LAYER
	_sprite.name = "Sprite"
	add_child(_sprite)


## Loads the art when the converted image exists, and hides the system cursor then.
func _load_layout() -> void:
	if not ResourceLoader.exists("%s/ui/%s.tres" % [Assets.root, UI_NAME]):
		return
	_layout = Assets.ui_layout(UI_NAME)
	if _layout != null:
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
		_show(state)


## Shows state [param new_state] (a UI/Cursor.img child), remembering the current one for [method restore].
func set_state(new_state: int) -> void:
	if new_state == state:
		return
	_previous = state
	state = new_state
	_show(state)


## Goes back to the state before the last [method set_state].
func restore() -> void:
	set_state(_previous)


func _show(shown: int) -> void:
	if _layout != null:
		_sprite.animation = _layout.get_animation(str(shown))


func _process(_delta: float) -> void:
	if _layout == null:
		_load_layout()
	var window_size := Vector2(get_viewport().get_visible_rect().size)
	var ui_scale: float = 2.0 if window_size.y >= Hud.UI_SCALE_HEIGHT else 1.0
	scale = Vector2(ui_scale, ui_scale)
	_sprite.position = (get_viewport().get_mouse_position() / ui_scale).floor()


func _notification(what: int) -> void:
	# The game's cursor stays inside the window; outside it the system's shows.
	match what:
		NOTIFICATION_WM_MOUSE_EXIT:
			_sprite.visible = false
		NOTIFICATION_WM_MOUSE_ENTER:
			_sprite.visible = true
