## The salon's style choice (items.md "Beauty, crates and stamps" 3, 10; the NPC dialog's avatar kind,
## UI/UtilDlgEx.img/UtilDlgEx_Avatar, 417 × 326): the speaker NPC standing in the left panel, the rich text in
## (110, 37)-(392, 140), one avatar (the character wearing the style shown) with its feet at (212, 256), paged by
## BtPrev (17, 213) / BtNext (356, 213), the style's name (Arial 11 white) centered in the bar under it, and BtOK /
## BtCancel / BtExit. OK answers the shown style; Cancel, Exit and Esc end the chat. The BtOn / BtOff toggle (79, 301)
## isn't shown (its use isn't known, M); the NPC's place and the name's are assumed (M).
class_name BeautyChoiceDialog
extends Control

signal answered(style: Variant)

const UI_NAME: String = "UtilDlgEx"
const ROOT: String = "UtilDlgEx_Avatar/"
const NAME_SIZE: int = 11
## The name bar baked under the avatar (measured on the art) and the NPC's feet in the left panel (assumed).
const NAME_BAR := Rect2(123, 265, 172, 16)
const NPC_FEET := Vector2(53, 140)

var npc_id: int = 0
var text: String = ""
var kind: String = ""
var styles: Array = []
## The character's look, the styles applied to it in turn.
var look: Array = []
var _index: int = 0
var _layout: UiLayoutData
var _avatar: Avatar
var _layer: Control
var _buttons: Dictionary[String, TextureButton] = {}


static func create(speaker: int, shown_text: String, style_kind: String, offered: Array, base_look: Array) \
		-> BeautyChoiceDialog:
	var dialog := BeautyChoiceDialog.new()
	dialog.npc_id = speaker
	dialog.text = shown_text
	dialog.kind = style_kind
	dialog.styles = offered
	dialog.look = base_look
	return dialog


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_layout = Assets.ui_layout(UI_NAME)
	if _layout == null:
		return
	var background: TextureRect = UiSceneBuilder.make_canvas(_layout, ROOT + "backgrnd")
	add_child(background)
	size = background.size
	_layer = Control.new()
	_layer.size = size
	_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.draw.connect(_draw_layer)
	add_child(_layer)
	var view := DialogTextView.new()
	var lt := Vector2(_layout.get_vector(ROOT + "textbox_lt"))
	var rb := Vector2(_layout.get_vector(ROOT + "textbox_rb"))
	view.position = lt
	view.size = rb - lt
	view.pieces = DialogText.layout(text, int(rb.x - lt.x), 0, DialogText.DEFAULT_COLOR)["pieces"]
	view.reveal_all()
	add_child(view)
	_avatar = Avatar.new()
	_avatar.position = Vector2(_layout.get_vector(ROOT + "avatarPos"))
	add_child(_avatar)
	for button_name: String in ["BtPrev", "BtNext", "BtOK", "BtCancel", "BtExit"]:
		var button: TextureButton = UiSceneBuilder.make_state_button(_layout, ROOT + button_name)
		var normal: SpriteData = _layout.get_canvas(ROOT + button_name + "/normal/0")
		if normal != null:
			button.position = -Vector2(normal.origin)
		button.name = button_name
		Hud.add_button_sounds(button)
		button.pressed.connect(_on_button.bind(button_name))
		add_child(button)
		_buttons[button_name] = button
	_show_style()


func _show_style() -> void:
	var shown: Array = Beauty.swap_look(look, kind, int(styles[_index])) if not styles.is_empty() else look
	_avatar.wear(shown)
	_avatar.show_action(_avatar.stand_action, false)
	_buttons["BtPrev"].disabled = _index <= 0
	_buttons["BtNext"].disabled = _index >= styles.size() - 1
	_layer.queue_redraw()


func _draw_layer() -> void:
	var npc: NpcData = Assets.npc(npc_id)
	var stand: SpriteAnimationData = npc.get_animation(Npc.STAND_ANIMATION) if npc != null else null
	if stand != null and not stand.frames.is_empty():
		_layer.draw_texture(stand.frames[0].texture, NPC_FEET - Vector2(stand.frames[0].origin))
	var font: Font = Assets.ui_font(NAME_SIZE)
	if font == null or styles.is_empty():
		return
	var style_name: String = Beauty.get_style_name(kind, int(styles[_index]))
	var width: float = font.get_string_size(style_name, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_SIZE).x
	_layer.draw_string(font, Vector2(NAME_BAR.position.x + floorf((NAME_BAR.size.x - width) / 2.0),
			NAME_BAR.position.y + 2 + font.get_ascent(NAME_SIZE)), style_name, HORIZONTAL_ALIGNMENT_LEFT, -1,
			NAME_SIZE, Color.WHITE)


func _on_button(button_name: String) -> void:
	match button_name:
		"BtPrev":
			_index = maxi(_index - 1, 0)
			_show_style()
		"BtNext":
			_index = mini(_index + 1, styles.size() - 1)
			_show_style()
		"BtOK":
			if styles.is_empty():
				_answer(null)
			else:
				_answer(int(styles[_index]))
		_:
			_answer(null)


func _answer(style: Variant) -> void:
	answered.emit(style)
	queue_free()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		_answer(null)
		get_viewport().set_input_as_handled()
