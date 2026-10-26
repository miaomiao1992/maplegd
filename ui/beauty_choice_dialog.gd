## The salon's style choice (items.md "Beauty, crates and stamps" 3, 10; the NPC dialog's avatar kind,
## UI/UtilDlgEx.img/UtilDlgEx_Avatar, 417 × 326): the speaker NPC standing in the left panel, the rich text in
## (110, 37)-(392, 140), one avatar (the character wearing the style shown) with its feet at (212, 256), paged by
## BtPrev (17, 213) / BtNext (356, 213), the style's name (Arial 11 white) centered in the bar under it, and BtOK /
## BtCancel / BtExit. OK answers the shown style; Cancel, Exit and Esc end the chat. BtOff "TAKE OFF ALL" (79, 301)
## strips the equips from the avatar (skin, face and hair stay) and turns into BtOn "DEFAULT", which puts them back;
## the avatar never shows the weapon (items.md "Beauty" 10). The NPC's and the text's places are matched to live
## 18-57-45; the name's is assumed (M). Its scene
## (res://ui/<client>/BeautyChoiceDialog.tscn, made by [method build_extras]) holds the art, the NPC, the style's
## name, the text, the avatar and the buttons.
## In the Cash Shop ([member shop], a color coupon's detail button; login-and-channels.md 7 "Coupon dialog") only
## BtCancel (344, 299) and the toggle moved to (10, 301) show; BACK / NEXT wrap around and hide for a single style.
class_name BeautyChoiceDialog
extends Control

signal answered(style: Variant)

const UI_NAME: String = "UtilDlgEx"
const SCENE_NAME: String = "BeautyChoiceDialog"
const ROOT: String = "UtilDlgEx_Avatar/"
const NAME_SIZE: int = 11
## The name bar baked under the avatar (measured on the art) and the NPC's feet in the left panel (assumed).
const NAME_BAR := Rect2(123, 265, 172, 16)
const NAME_TOP: float = 2.0
const NPC_FEET := Vector2(53, 123)
## The text sits this far below textbox_lt (live 18-57-45: its glyph tops 8 px lower than the box's own place).
const TEXT_SHIFT := Vector2(0, 8)
const BUTTON_NAMES: Array[String] = ["BtPrev", "BtNext", "BtOK", "BtCancel", "BtExit", "BtOff", "BtOn"]
## The shop's TAKE OFF ALL / DEFAULT place.
const SHOP_TOGGLE_AT := Vector2(10, 301)
const NPC: NodePath = ^"Npc"
const STYLE_NAME: NodePath = ^"StyleName"
const TEXT: NodePath = ^"Text"
const AVATAR: NodePath = ^"Avatar"

var npc_id: int = 0
var text: String = ""
var kind: String = ""
var styles: Array = []
## The character's look, the styles applied to it in turn.
var look: Array = []
var _index: int = 0
## Shown from the Cash Shop (a preview only); the equips taken off there.
var shop: bool = false
var _stripped: bool = false
var _avatar: Avatar
var _buttons: Dictionary[String, TextureButton] = { }


static func create(
	speaker: int,
	shown_text: String,
	style_kind: String,
	offered: Array,
	base_look: Array,
) -> BeautyChoiceDialog:
	var path: String = UiSceneBuilder.get_scene_path(Assets.root, SCENE_NAME)
	var dialog: BeautyChoiceDialog
	if ResourceLoader.exists(path):
		dialog = load(path).instantiate() as BeautyChoiceDialog
	else:
		dialog = BeautyChoiceDialog.new()
		dialog.build_extras()
	dialog.npc_id = speaker
	dialog.text = shown_text
	dialog.kind = style_kind
	dialog.styles = offered
	dialog.look = base_look
	return dialog


