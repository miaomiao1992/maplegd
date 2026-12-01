@tool
## Data screen cell: a value or a comma-separated list of values ("Fire: Weak, Ice: Strong"), each drawn in its own
## color. Known words (elements, jobs, flags) have fixed colors; anything else gets a stable color from its text.
extends "res://addons/data_browser/yard/data_table/cell_types/cell_type.gd"

const SEPARATOR: String = ", "
## Colors by the part before a ":" ("Fire" for "Fire: Weak").
const COLORS: Dictionary[String, Color] = {
	"Fire": Color("ff7a52"),
	"Ice": Color("7fd4ff"),
	"Lightning": Color("ffe066"),
	"Poison": Color("8be36b"),
	"Holy": Color("fff3b0"),
	"Dark": Color("b28cff"),
	"Physical": Color("c8c8c8"),
	"Beginner": Color("d9d9d9"),
	"All": Color("d9d9d9"),
	"Swordsman": Color("ff8a7a"),
	"Fighter": Color("ff8a7a"),
	"Page": Color("ff8a7a"),
	"Spearman": Color("ff8a7a"),
	"Magician": Color("8fb4ff"),
	"Wizard (Fire,Poison)": Color("8fb4ff"),
	"Wizard (Ice,Lightning)": Color("8fb4ff"),
	"Cleric": Color("8fb4ff"),
	"Archer": Color("8be36b"),
	"Hunter": Color("8be36b"),
	"Crossbowman": Color("8be36b"),
	"Rogue": Color("c99bff"),
	"Assassin": Color("c99bff"),
	"Bandit": Color("c99bff"),
	"Boss": Color("ff6b6b"),
	"Undead": Color("b28cff"),
	"Aggressive": Color("ffa94d"),
	"Flying": Color("7fd4ff"),
	"Passive": Color("a0a0a0"),
	"Active": Color("8be36b"),
	"Yes": Color("8be36b"),
}
## Lightness and saturation of the colors made from text (OKHSL), readable on the dark editor theme.
const HASH_SATURATION: float = 0.75
const HASH_LIGHTNESS: float = 0.76


static func draw_cell(
	canvas: CanvasItem,
	rect: Rect2,
	value: Variant,
	column: ColumnConfig,
	style: CellStyle,
) -> void:
	if value == null:
		return
	var font: Font = resolve_font(column, style.font)
	var margin: int = H_ALIGNMENT_MARGINS[HORIZONTAL_ALIGNMENT_LEFT]
	var parts: PackedStringArray = str(value).split(SEPARATOR, false)
	var x: float = rect.position.x + margin
	for index: int in parts.size():
		var label: String = parts[index] + (SEPARATOR if index < parts.size() - 1 else "")
		var width: float = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, style.font_size).x
		var remaining: float = rect.end.x - x - margin
		var part_rect := Rect2(x - margin, rect.position.y, remaining + margin * 2, rect.size.y)
		draw_text(canvas, part_rect, label, font, style.font_size, HORIZONTAL_ALIGNMENT_LEFT, color_of(parts[index]))
		if width > remaining:
			return
		x += width


## The color of one value: by its known name, else made from its text.
static func color_of(part: String) -> Color:
	var name: String = part.get_slice(":", 0).strip_edges()
	if COLORS.has(name):
		return COLORS[name]
	var hue: float = float(hash(name) & 0xffff) / 65535.0
	return Color.from_ok_hsl(hue, HASH_SATURATION, HASH_LIGHTNESS)
