## A request notice (ui.md "Request notices" 31a-31f): UI/FadeYesNo.img's "backgrnd0" (173 × 44) with a request icon,
## two lines at (29, 5) and (29, 18) in Arial 12 white, and 12 × 12 OK / Cancel buttons at (154, 7) and (154, 21).
## It sits at (W / 2 + 23, H − 98 − 5 × the notices already open), fades in over 1 s, stays 180 s and fades out over
## 1 s. A button answers ([signal answered]); letting it expire answers nothing. A buddy's login notice uses
## "backgrnd1" with "icon3", no buttons, for 6 s (social.md Buddy 5). Its scene
## (res://ui/<client>/RequestNotice.tscn, made by [method build_extras]) holds the art, the lines and the buttons.
class_name RequestNotice
extends Control

## The player chose: true for OK, false for Cancel.
signal answered(accepted: bool)

const UI_NAME: String = "FadeYesNo"
const SCENE_NAME: String = "RequestNotice"
const BACKGROUND: String = "FadeYesNo/backgrnd0"
## The friend notices' background (a buddy's login).
const FRIEND_BACKGROUND: String = "FadeYesNo/backgrnd1"
## The icons by request: party invites and friend requests "icon1", trade and MapleChat "icon2"; a login "icon3".
const PARTY_ICON: String = "FadeYesNo/icon1"
const LOGIN_ICON: String = "FadeYesNo/icon3"
## A notice without buttons (a login) stays this long.
const SHORT_HOLD_MS: float = 6000.0
const BACKGROUND_NODE: NodePath = ^"Background"
const ICON_NODE: NodePath = ^"Icon"
const FIRST_LINE_NODE: NodePath = ^"FirstLine"
const SECOND_LINE_NODE: NodePath = ^"SecondLine"
const OK_NODE: NodePath = ^"OK"
const CANCEL_NODE: NodePath = ^"Cancel"
const FIRST_LINE_AT := Vector2(29, 5)
const SECOND_LINE_AT := Vector2(29, 18)
const OK_AT := Vector2(154, 7)
const CANCEL_AT := Vector2(154, 21)
const FONT_SIZE: int = 12
const FADE_IN_MS: float = 1000.0
const HOLD_MS: float = 180000.0
const FADE_OUT_MS: float = 1000.0
const OFFSET := Vector2(23, -98)
const STACK_STEP: float = 5.0

var first_line: String = ""
var second_line: String = ""
var icon_path: String = PARTY_ICON
var background_path: String = BACKGROUND
## Whether it has OK / Cancel (a login notice doesn't, and stays only [constant SHORT_HOLD_MS]).
var with_buttons: bool = true
var _elapsed_ms: float = 0.0
var _answered: bool = false


## A notice with [param first] and [param second] lines and the icon at [param icon], placed for a [param screen] of
## that size with [param open] notices already showing.
static func create(
	first: String,
	second: String,
	icon: String,
	screen: Vector2,
	open: int,
	background: String = BACKGROUND,
	buttons: bool = true,
) -> RequestNotice:
	var path: String = UiSceneBuilder.get_scene_path(Assets.root, SCENE_NAME)
	var notice: RequestNotice
	if ResourceLoader.exists(path):
		notice = load(path).instantiate() as RequestNotice
	else:
		notice = RequestNotice.new()
		notice.build_extras()
	notice.first_line = first
	notice.second_line = second
	notice.icon_path = icon
	notice.background_path = background
	notice.with_buttons = buttons
	notice.position = Vector2(floorf(screen.x / 2.0), screen.y) + OFFSET - Vector2(0, STACK_STEP * open)
	notice.modulate.a = 0.0
	return notice


## Adds the notice's nodes (saved with its scene): the background, the icon, both lines and the two buttons.
func build_extras() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	var background: SpriteData = layout.get_canvas(BACKGROUND) if layout != null else null
	size = background.texture.get_size() if background != null else Vector2(173, 44)
	for entry: Array in [["Background", BACKGROUND], [String(ICON_NODE), PARTY_ICON]]:
		var piece: SpriteData = layout.get_canvas(entry[1]) if layout != null else null
		if piece == null:
			continue
		var rect: TextureRect = UiSceneBuilder.make_canvas(layout, entry[1])
		rect.name = entry[0]
		rect.position = -Vector2(piece.origin)
		add_child(rect)
	for entry: Array in [[String(FIRST_LINE_NODE), FIRST_LINE_AT], [String(SECOND_LINE_NODE), SECOND_LINE_AT]]:
		var label := UiText.new()
		label.name = entry[0]
		label.font = Assets.ui_font(FONT_SIZE)
		label.font_size = FONT_SIZE
		label.color = Color.WHITE
		label.position = entry[1]
		add_child(label)
	if layout == null:
		return
	for entry: Array in [
		[String(OK_NODE), "FadeYesNo/BtOK", OK_AT],
		[String(CANCEL_NODE), "FadeYesNo/BtCancel", CANCEL_AT],
	]:
		var button: TextureButton = UiSceneBuilder.make_state_button(layout, entry[1])
		button.name = entry[0]
		button.position = entry[2]
		add_child(button)


func _ready() -> void:
	(get_node(FIRST_LINE_NODE) as UiText).text = first_line
	(get_node(SECOND_LINE_NODE) as UiText).text = second_line
	var icon: TextureRect = get_node_or_null(ICON_NODE)
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	var art: SpriteData = layout.get_canvas(icon_path) if layout != null else null
	if icon != null and art != null:
		icon.texture = art.texture
		icon.size = art.texture.get_size()
		icon.position = -Vector2(art.origin)
	var back: TextureRect = get_node_or_null(BACKGROUND_NODE)
	var back_art: SpriteData = layout.get_canvas(background_path) if layout != null else null
	if back != null and back_art != null:
		back.texture = back_art.texture
	for entry: Array in [[OK_NODE, true], [CANCEL_NODE, false]]:
		var button: TextureButton = get_node_or_null(entry[0])
		if button != null:
			button.visible = with_buttons
			Hud.add_button_sounds(button)
			button.pressed.connect(_answer.bind(entry[1]))


func _get_hold() -> float:
	return HOLD_MS if with_buttons else SHORT_HOLD_MS


func _answer(accepted: bool) -> void:
	if _answered:
		return
	_answered = true
	answered.emit(accepted)
	queue_free()


func _process(delta: float) -> void:
	_elapsed_ms += delta * 1000.0
	if _elapsed_ms < FADE_IN_MS:
		modulate.a = _elapsed_ms / FADE_IN_MS
	elif _elapsed_ms < FADE_IN_MS + _get_hold():
		modulate.a = 1.0
	elif _elapsed_ms < FADE_IN_MS + _get_hold() + FADE_OUT_MS:
		modulate.a = 1.0 - (_elapsed_ms - FADE_IN_MS - _get_hold()) / FADE_OUT_MS
	else:
		# Expiry answers nothing (ui.md 31f).
		queue_free()
