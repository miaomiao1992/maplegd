## A plain text tooltip (decomp/spec/ui-drawing.md "Stats" tooltips): a box [member width] wide and 10 + 16 px per
## line tall, framed by UI/UIToolTip.img's 9-slice "Skill/Frame" (its corners, its edges and center stretched),
## with the text in Arial 12 white from (10, 5), broken at spaces, 16 px a line. Its
## scene (res://ui/<client>/ToolTip.tscn, made by [method build_extras]) holds the nine pieces and one text line to
## copy per line. Measured on a live CW screenshot (2026-10-20, the STR tooltip): the box, the frame's colors and
## the line pitch (the live breaks allow 284..292 px). CUIToolTip's text box (0x1426A3140, pad 5) measures the
## height from x 5 to width − 5 (290 px lines) but draws from x 10 to the same edge (285 px lines), so a line of
## 286..290 px gives one more drawn line than the box holds; the clone does the same.
class_name UiToolTip
extends Control

const UI_NAME: String = "ToolTip"
const TOOL_TIP_UI: String = "UIToolTip"
const FRAME: String = "Skill/Frame"
const PIECES: Array[String] = ["nw", "n", "ne", "w", "c", "e", "sw", "s", "se"]
const TEXT_LINE: NodePath = ^"Text/Line"
const FONT_SIZE: int = 12
const TEXT_AT := Vector2(10, 5)
const LINE_HEIGHT: int = 16
const EXTRA_HEIGHT: int = 10
## The text box's right margin and the height pass's left one.
const PAD: int = 5
const DEFAULT_WIDTH: int = 300

var width: int = DEFAULT_WIDTH


## A tooltip showing [param text], [param box_width] wide.
static func show_text(text: String, box_width: int = DEFAULT_WIDTH) -> UiToolTip:
	var path: String = UiSceneBuilder.get_scene_path(Assets.root, UI_NAME)
	var tool_tip: UiToolTip
	if ResourceLoader.exists(path):
		tool_tip = load(path).instantiate() as UiToolTip
	else:
		tool_tip = UiToolTip.new()
		tool_tip.build_extras()
	tool_tip.width = box_width
	tool_tip.set_text(text)
	return tool_tip


## Adds the tooltip's nodes, so its scene holds them: the frame's nine pieces and one text line.
func build_extras() -> void:
	var layout: UiLayoutData = Assets.ui_layout(TOOL_TIP_UI)
	if layout == null:
		return
	for piece: String in PIECES:
		var rect: TextureRect = UiSceneBuilder.make_canvas(layout, "%s/%s" % [FRAME, piece])
		rect.name = piece.to_upper()
		add_child(rect)
	var text := Control.new()
	text.name = "Text"
	text.position = TEXT_AT
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(text)
	var line := UiText.new()
	line.name = "Line"
	line.font = Assets.ui_font(FONT_SIZE)
	line.font_size = FONT_SIZE
	line.size = Vector2(DEFAULT_WIDTH - TEXT_AT.x, LINE_HEIGHT)
	text.add_child(line)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Lays [param text] out: its lines, the box's size and the frame.
func set_text(text: String) -> void:
	var template: UiText = get_node(TEXT_LINE)
	for child: Node in template.get_parent().get_children():
		if child != template:
			child.queue_free()
	var lines: PackedStringArray = _wrap(text, template.font, width - PAD - int(TEXT_AT.x))
	var measured: int = _wrap(text, template.font, width - PAD * 2).size()
	for index: int in lines.size():
		var line: UiText = template if index == 0 else template.duplicate()
		line.text = lines[index]
		line.position = Vector2(0, LINE_HEIGHT * index)
		if index > 0:
			line.name = "Line%d" % (index + 1)
			template.get_parent().add_child(line)
	size = Vector2(width, EXTRA_HEIGHT + LINE_HEIGHT * measured)
	_lay_frame()


## Places the frame's pieces around [member size]: corners at the corners, the edges and center stretched between.
func _lay_frame() -> void:
	var corner: Vector2 = (get_node(^"NW") as Control).size
	var inner: Vector2 = size - corner * 2.0
	var columns: Array[float] = [0.0, corner.x, size.x - corner.x]
	var rows: Array[float] = [0.0, corner.y, size.y - corner.y]
	var widths: Array[float] = [corner.x, inner.x, corner.x]
	var heights: Array[float] = [corner.y, inner.y, corner.y]
	for index: int in PIECES.size():
		var rect: TextureRect = get_node(NodePath(PIECES[index].to_upper()))
		@warning_ignore("integer_division")
		var row: int = index / 3
		rect.position = Vector2(columns[index % 3], rows[row])
		rect.size = Vector2(widths[index % 3], heights[row])


## Breaks [param text] at spaces so each line is at most [param wrap_width] wide.
static func _wrap(text: String, font: Font, wrap_width: int) -> PackedStringArray:
	var lines := PackedStringArray()
	for paragraph: String in text.replace("\r\n", "\n").split("\n"):
		var line: String = ""
		for word: String in paragraph.split(" "):
			var candidate: String = word if line.is_empty() else line + " " + word
			var too_wide: bool = font != null and \
					font.get_string_size(candidate, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x > wrap_width
			if not line.is_empty() and too_wide:
				lines.append(line)
				line = word
			else:
				line = candidate
		lines.append(line)
	return lines
