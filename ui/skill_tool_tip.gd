## The skill tooltip (CUIToolTip__SetToolTip_Skill_q, decomp/spec/ui-drawing.md "Skill tooltip"), on its scene
## (res://ui/<client>/SkillToolTip.tscn, made by [method build_extras]): UIToolTip.img's "Skill/Frame" 9-slice,
## UI/Tooltip.img's "Equip/Dot/0" raw at (10, 15) before the name (Arial 14 bold white, cell at (18, 10), one line),
## the 72 × 72 "iconBackgrnd" raw at (13, 31) holding the skill's icon doubled (nearest) at (17, 35), the
## description (Arial 12 white, "#c…#" in #FFCC00, 16 px lines) from (92, 33) wrapped where the pen would pass
## W − 13; with the level blocks (the skill window and quick slot, not buff icons) a dotted separator at the description block's bottom (114, or 33 + its height + 8 when that is taller
## than 81), then from 10 px below it "[Current Level n]" with that level's line (from 1) and "[Next Level n + 1]"
## with its line (below the max), 5 px apart, at x 13 wrapped the same way. W = max(430, the name's width + 10);
## the height ends 8 px below the last line. The host shows it at once at the cursor + (0, 20), kept on screen.
class_name SkillToolTip
extends Control

const UI_NAME: String = "SkillToolTip"
const FRAME_UI: String = "UIToolTip"
const DOT_UI: String = "Tooltip"
const FRAME: String = "Skill/Frame"
const PIECES: Array[String] = ["nw", "n", "ne", "w", "c", "e", "sw", "s", "se"]
const DOT: String = "Equip/Dot/0"
const DOT_AT := Vector2(10, 15)
const ICON_BACKGROUND: String = "Skill/Frame/iconBackgrnd"
const ICON_BACKGROUND_AT := Vector2(13, 31)
const ICON_AT := Vector2(17, 35)
const ICON_SCALE: float = 2.0
const DOTLINE_W: String = "Skill/Frame/dotline_w"
const DOTLINE_C: String = "Skill/Frame/dotline_c"
const DOTLINE_E: String = "Skill/Frame/dotline_e"
const TITLE: NodePath = ^"Title"
const LINES: NodePath = ^"Lines"
const SEPARATOR: NodePath = ^"Separator"
const TITLE_AT := Vector2(18, 10)
const TITLE_SIZE: int = 14
const TEXT_SIZE: int = 12
const MIN_WIDTH: int = 430
const TITLE_MARGIN: int = 10
const DESCRIPTION_AT := Vector2(92, 33)
const BLOCK_BOTTOM: int = 114
const TALL_DESCRIPTION: int = 81
## lineOffset, levelOffset and textOffset ("Skill/Frame").
const LINE_OFFSET: int = 8
const LEVEL_OFFSET: int = 5
const TEXT_OFFSET: int = 13
const SEPARATOR_HEIGHT: int = 2
const LINE_HEIGHT: int = 16
const BOTTOM_PADDING: int = 8
## StringPool 935 / 937.
const CURRENT_LEVEL: String = "[Current Level %d]"
const NEXT_LEVEL: String = "[Next Level %d]"


## A tooltip for [param skill] at learned level [param level].
## Buff icons pass [param show_levels] false: CW's buff tooltip has only the name, icon and description
## (spec/ui.md rule 54).
static func show_skill(skill: SkillData, level: int, show_levels: bool = true) -> SkillToolTip:
	var tool_tip := UiSceneBuilder.instantiate(UI_NAME) as SkillToolTip
	if tool_tip == null:
		tool_tip = SkillToolTip.new()
		tool_tip.build_extras()
	tool_tip.set_skill(skill, level, show_levels)
	return tool_tip


