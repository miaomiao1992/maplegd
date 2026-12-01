## A login-stage notice (decomp/spec/login-screens.md "Notices"), on its scene (res://ui/<client>/LoginNotice.tscn,
## made by [method build_extras]): Notice/backgrnd/1 at (558, 293) on screen with the baked text Notice/text/<key>
## at (17, 13), and an OK (BtYes) or Yes / No row centered 13 px above the bottom. It slides in from (+20, −20) over
## 100 ms and fades out over 300 ms; everything behind it is blocked. Enter answers yes, Esc no.
class_name LoginNotice
extends Control

## How many notices are up (the step windows ignore keys meanwhile).
static var open_count: int = 0

## The player answered (OK counts as yes).
signal answered(yes: bool)

const UI_NAME: String = "LoginNotice"
const FALLBACK_KEY: String = "cannotProcessRequest"
const BOX: NodePath = ^"Box"
const BACKGROUND: NodePath = ^"Box/Background"
const TEXT: NodePath = ^"Box/Text"
const YES: NodePath = ^"Box/Yes"
const NO: NodePath = ^"Box/No"
const AT := Vector2(558, 293)
const TEXT_AT := Vector2(17, 13)
const BUTTON_BOTTOM: int = 13
## Yes and No sit 10 px apart (login-screens.md "Notices" 2; audit P56-09).
const BUTTON_GAP: int = 10
const SLIDE_FROM := Vector2(20, -20)
const SLIDE_MS: float = 100.0
const FADE_MS: float = 300.0

var _box: Control
var _elapsed_ms: float = 0.0
var _closing_ms: float = -1.0


## A notice showing text [param key]; Yes / No when [param question], else OK.
static func create(key: String, question: bool = false) -> LoginNotice:
	var notice := UiSceneBuilder.instantiate(UI_NAME) as LoginNotice
	if notice == null:
		notice = LoginNotice.new()
		notice.build_extras()
	notice.show_key(key, question)
	return notice


## Adds the notice's nodes (saved with its scene): the box, its text and the Yes (OK) and No buttons.
func build_extras() -> void:
	var art: UiLayoutData = LoginArt.layout()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var box := Control.new()
	box.name = String(BOX)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	var background: TextureRect = LoginArt.canvas(art, "Notice/backgrnd/1", Vector2.ZERO)
	background.name = "Background"
	box.add_child(background)
	var text := TextureRect.new()
	text.name = "Text"
	text.position = TEXT_AT
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(text)
	for entry: Array in [["Yes", "Notice/BtYes"], ["No", "Notice/BtNo"]]:
		var button: TextureButton = LoginArt.state_button(art, entry[1], Vector2.ZERO)
		button.name = entry[0]
		box.add_child(button)


## Shows text [param key] and lays out OK, or Yes / No for a [param question].
func show_key(key: String, question: bool) -> void:
	_box = get_node(BOX)
	var sprite: SpriteData = LoginArt.layout().get_canvas("Notice/text/" + key)
	# A text the art doesn't have falls back to "cannot process the request" (login-screens.md "Notices").
	if sprite == null:
		push_warning("No login notice text %s." % key)
		sprite = LoginArt.layout().get_canvas("Notice/text/" + FALLBACK_KEY)
	var text: TextureRect = get_node(TEXT)
	if sprite != null:
		text.texture = sprite.texture
		text.size = sprite.texture.get_size()
	var height: float = (get_node(BACKGROUND) as Control).size.y
	var width: float = (get_node(BACKGROUND) as Control).size.x
	var buttons: Array[TextureButton] = [get_node(YES)]
	var no: TextureButton = get_node(NO)
	no.visible = question
	if question:
		buttons.append(no)
	var row_width: float = -BUTTON_GAP
	for button: TextureButton in buttons:
		row_width += button.texture_normal.get_size().x + BUTTON_GAP
	var x: float = floorf((width - row_width) / 2.0)
	for button: TextureButton in buttons:
		var face: Vector2 = button.texture_normal.get_size()
		button.position = Vector2(x, height - BUTTON_BOTTOM - face.y)
		x += face.x + BUTTON_GAP
	(get_node(YES) as TextureButton).pressed.connect(_close.bind(true))
	no.pressed.connect(_close.bind(false))
	_box.position = AT + SLIDE_FROM


func _enter_tree() -> void:
	open_count += 1


func _exit_tree() -> void:
	open_count -= 1


func _process(delta: float) -> void:
	_elapsed_ms += delta * 1000.0
	if _closing_ms >= 0.0:
		_closing_ms += delta * 1000.0
		_box.modulate.a = 1.0 - minf(_closing_ms / FADE_MS, 1.0)
		if _closing_ms >= FADE_MS:
			queue_free()
		return
	_box.position = AT + SLIDE_FROM * (1.0 - minf(_elapsed_ms / SLIDE_MS, 1.0))


## Keys go to the notice first and no further while it shows (audit P56-09: Enter stacked notices, Esc on a
## question went back a step).
func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null:
		return
	get_viewport().set_input_as_handled()
	if not key.pressed or key.echo or _closing_ms >= 0.0:
		return
	if key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER:
		_close(true)
	elif key.keycode == KEY_ESCAPE:
		_close(false)


func _close(yes: bool) -> void:
	if _closing_ms >= 0.0:
		return
	_closing_ms = 0.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	answered.emit(yes)