## Adds the dialog's nodes (saved with its scene): the background, the NPC, the style's name, the text view, the
## avatar and the buttons.
func build_extras() -> void:
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	if layout == null:
		return
	var background: TextureRect = UiSceneBuilder.make_canvas(layout, ROOT + "backgrnd")
	background.name = "Background"
	add_child(background)
	size = background.size
	var npc := TextureRect.new()
	npc.name = String(NPC)
	npc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(npc)
	var style_name := UiText.new()
	style_name.name = String(STYLE_NAME)
	style_name.font = Assets.ui_font(NAME_SIZE)
	style_name.font_size = NAME_SIZE
	style_name.color = Color.WHITE
	style_name.position = Vector2(NAME_BAR.position.x, NAME_BAR.position.y + NAME_TOP)
	add_child(style_name)
	var view := DialogTextView.new()
	view.name = String(TEXT)
	var lt := Vector2(layout.get_vector(ROOT + "textbox_lt"))
	view.position = lt + TEXT_SHIFT
	view.size = Vector2(layout.get_vector(ROOT + "textbox_rb")) - lt - TEXT_SHIFT
	add_child(view)
	var avatar := Avatar.new()
	avatar.name = String(AVATAR)
	avatar.position = Vector2(layout.get_vector(ROOT + "avatarPos"))
	add_child(avatar)
	for button_name: String in BUTTON_NAMES:
		var button: TextureButton = UiSceneBuilder.make_state_button(layout, ROOT + button_name)
		var normal: SpriteData = layout.get_canvas(ROOT + button_name + "/normal/0")
		if normal != null:
			button.position = -Vector2(normal.origin)
		button.name = button_name
		add_child(button)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var view: DialogTextView = get_node_or_null(TEXT)
	if view == null:
		return
	view.pieces = DialogText.layout(text, int(view.size.x), 0, DialogText.DEFAULT_COLOR)["pieces"]
	view.reveal_all()
	_avatar = get_node(AVATAR)
	for button_name: String in BUTTON_NAMES:
		var button: TextureButton = get_node(button_name)
		Hud.add_button_sounds(button)
		button.pressed.connect(_on_button.bind(button_name))
		_buttons[button_name] = button
	var npc_data: NpcData = Assets.npc(npc_id)
	var stand: SpriteAnimationData = npc_data.get_animation(Npc.STAND_ANIMATION) if npc_data != null else null
	var npc: TextureRect = get_node(NPC)
	npc.visible = stand != null and not stand.frames.is_empty()
	if npc.visible:
		var frame: SpriteData = stand.frames[0]
		npc.texture = frame.texture
		npc.position = NPC_FEET - Vector2(frame.origin)
		npc.size = frame.texture.get_size()
	if shop:
		for button_name: String in ["BtOK", "BtExit"]:
			_buttons[button_name].visible = false
		_buttons["BtOff"].position = SHOP_TOGGLE_AT
		_buttons["BtOn"].position = SHOP_TOGGLE_AT
	_show_style()


func _show_style() -> void:
	# Never the weapon; no equips at all once stripped.
	var shown_look: Array = look.filter(
		func(entry: Array) -> bool:
			var slot: int = EquipSlots.get_slot(int(entry[1]))
			return slot == 0 or (not _stripped and slot != EquipSlots.WEAPON),
	)
	var shown: Array = Beauty.swap_look(shown_look, kind, int(styles[_index])) if not styles.is_empty() else shown_look
	_avatar.wear(shown)
	_avatar.show_action(_avatar.stand_action, false)
	_buttons["BtOff"].visible = not _stripped
	_buttons["BtOn"].visible = _stripped
	if shop:
		_buttons["BtPrev"].visible = styles.size() > 1
		_buttons["BtNext"].visible = styles.size() > 1
	else:
		_buttons["BtPrev"].disabled = _index <= 0
		_buttons["BtNext"].disabled = _index >= styles.size() - 1
	var style_name: UiText = get_node(STYLE_NAME)
	style_name.visible = not styles.is_empty() and style_name.font != null
	if style_name.visible:
		style_name.text = Beauty.get_display_name(kind, int(styles[_index]))
		var width: float = style_name.font.get_string_size(style_name.text, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_SIZE).x
		style_name.position.x = NAME_BAR.position.x + floorf((NAME_BAR.size.x - width) / 2.0)


func _on_button(button_name: String) -> void:
	match button_name:
		"BtPrev":
			_index = posmod(_index - 1, maxi(styles.size(), 1)) if shop else maxi(_index - 1, 0)
			_show_style()
		"BtNext":
			_index = posmod(_index + 1, maxi(styles.size(), 1)) if shop else mini(_index + 1, styles.size() - 1)
			_show_style()
		"BtOff", "BtOn":
			_stripped = button_name == "BtOff"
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
