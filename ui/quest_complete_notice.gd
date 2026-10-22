## The "Quest Complete!" notice (decomp/spec/quests.md 16; ui-drawing.md "FadeYesNo"): UI/FadeYesNo.img's
## "backgrnd3" (173 × 44) with "icon6", the quest's name at (29, 5) cut to the width − 70 and "Quest Complete!"
## (SP 1088) at (29, 18), both Arial 12 white. It sits at (W / 2 + 23, H − 98 − 5 × the notices already open), fades
## in over 1000 ms, stays 6000 ms and fades out over 1000 ms. No buttons.
class_name QuestCompleteNotice
extends Control

const UI_NAME: String = "FadeYesNo"
const BACKGROUND: String = "FadeYesNo/backgrnd3"
const ICON: String = "FadeYesNo/icon6"
const TEXT: String = "Quest Complete!"
const NAME_AT := Vector2(29, 5)
const TEXT_AT := Vector2(29, 18)
const NAME_MARGIN: int = 70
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
	var notice := QuestCompleteNotice.new()
	notice.quest_name = title
	notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	var background: SpriteData = layout.get_canvas(BACKGROUND) if layout != null else null
	notice.size = background.texture.get_size() if background != null else Vector2(173, 44)
	notice.position = Vector2(floorf(screen.x / 2.0), screen.y) + OFFSET - Vector2(0, STACK_STEP * open)
	notice.modulate.a = 0.0
	return notice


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


func _draw() -> void:
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	if layout == null:
		return
	for path: String in [BACKGROUND, ICON]:
		var piece: SpriteData = layout.get_canvas(path)
		if piece != null:
			draw_texture(piece.texture, -Vector2(piece.origin))
	var font: Font = Assets.ui_font(FONT_SIZE)
	if font == null:
		return
	var shown: String = quest_name
	var width: float = size.x - NAME_MARGIN
	if font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x > width:
		while shown.length() > 1 and font.get_string_size(shown + "...", HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x > width:
			shown = shown.left(-1)
		shown += "..."
	var ascent: float = font.get_ascent(FONT_SIZE)
	draw_string(font, NAME_AT + Vector2(0, ascent), shown, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color.WHITE)
	draw_string(font, TEXT_AT + Vector2(0, ascent), TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color.WHITE)
