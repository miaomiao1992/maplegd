@tool
## Data screen cell: an index icon ([atlas page, x, y, width, height]) drawn at twice its size (smaller when the cell
## is smaller), centered and pixel-crisp. The page loads the first time a row with it is drawn.
extends "res://addons/data_browser/yard/data_table/cell_types/cell_type.gd"

const SCALE: float = 2.0

## Turns an icon region into its texture (set by the Data screen, which caches them).
static var loader: Callable


static func draw_cell(
	canvas: CanvasItem,
	rect: Rect2,
	value: Variant,
	_column: ColumnConfig,
	style: CellStyle,
) -> void:
	if value == null or not loader.is_valid():
		return
	var texture: Texture2D = loader.call(value)
	if texture == null:
		return
	var inner: Rect2 = rect.grow(-2.0)
	var target: Vector2 = texture.get_size() * SCALE
	target *= minf(1.0, minf(inner.size.x / target.x, inner.size.y / target.y))
	var target_rect := Rect2(inner.position + (inner.size - target) / 2.0, target)
	draw_filtered_texture_rect(canvas, style.pixelated_canvas_rid, texture, target_rect, style.frozen_width)


static func suppresses_tooltip() -> bool:
	return true


static func get_sort_key(value: Variant, _column: ColumnConfig) -> Variant:
	return 0 if value == null else 1


static func get_filter_key(_value: Variant, _column: ColumnConfig) -> Variant:
	return ""
