## The game's mouse cursor (decomp/spec/ui.md 29): UI/Cursor.img's animated states drawn above everything else
## (the held item's icon included), each frame at the mouse − its origin, at the HUD's UI scale, with the system
## cursor hidden over the window; the hotspot stays at least 5 px inside the right edge. Which state shows:
## - 12 while the left button is held anywhere; releasing brings back the state from before the press;
## - 11 while an item is held ([member dragging]) or a binding is carried ([KeyDrag], the key binding window's held
##   binding; a live screenshot shows it over a dragged key);
## - 4 over an enabled button;
## - 5 over a filled item slot (a control's [code]get_cursor_state(at)[/code] answers for its own parts);
## - 1 over an NPC when nothing of the UI is under the mouse ([member world_hover]);
## - 0 otherwise.
## A state change restarts its (looping) animation. After 60 s without mouse input it hides until the mouse moves.
## The art is loaded once the client's assets are known (the field sets [member Assets.root]); until then the
## system cursor shows. CW sets these on events (entering a control, hovering, pressing); the clone works them out
## every frame, so leaving a button inside the same window goes back to 0 at once (in CW it waits for the next
## control; the RE found no reset there, M).
class_name GameCursor
extends CanvasLayer

const UI_NAME: String = "Cursor"
## Above every other layer.
const LAYER: int = 128
const NORMAL: int = 0
const WORLD_OBJECT: int = 1
const BUTTON: int = 4
const ITEM_SLOT: int = 5
## The up / down arrows (the expanded chat log's resize band, a scroll bar's thumb) and the left / right ones (a
## slider, a horizontal bar's thumb); the right stick's wheel mode follows them (ui.md "Controller" 5).
const RESIZE_BAND: int = 7
const SLIDER: int = 8
const PRESSED_ARROWS: Dictionary[int, int] = { RESIZE_BAND: 9, SLIDER: 10 }
const DRAGGING: int = 11
const PRESSED: int = 12
const RIGHT_MARGIN: float = 5.0
const IDLE_HIDE_MS: int = 60000
## The controller-mode variants (the hand with a red push button): 1 → 18, 4 → 29.
const CONTROLLER_STATES: Dictionary[int, int] = { WORLD_OBJECT: 18, BUTTON: 29 }

## An item (or skill) is held on the cursor (set by the window holding it).
static var dragging: bool = false
## Picture Mode hides the cursor.
static var hidden: bool = false
## A state a control holds while it captures the mouse (the chat log's resize: 9), over everything else; −1 for none.
static var forced_state: int = -1
## Whether an object of the world (an NPC) is under the mouse at [param at] (window pixels); set by the field.
static var world_hover: Callable = func(_at: Vector2) -> bool:
	return false

var state: int = NORMAL

var _layout: UiLayoutData
var _sprite := UiAnimation.new()
var _pressed: bool = false
var _last_mouse_ms: int = 0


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
		hide_system_cursor()
		_show(state)


## Hides the system cursor over the window: a transparent image for every cursor shape. The hidden mouse mode isn't
## used: on Windows it only hides the cursor while the window has focus, so it showed over an unfocused game window
## (the user, 2026-10-28).
static func hide_system_cursor() -> void:
	var image := Image.create_empty(1, 1, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	var blank := ImageTexture.create_from_image(image)
	for shape: int in Input.CURSOR_HELP + 1:
		Input.set_custom_mouse_cursor(blank, shape as Input.CursorShape)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Shows state [param new_state] (a UI/Cursor.img child), restarting its animation; the same state is a no-op.
func set_state(new_state: int) -> void:
	if new_state == state:
		return
	state = new_state
	# In controller mode a state is skinned as its pad variant when it's set (a mode change doesn't re-skin it).
	_show(CONTROLLER_STATES.get(state, state) if ControllerInput.mode else state)


func _show(shown: int) -> void:
	if _layout != null:
		_sprite.animation = _layout.get_animation(str(shown))


func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		_last_mouse_ms = Time.get_ticks_msec()
	var button := event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		_pressed = button.pressed


func _process(_delta: float) -> void:
	if _layout == null:
		_load_layout()
	var window_size := Vector2(get_viewport().get_visible_rect().size)
	var ui_scale: float = ScreenResolution.get_ui_scale(window_size)
	scale = Vector2(ui_scale, ui_scale)
	var mouse: Vector2 = get_viewport().get_mouse_position()
	var at: Vector2 = (mouse / ui_scale).floor()
	at.x = minf(at.x, window_size.x / ui_scale - RIGHT_MARGIN)
	_sprite.position = at
	_sprite.modulate.a = 0.0 if hidden or Time.get_ticks_msec() - _last_mouse_ms >= IDLE_HIDE_MS else 1.0
	set_state(_get_wanted_state(mouse))


## The state the mouse at [param mouse] (window pixels) calls for.
func _get_wanted_state(mouse: Vector2) -> int:
	if forced_state >= 0:
		return forced_state
	var hovered: Control = get_viewport().gui_get_hovered_control()
	var over: int = NORMAL
	if hovered != null and hovered.has_method(&"get_cursor_state"):
		over = int(hovered.call(&"get_cursor_state", hovered.get_local_mouse_position()))
	if _pressed:
		# The arrows keep their pressed look (7 → 9, 8 → 10); anything else shows the pressed hand.
		return PRESSED_ARROWS.get(over, PRESSED)
	if dragging or KeyDrag.is_carrying():
		return DRAGGING
	if hovered == null:
		return WORLD_OBJECT if world_hover.call(mouse) else NORMAL
	var button := hovered as BaseButton
	# Window tabs are CW's tab controls, not buttons: no button cursor (the user, live 2026-10-29).
	if button != null and not button.disabled and button is not UiTab:
		return BUTTON
	return over


func _notification(what: int) -> void:
	# The game's cursor stays inside the window; outside it the system's shows.
	match what:
		NOTIFICATION_WM_MOUSE_EXIT:
			_sprite.visible = false
		NOTIFICATION_WM_MOUSE_ENTER:
			_sprite.visible = true
