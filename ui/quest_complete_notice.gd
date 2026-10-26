## The "Quest Complete!" notice (decomp/spec/quests.md 16; ui-drawing.md "FadeYesNo"): UI/FadeYesNo.img's
## "backgrnd3" (173 × 44) with "icon6", the quest's name at (29, 5) cut to the width − 70 and "Quest Complete!"
## (SP 1088) at (29, 18), both Arial 12 white. It sits at (W / 2 + 23, H − 98 − 5 × the notices already open), fades
## in over 1000 ms, stays 6000 ms and fades out over 1000 ms. No buttons. Its scene
## (res://ui/<client>/QuestCompleteNotice.tscn, made by [method build_extras]) holds the art and both lines.
class_name QuestCompleteNotice
extends Control

const UI_NAME: String = "FadeYesNo"
const SCENE_NAME: String = "QuestCompleteNotice"
const BACKGROUND: String = "FadeYesNo/backgrnd3"
const ICON: String = "FadeYesNo/icon6"
const TEXT: String = "Quest Complete!"
const NAME_NODE: NodePath = ^"QuestName"
const NAME_AT := Vector2(29, 5)
const TEXT_AT := Vector2(29, 18)
const NAME_MARGIN: int = 70
const ELLIPSIS: String = "..."
const FONT_SIZE: int = 12
const FADE_IN_MS: float = 1000.0
const HOLD_MS: float = 6000.0
const FADE_OUT_MS: float = 1000.0
## Where it sits: x W / 2 + 23, y H − 98, 5 px higher per notice already open.
const OFFSET := Vector2(23, -98)
const STACK_STEP: float = 5.0

var quest_name: String = ""
var _elapsed_ms: float = 0.0


## A notice for [param title], placed for a [param screen] of that size with [param open] notices already showing.
static func create(title: String, screen: Vector2, open: int) -> QuestCompleteNotice:
	var path: String = UiSceneBuilder.get_scene_path(Assets.root, SCENE_NAME)
	var notice: QuestCompleteNotice
	if ResourceLoader.exists(path):
		notice = load(path).instantiate() as QuestCompleteNotice
	else:
		notice = QuestCompleteNotice.new()
		notice.build_extras()
	notice.quest_name = title
	notice.position = Vector2(floorf(screen.x / 2.0), screen.y) + OFFSET - Vector2(0, STACK_STEP * open)
	notice.modulate.a = 0.0
	return notice


## Adds the notice's nodes (saved with its scene): the background, the icon, the name line and "Quest Complete!".
func build_extras() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	var background: SpriteData = layout.get_canvas(BACKGROUND) if layout != null else null
	size = background.texture.get_size() if background != null else Vector2(173, 44)
	for entry: Array in [["Background", BACKGROUND], ["Icon", ICON]]:
		var piece: SpriteData = layout.get_canvas(entry[1]) if layout != null else null
		if piece == null:
			continue
		var rect: TextureRect = UiSceneBuilder.make_canvas(layout, entry[1])
		rect.name = entry[0]
		rect.position = -Vector2(piece.origin)
		add_child(rect)
	for entry: Array in [[String(NAME_NODE), NAME_AT, ""], ["Text", TEXT_AT, TEXT]]:
		var label := UiText.new()
		label.name = entry[0]
		label.font = Assets.ui_font(FONT_SIZE)
		label.font_size = FONT_SIZE
		label.color = Color.WHITE
		label.position = entry[1]
		label.text = entry[2]
		add_child(label)


## The quest's name, cut with "..." to the width − 70.
func _ready() -> void:
	var label: UiText = get_node(NAME_NODE)
	var shown: String = quest_name
	var width: float = size.x - NAME_MARGIN
	var font: Font = label.font
	if font != null and font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x > width:
		while (
			shown.length() > 1
			and font.get_string_size(shown + ELLIPSIS, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x > width
		):
			shown = shown.left(-1)
		shown += ELLIPSIS
	label.text = shown


func _process(delta: float) -> void:
	_elapsed_ms += delta * 1000.0
	if _elapsed_ms < FADE_IN_MS:
		modulate.a = _elapsed_ms / FADE_IN_MS
	elif _elapsed_ms < FADE_IN_MS + HOLD_MS:
		modulate.a = 1.0
	elif _elapsed_ms < FADE_IN_MS + HOLD_MS + FADE_OUT_MS:
		modulate.a = 1.0 - (_elapsed_ms - FADE_IN_MS - HOLD_MS) / FADE_OUT_MS
	else:
		queue_free()
