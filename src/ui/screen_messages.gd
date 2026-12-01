## The screen messages (Picture Mode's rules, the house editor's tip): one line at a time over the field, the next
## when it is done.
##
## The line (live 2026-10-25_16-35-04 / 07; ui-windows.md "Picture Mode"): bold #00FF00 Arial 20 (17 on screens
## narrower than 1024) with a 1 px black outline, centered on the screen, the glyph tops at y 92; it holds 2000 ms
## at full alpha, then fades out over 500 ms (no fade-in); the next line starts 3000 ms after the last.
class_name ScreenMessages
extends RefCounted

const COLOR := Color8(0x00, 0xFF, 0x00)
const SIZE: int = 20
const SMALL_SIZE: int = 17
const SMALL_WIDTH: float = 1024.0
const TOP: float = 92.0
const MS: int = 3000
const HOLD_MS: int = 2000
const FADE_MS: int = 500
## Arial 20 bold's glyph tops sit 4 px below its text cell's top (measured; the lines then match live to 2 px wide).
const GLYPH_TOP: float = 4.0

## The line showing (hidden when none).
var label := UiText.new()
## The lines waiting after it.
var _queue: Array[String] = []
## The HUD's root (the screen's width).
var _root: Control
## The shown line's hold, fade and wait before the next.
var _tween: Tween


## Adds the line to [param layer] (the Notices layer), centered across [param root].
func _init(layer: Control, root: Control) -> void:
	_root = root
	label.name = "ScreenMessage"
	label.font_size = SIZE
	label.color = COLOR
	label.outline_color = Color.BLACK
	label.visible = false
	layer.add_child(label)


## Shows [param lines] one after another (after the ones already waiting).
func show_lines(lines: Array[String]) -> void:
	var idle: bool = label.text.is_empty()
	_queue.append_array(lines)
	if idle:
		_show_next()


## Drops the waiting lines and hides the shown one.
func clear() -> void:
	_queue.clear()
	_show_next()


## Centers the line across the screen, its glyph tops at [constant TOP].
func place() -> void:
	label.position = Vector2(floorf((_root.size.x - label.size.x) / 2.0), TOP - GLYPH_TOP)


func _show_next() -> void:
	if _tween != null:
		_tween.kill()
		_tween = null
	label.text = "" if _queue.is_empty() else _queue.pop_front()
	label.visible = not label.text.is_empty()
	if not label.visible:
		return
	# Loaded here: the HUD is made before the field picks its asset root.
	var font_size: int = SMALL_SIZE if _root.size.x < SMALL_WIDTH else SIZE
	label.font = Assets.ui_font(font_size, true)
	label.font_size = font_size
	var font: Font = label.font
	var width: float = (
		font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x if font != null else 0.0
	)
	label.size = Vector2(width, font_size)
	place()
	# Above the fade notices already showing.
	label.get_parent().move_child(label, -1)
	label.modulate.a = 1.0
	_tween = label.create_tween()
	_tween.tween_interval(HOLD_MS / 1000.0)
	_tween.tween_property(label, ^"modulate:a", 0.0, FADE_MS / 1000.0)
	_tween.tween_interval((MS - HOLD_MS - FADE_MS) / 1000.0)
	_tween.tween_callback(_show_next)
