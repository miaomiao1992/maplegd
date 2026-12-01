@tool
## Data screen cell: a sound's res:// path, drawn as a play mark and its name ("Bgm00/FloralLife"). Clicking the cell
## plays it (the Data screen's player); the sound playing now shows a stop mark. A name without a converted file is
## drawn dimmed.
extends "res://addons/data_browser/yard/data_table/cell_types/cell_type.gd"

const PLAY: String = "▶  "
const STOP: String = "■  "
const PLAY_COLOR := Color("8be36b")
const MISSING_COLOR := Color(1, 1, 1, 0.35)

## The path of the sound playing now (set by the Data screen).
static var playing: String = ""


static func draw_cell(
	canvas: CanvasItem,
	rect: Rect2,
	value: Variant,
	column: ColumnConfig,
	style: CellStyle,
) -> void:
	if value == null:
		return
	var path: String = str(value)
	var font: Font = resolve_font(column, style.font)
	if not path.begins_with("res://"):
		draw_text(canvas, rect, path, font, style.font_size, HORIZONTAL_ALIGNMENT_LEFT, MISSING_COLOR)
		return
	var mark: String = STOP if path == playing else PLAY
	var mark_width: float = font.get_string_size(mark, HORIZONTAL_ALIGNMENT_LEFT, -1, style.font_size).x
	draw_text(canvas, rect, mark, font, style.font_size, HORIZONTAL_ALIGNMENT_LEFT, PLAY_COLOR)
	var text_rect := Rect2(rect.position + Vector2(mark_width, 0), rect.size - Vector2(mark_width, 0))
	draw_text(canvas, text_rect, label_of(path), font, style.font_size, HORIZONTAL_ALIGNMENT_LEFT,
			resolve_text_color(column, style))


## "Bgm00/FloralLife" for ".../sound/Bgm00/FloralLife.mp3", "Damage" for a mob's ".../Mob/0100100/Damage.mp3".
static func label_of(path: String) -> String:
	var folder: String = path.get_base_dir().get_file()
	var name: String = path.get_file().get_basename()
	return name if folder.is_valid_int() else "%s/%s" % [folder, name]


static func get_tooltip(value: Variant, _column: ColumnConfig) -> String:
	return "Click to play %s" % str(value) if str(value).begins_with("res://") else str(value)


static func get_sort_key(value: Variant, _column: ColumnConfig) -> Variant:
	return label_of(str(value)) if value != null else null


static func get_filter_key(value: Variant, _column: ColumnConfig) -> Variant:
	return label_of(str(value)) if value != null else ""
