## The login stage's screen-locked layer (decomp/spec/login-screens.md "Steps, camera and sound" 5; UI/Login.img
## Common, LoginStart), on its scene (res://ui/<client>/LoginFrame.tscn, made by [method build_extras]): the book
## frame, the step sign, Quit game (title only), Back (steps 2-4), Choose another world (steps 3-4) and the version
## ("Ver. " + the project's version: Arial 11 bold, antialiased, in the client's own opaque #8B8172, its glyph tops
## at y 6 and its end 70 px from the right). 1366 × 768, the screen's pixels.
class_name LoginFrame
extends Control

signal exit_pressed
signal back_pressed
signal world_select_pressed

const UI_NAME: String = "LoginFrame"
const SCREEN_SIZE := Vector2(1366, 768)
const FRAME: NodePath = ^"Frame"
const BANNER: NodePath = ^"Banner"
const EXIT: NodePath = ^"Exit"
const BACK: NodePath = ^"Back"
const WORLD_SELECT: NodePath = ^"WorldSelect"
const VERSION: NodePath = ^"Version"
const VERSION_FORMAT: String = "Ver. %s"
const VERSION_SETTING: String = "application/config/version"
const VERSION_RIGHT: int = 70
const VERSION_TOP: int = 6
const VERSION_SIZE: int = 11
const VERSION_COLOR := Color(0x8B8172FF)

var _art: UiLayoutData


static func create() -> LoginFrame:
	var frame := UiSceneBuilder.instantiate(UI_NAME) as LoginFrame
	if frame == null:
		frame = LoginFrame.new()
		frame.build_extras()
	return frame


## Adds the layer's nodes (saved with its scene).
func build_extras() -> void:
	_art = LoginArt.layout()
	size = SCREEN_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_add(LoginArt.canvas(_art, "Common/classicFrame", SCREEN_SIZE / 2.0), FRAME)
	var banner := TextureRect.new()
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.position = Vector2(_art.get_vector("LoginStart/StepBanner/pos"))
	_add(banner, BANNER)
	for entry: Array in [[EXIT, "BtExit"], [BACK, "BtPrev"], [WORLD_SELECT, "BtWorldSelect"]]:
		var path: String = "LoginStart/" + entry[1]
		_add(LoginArt.state_button(_art, path, Vector2(_art.get_vector(path + "/pos"))), entry[0])
	var version: UiText = LoginArt.text("", VERSION_SIZE, true, VERSION_COLOR)
	version.font = Assets.ui_font(VERSION_SIZE, true, "arial", true)
	_add(version, VERSION)


func _add(node: Control, node_name: NodePath) -> void:
	node.name = String(node_name)
	add_child(node)


func _ready() -> void:
	_art = LoginArt.layout()
	(get_node(EXIT) as TextureButton).pressed.connect(exit_pressed.emit)
	(get_node(BACK) as TextureButton).pressed.connect(back_pressed.emit)
	(get_node(WORLD_SELECT) as TextureButton).pressed.connect(world_select_pressed.emit)
	var version: UiText = get_node(VERSION)
	version.text = VERSION_FORMAT % str(ProjectSettings.get_setting(VERSION_SETTING, ""))
	version.position = Vector2(
		SCREEN_SIZE.x - VERSION_RIGHT - ceilf(LoginArt.text_width(version, version.text)),
		VERSION_TOP,
	)


## Shows step [param step_name]'s sign and buttons (Quit game on the title, Back after it, Choose another world on
## character select and creation).
func set_step(step_name: String) -> void:
	var banner: TextureRect = get_node(BANNER)
	var sprite: SpriteData = _art.get_canvas("LoginStart/StepBanner/" + step_name)
	if sprite != null:
		banner.texture = sprite.texture
		banner.size = sprite.texture.get_size()
	(get_node(EXIT) as Control).visible = step_name == "Title"
	(get_node(BACK) as Control).visible = step_name != "Title"
	(get_node(WORLD_SELECT) as Control).visible = step_name == "CharSelect" or step_name == "NewChar"


## Disables the buttons while the camera moves.
func set_locked(locked: bool) -> void:
	for path: NodePath in [EXIT, BACK, WORLD_SELECT]:
		(get_node(path) as TextureButton).disabled = locked
