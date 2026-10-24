## "Editing Home..." over a house owner in edit mode (decomp/spec/housing.md 15; UI/Housing.img/HomeDecoration/Edit,
## SP 6276): the "w" / "c" (stretched) / "e" frame 20 px tall at posEditingIcon (0, −75) over the character, the text
## (Arial 12 white) and the animated icon (2 frames × 500 ms) after it. The text's and icon's padding is assumed. Its
## scene (res://ui/<client>/EditHomeBalloon.tscn, made by [method build_extras]) holds the frame, the text and the
## icon, all laid out (the text never changes); the icon's frame follows the time.
class_name EditHomeBalloon
extends Control

const UI_NAME: String = "Housing"
const SCENE_NAME: String = "EditHomeBalloon"
const ROOT: String = "HomeDecoration/"
const TEXT: String = "Editing Home..."
const FONT_SIZE: int = 12
const PAD: float = 6.0
const ICON_GAP: float = 4.0
const ICON_WIDTH: float = 14.0
const TEXT_DROP: float = 3.0
const FRAME_MS: float = 500.0
const DEFAULT_AT := Vector2(0, -75)
const ICON: NodePath = ^"Icon"

var _icon_ms: float = 0.0
var _icon: SpriteAnimationData


static func create() -> EditHomeBalloon:
	var path: String = UiSceneBuilder.get_scene_path(Assets.root, SCENE_NAME)
	if ResourceLoader.exists(path):
		return load(path).instantiate() as EditHomeBalloon
	var balloon := EditHomeBalloon.new()
	balloon.build_extras()
	return balloon


## Adds the balloon's nodes (saved with its scene), laid out for the text: the frame, the text and the icon.
func build_extras() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 20
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	position = Vector2(layout.get_vector(ROOT + "vector:posEditingIcon")) if layout != null else DEFAULT_AT
	var font: Font = Assets.ui_font(FONT_SIZE)
	if layout == null or font == null:
		return
	var w: TextureRect = UiSceneBuilder.make_canvas(layout, ROOT + "Edit/w")
	var c: TiledTextureRect = UiSceneBuilder.make_tiled_canvas(layout, ROOT + "Edit/c")
	var e: TextureRect = UiSceneBuilder.make_canvas(layout, ROOT + "Edit/e")
	var text_width: float = font.get_string_size(TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	var width: float = PAD + text_width + ICON_GAP + ICON_WIDTH + PAD
	var left: float = -floorf(width / 2.0)
	var height: float = w.size.y
	w.name = "W"
	w.position = Vector2(left, -height)
	c.name = "C"
	c.position = Vector2(left + w.size.x, -height)
	c.size = Vector2(width - w.size.x - e.size.x, height)
	e.name = "E"
	e.position = Vector2(left + width - e.size.x, -height)
	for piece: Control in [w, c, e]:
		add_child(piece)
	var text := UiText.new()
	text.name = "Text"
	text.font = font
	text.font_size = FONT_SIZE
	text.color = Color.WHITE
	text.text = TEXT
	text.position = Vector2(left + PAD, -height + TEXT_DROP)
	add_child(text)
	var icon := TextureRect.new()
	icon.name = String(ICON)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.position = Vector2(left + PAD + text_width + ICON_GAP, -height + TEXT_DROP)
	add_child(icon)


func _ready() -> void:
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	_icon = layout.get_animation(ROOT + "Edit/icon") if layout != null else null
	_update_icon()


func _process(delta: float) -> void:
	_icon_ms += delta * 1000.0
	_update_icon()


func _update_icon() -> void:
	var icon: TextureRect = get_node_or_null(ICON)
	if icon == null:
		return
	icon.visible = _icon != null and not _icon.frames.is_empty()
	if not icon.visible:
		return
	var frame: SpriteData = _icon.frames[int(_icon_ms / FRAME_MS) % _icon.frames.size()]
	icon.texture = frame.texture
	icon.size = frame.texture.get_size()
