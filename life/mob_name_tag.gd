## A mob's name tag with its level badge (decomp/spec/ui-drawing.md "Mobs"; CMob::CreateNameTag 0x141D01CB0): built
## with the HP gauge on the first HP indicator and kept while it lives. The badge is UI/Basic.img/ShowLevel/0's
## "left" ("Lv."), the level's digits and ShowLevel/Bracket/right, pasted at (0, 2); levelW = their widths + 1. The box
## from x levelW to W = levelW + textW + 5, H = 12 + 4, is #000000 at α 160 with its four corners left
## out; the name (Arial 12 white) at (levelW + 2, 2). The tag's left is −(W + levelW) / 2 from the mob's x (the box
## centered, the badge sticking out left), its top 2 px below the feet (both live: a Blue Mushroom). No badge for
## hideLevel mobs, bosses or ids from 9000000.
class_name MobNameTag
extends Node2D

const UI_NAME: String = "Basic"
const BADGE: String = "ShowLevel/0/"
const BRACKET: String = "ShowLevel/Bracket/right"
const FONT_SIZE: int = 12
const BOX_COLOR := Color(0, 0, 0, 160 / 255.0)
const BADGE_TOP: float = 2.0
const TEXT_AT := Vector2(2, 2)
const TOP: float = 2.0
const NO_BADGE_FROM_ID: int = 9000000


## A tag for [param mob_name]; [param level] 0 for no badge.
static func create(mob_name: String, level: int) -> MobNameTag:
	var tag := MobNameTag.new()
	tag.name = "NameTag"
	var font: Font = Assets.ui_font(FONT_SIZE)
	var basic: UiLayoutData = Assets.ui_layout(UI_NAME)
	var level_width: float = 0.0
	if level > 0 and basic != null:
		var pieces: Array[SpriteData] = [basic.get_canvas(BADGE + "left")]
		for digit: String in str(level):
			pieces.append(basic.get_canvas(BADGE + digit))
		pieces.append(basic.get_canvas(BRACKET))
		for piece: SpriteData in pieces:
			if piece == null:
				continue
			var rect := TextureRect.new()
			rect.texture = piece.texture
			rect.size = piece.texture.get_size()
			rect.position = Vector2(level_width, BADGE_TOP)
			rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tag.add_child(rect)
			level_width += piece.texture.get_width()
		level_width += 1.0
	var text_width: float = (
		roundf(font.get_string_size(mob_name, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x) if font != null else 0.0
	)
	# H = the text's height (12: the font size, not the baked font's 15 px line) + 4 (live: 16 px).
	var box := Vector2(level_width + text_width + 5.0, FONT_SIZE + 4.0)
	# The box without its corner pixels: the top and bottom rows a pixel shorter at both ends.
	var box_width: float = box.x - level_width
	for row: Array in [[0.0, 1.0, 1.0], [1.0, box.y - 2.0, 0.0], [box.y - 1.0, 1.0, 1.0]]:
		var fill := ColorRect.new()
		fill.color = BOX_COLOR
		fill.position = Vector2(level_width + float(row[2]), float(row[0]))
		fill.size = Vector2(box_width - 2.0 * float(row[2]), float(row[1]))
		fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag.add_child(fill)
		tag.move_child(fill, 0)
	var text := UiText.new()
	text.font = font
	text.font_size = FONT_SIZE
	text.text = mob_name
	text.position = Vector2(level_width, 0) + TEXT_AT
	text.size = Vector2(text_width, box.y)
	tag.add_child(text)
	tag.position = Vector2(-floorf((box.x + level_width) / 2.0), TOP)
	return tag


## The badge's level for mob [param mob_id] with template [param data] (0: none).
static func get_badge_level(data: MobData, mob_id: int) -> int:
	if (
		data == null or int(data.get_info("hideLevel", 0)) != 0
		or int(data.get_info("boss", 0)) != 0 or mob_id >= NO_BADGE_FROM_ID
	):
		return 0
	return int(data.get_info("level", 0))