## Adds the tooltip's fixed nodes, so its scene holds them: the frame's nine pieces, the bullet, the name, the icon
## box and icon, and the groups the lines and the separator go in.
func build_extras() -> void:
	var frame: UiLayoutData = Assets.ui_layout(FRAME_UI)
	var dots: UiLayoutData = Assets.ui_layout(DOT_UI)
	if frame == null:
		return
	for piece: String in PIECES:
		var rect: TextureRect = UiSceneBuilder.make_canvas(frame, "%s/%s" % [FRAME, piece])
		rect.name = piece.to_upper()
		add_child(rect)
	if dots != null:
		var dot: TextureRect = UiSceneBuilder.make_canvas(dots, DOT)
		dot.name = "Dot"
		dot.position = DOT_AT
		add_child(dot)
	var title := UiText.new()
	title.name = String(TITLE)
	title.font = Assets.ui_font(TITLE_SIZE, true)
	title.font_size = TITLE_SIZE
	title.position = TITLE_AT
	title.size = Vector2(MIN_WIDTH, TITLE_SIZE + 4)
	add_child(title)
	var box: TextureRect = UiSceneBuilder.make_canvas(frame, ICON_BACKGROUND)
	box.name = "IconBackground"
	box.position = ICON_BACKGROUND_AT
	add_child(box)
	var icon := TextureRect.new()
	icon.name = "Icon"
	icon.position = ICON_AT
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_SCALE
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(icon)
	for group: NodePath in [LINES, SEPARATOR]:
		var node := Control.new()
		node.name = String(group)
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(node)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Lays the tooltip out for [param skill] at [param level], with the separator and level blocks when
## [param show_levels].
func set_skill(skill: SkillData, level: int, show_levels: bool = true) -> void:
	var title: UiText = get_node(TITLE)
	title.text = skill.skill_name
	var title_width: float = (
		title.font.get_string_size(skill.skill_name, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_SIZE).x
		if title.font != null
		else 0.0
	)
	var width: int = maxi(MIN_WIDTH, int(title_width) + TITLE_MARGIN)
	var icon: TextureRect = get_node(^"Icon")
	icon.texture = skill.icon.texture if skill.icon != null else null
	icon.size = icon.texture.get_size() * ICON_SCALE if icon.texture != null else Vector2.ZERO
	var font: Font = Assets.ui_font(TEXT_SIZE)
	var lines: Node = get_node(LINES)
	for child: Node in lines.get_children():
		child.queue_free()
	var description: Array[Array] = UiRichText.wrap(
		skill.description,
		Color.WHITE,
		font,
		TEXT_SIZE,
		width - TEXT_OFFSET - DESCRIPTION_AT.x,
	)
	_add_lines(lines, description, DESCRIPTION_AT, font)
	var description_height: int = LINE_HEIGHT * description.size()
	var separator_y: int = BLOCK_BOTTOM
	if description_height > TALL_DESCRIPTION:
		separator_y = int(DESCRIPTION_AT.y) + description_height + LINE_OFFSET
	if not show_levels:
		_clear_separator()
		size = Vector2(width, separator_y + BOTTOM_PADDING)
		_lay_frame()
		return
	_lay_separator(width, separator_y)
	var y: float = separator_y + SEPARATOR_HEIGHT + LINE_OFFSET
	var blocks: Array[int] = []
	if level >= 1:
		blocks.append(level)
	if level + 1 <= skill.get_max_level():
		blocks.append(level + 1)
	for index: int in blocks.size():
		var shown: int = blocks[index]
		if index > 0:
			y += LEVEL_OFFSET
		var header: String = (CURRENT_LEVEL if shown == level else NEXT_LEVEL) % shown
		var header_runs: Array[Array] = [[header, Color.WHITE]]
		var block: Array[Array] = [header_runs]
		block.append_array(
			UiRichText.wrap(_get_level_text(skill, shown), Color.WHITE, font, TEXT_SIZE, width - 2 * TEXT_OFFSET)
		)
		_add_lines(lines, block, Vector2(TEXT_OFFSET, y), font)
		y += LINE_HEIGHT * block.size()
	size = Vector2(width, y + BOTTOM_PADDING)
	_lay_frame()


## Level [param level]'s line: the String text its "hs" names, else "h<level>".
static func _get_level_text(skill: SkillData, level: int) -> String:
	var data: Dictionary = skill.levels[level - 1] if level <= skill.levels.size() else { }
	return str(skill.texts.get(str(data.get("hs", "h%d" % level)), ""))


func _add_lines(parent: Node, lines: Array[Array], at: Vector2, font: Font) -> void:
	for index: int in lines.size():
		var line := UiRichText.new()
		line.font = font
		line.font_size = TEXT_SIZE
		line.runs = lines[index]
		line.position = at + Vector2(0, LINE_HEIGHT * index)
		parent.add_child(line)


## Empties the separator group and returns it.
func _clear_separator() -> Node:
	var group: Node = get_node(SEPARATOR)
	for child: Node in group.get_children():
		child.queue_free()
	return group


## The separator at [param y]: "dotline_w" at x −1, n = (W − 12) / 5 "dotline_c" tiles from (W − 5n) / 2 − 1 and
## "dotline_e" at W − 5, each copied raw (so an end piece replaces the tile under it; live x 7–420 at W 430).
func _lay_separator(width: int, y: int) -> void:
	var group: Node = _clear_separator()
	var frame: UiLayoutData = Assets.ui_layout(FRAME_UI)
	if frame == null:
		return
	@warning_ignore("integer_division")
	var tiles: int = (width - 12) / 5
	@warning_ignore("integer_division")
	var tile_from: int = (width - 5 * tiles) / 2 - 1
	for place: Array in [[DOTLINE_W, -1], [DOTLINE_E, width - 5]]:
		var piece: TextureRect = UiSceneBuilder.make_canvas(frame, place[0])
		piece.position = Vector2(place[1], y)
		group.add_child(piece)
	# The pieces are copied raw, so the end pieces replace the tiles they overlap: the tiles are cut to the gap.
	var gap_from: float = -1.0 + (group.get_child(0) as Control).size.x
	var gap_to: float = width - 5.0
	for index: int in tiles:
		var tile: TextureRect = UiSceneBuilder.make_canvas(frame, DOTLINE_C)
		var from: float = maxf(tile_from + 5.0 * index, gap_from)
		var to: float = minf(tile_from + 5.0 * index + tile.size.x, gap_to)
		if to <= from:
			continue
		var region := Rect2(from - (tile_from + 5.0 * index), 0.0, to - from, tile.size.y)
		tile.texture = TextureCut.cut(tile.texture, region)
		tile.position = Vector2(from, y)
		tile.size = region.size
		group.add_child(tile)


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
