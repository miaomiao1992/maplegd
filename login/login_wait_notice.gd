## The login stage's "connecting" dialog (decomp/spec/login-screens.md "Server select" 4; CLogin's wait notice), on
## its scene (res://ui/<client>/LoginWaitNotice.tscn, made by [method build_extras]): Notice/Loading/backgrnd
## (249 × 142, "Connecting to server" and the mushroom baked in) at (W / 2 − 124, H / 2 − 71), 20 px lower than a
## notice, with the looping Notice/Loading/circle spinner's top-left at (87, 34) in it. No buttons, no slide or
## fade: it appears and goes at once. It is modal, ignores Enter and Esc, and has no timeout; the stage closes it on
## the server's answer.
class_name LoginWaitNotice
extends Control

const UI_NAME: String = "LoginWaitNotice"
const BOX: NodePath = ^"Box"
const SPINNER: NodePath = ^"Box/Spinner"
const STAGE_SIZE := Vector2i(1366, 768)
const BOX_FROM_CENTER := Vector2(-124, -71)
const SPINNER_AT := Vector2(87, 34)


## A new dialog (from its scene when saved).
static func create() -> LoginWaitNotice:
	var notice := UiSceneBuilder.instantiate(UI_NAME) as LoginWaitNotice
	if notice == null:
		notice = LoginWaitNotice.new()
		notice.build_extras()
	return notice


## Adds the dialog's nodes (saved with its scene): the box with its background and the spinner.
func build_extras() -> void:
	var art: UiLayoutData = LoginArt.layout()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var box := Control.new()
	box.name = String(BOX)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.position = Vector2(STAGE_SIZE) / 2.0 + BOX_FROM_CENTER
	add_child(box)
	var background: TextureRect = LoginArt.canvas(art, "Notice/Loading/backgrnd", Vector2.ZERO)
	if background != null:
		background.name = "Background"
		box.add_child(background)
	var spinner := UiAnimation.new()
	spinner.name = String(SPINNER).get_file()
	spinner.animation = LoginArt.frames(art, "Notice/Loading/circle")
	var first: SpriteData = spinner.animation.frames[0] if not spinner.animation.frames.is_empty() else null
	spinner.position = SPINNER_AT + (Vector2(first.origin) if first != null else Vector2.ZERO)
	box.add_child(spinner)


func _enter_tree() -> void:
	LoginNotice.open_count += 1


func _exit_tree() -> void:
	LoginNotice.open_count -= 1


## Keys stop here while it shows (Enter and Esc do nothing).
func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		get_viewport().set_input_as_handled()
