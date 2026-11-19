## The item tooltip (decomp/spec/ui-drawing.md "Item tooltips, equip and non-equip"), drawn from the item:
##
## - equipment (CUIToolTip__SetToolTip_Equip_q): UIToolTip.img's "Item/Frame" (top, a line per row, bottom), 238
##   wide; the bullet and the name (Arial 14 bold, white or #FFAA00 when upgraded, "(+n)"); the flag line; the icon
##   block from y0 (the 82 × 82 icon base, the icon doubled, the REQ LEV / STR / DEX / INT / LUK / FAM rows in the
##   Can / Cannot / Disabled glyphs, the job row); the dotline at y0 + 103; the stat lines from 8 below it, 16 apart
##   (bullet, label in #FFEFCE, value in bold white, and when the item differs from its template " (template +u)"
##   with u in #AFADFF, or "-u" in red); then the description (x 10 to 221);
## - other items (CUIToolTip__SetToolTip_Item_q): "Item/Frame2" 9-slice, 290 wide (wider for a long name); the
##   bullet and the name; the icon base and the icon doubled; the description from x 90.
##
## The host places it at the cursor + (0, 20), kept on screen, and moves it with the mouse.
class_name ItemToolTip
extends NodeCanvasControl

const FRAME_UI: String = "UIToolTip"
const DOT_UI: String = "Tooltip"
const ITEM_UI: String = "Item"
const EQUIP_FRAME: String = "Item/Frame"
const FRAME2: String = "Item/Frame2"
const NINE_PIECES: Array[String] = ["nw", "n", "ne", "w", "c", "e", "sw", "s", "se"]
const ICON_BASE: String = "Item/ItemIcon/base"
const GLYPHS: String = "Item/Equip/%s"
const JOBS: String = "Item/Equip/Job/%s/%d"
const DOT_TITLE: String = "Equip/Dot/0"
const DOT_LINE: String = "Equip/Dot/1"
const SHADOW: String = "canvas:shadow"
## The shadow's place relative to the icon anchor in a slot (slot (3, 26) against the icon's (0, 32)).
const SHADOW_OFFSET := Vector2(3, -6)

const EQUIP_WIDTH: float = 238.0
const LINE_AREA: float = 11.0
const BOTTOM: float = 11.0
const NAME_AT := Vector2(18, 11)
const NAME_DOT_AT := Vector2(10, 16)
const NAME_LINE: float = 15.0
const FLAG_LINE: float = 15.0
const ICON_BLOCK: float = 103.0
const ICON_BASE_X: float = 4.0
const ICON_ANCHOR := Vector2(12, 72)
const ICON_SCALE: float = 2.0
const REQ_X: float = 95.0
const REQ_DIGITS_X: float = 149.0
const REQ_Y: float = 7.0
const REQ_PITCH: float = 12.0
## REQ digits are drawn 1 px apart (live).
const REQ_DIGIT_GAP: float = 1.0
## A non-equip item's REQ LEV row: the label at x 90, the digits at x 140, y 32 (19 more per flag line); the
## description then starts at y 47 instead of 35 (SetToolTip_Item 0x1426C5C40).
const ITEM_REQ_AT := Vector2(90, 32)
const ITEM_REQ_DIGITS_X: float = 140.0
const ITEM_REQ_DESCRIPTION_Y: float = 47.0
## "Cooldown: %d sec" (SP 891) after the description of items with a use cooldown.
const COOLDOWN_LINE: String = "Cooldown: %d sec"
const COOLDOWN_COLOR := UiColors.HIGHLIGHT
## A bought item's end (SP 887; its data's "expire", unix ms; the date format is M) and the ended one (SP 890). It is
## a centered header line under the name and the flags, before the icon block (ui-drawing.md "Expiry line"): white
## for items, 16 px down (the REQ LEV row 20); #FFEFCE for equips.
const USABLE_UNTIL: String = "Usable Until: %s UTC"
const EXPIRY_PITCH: float = 16.0
const EXPIRY_REQ_PITCH: float = 20.0
const EQUIP_EXPIRY := Color8(0xFF, 0xEF, 0xCE)
## A pet's lines (pets.md "The pet tooltip"; SP 957, 943, 941, 942, 944-947).
const PET_NAME_LINE: String = "%s (%s)"
const PET_ORANGE := Color8(0xFF, 0x8A, 0x18)
const PET_FOREVER: String = "This miraculous pet will never expire!"
const PET_DRIED: String = "The water of life has dried up."
const PET_DRIES: String = "Water of Life Dries Up: %s UTC"
const PET_COMMANDS: String = "[Usable Commands]"
const PET_COMMAND_LEVEL: String = "Lv. %d+:"
const PET_TIP: String = (
	"Tip: You can control what your pet says once it reaches Lv. 15. Other players cannot see " + "what your pet says."
)
const PET_EXAMPLE: String = "Ex) /Pet [what to say]"
## The pet's skill lines (pets.md "The pet tooltip" 5; SP 2511, 2510, 2519, 2520).
const PET_SKILL_LINE: String = "#Skill: Meso Magnet%s#"
const PET_SKILL_LEARNED: String = "%s (Learned)"
const PET_SKILL_UNREGISTERED: String = "%s This is an unregistered pet."
## The learned lines wrap at their own width, wider than the description's (pets.md "The pet tooltip" 5b).
const PET_SKILL_WIDTH: float = 270.0
const JOB_ROW: float = 74.0
const JOB_X: float = 12.0
const JOB_COUNT: int = 5
const STATS_GAP: float = 8.0
const LINE_PITCH: float = 16.0
const LINE_DOT_AT := Vector2(11, 6)
const LINE_X: float = 17.0
const DESCRIPTION_X: float = 10.0
const DESCRIPTION_RIGHT: float = 221.0

const ITEM_MIN_WIDTH: float = 290.0
const ITEM_NAME_ROOM: float = 270.0
const ITEM_NAME_AT := Vector2(18, 10)
const ITEM_DOT_AT := Vector2(10, 15)
const ITEM_ICON_BASE := Vector2(3, 25)
const ITEM_ICON_ANCHOR := Vector2(11, 97)
const ITEM_DESCRIPTION := Vector2(90, 35)
const ITEM_DESCRIPTION_MARGIN: float = 30.0
const ITEM_HEIGHT: float = 116.0
## A pet's centered title rows (pets.md "The pet tooltip" 2-3; audit P56-13): Untradable (when not tradable) from
## y 31, then the life line, 16 px apart; the icon block and the description move down below them.
const PET_ROWS_TOP: float = 31.0
const PET_ROW_PITCH: float = 16.0
## A non-equip item's flag line (ui-drawing.md "Non-equip item tooltip"): every flag on one line, comma-separated
## (live), centered at y 31 in #FF8A18; it pushes the icon block, the REQ LEV row and the description down by 19.
const FLAG_ROW_PITCH: float = 19.0
const ITEM_DESCRIPTION_ROOM: float = 75.0

## Tooltips show at the cursor + this.
const CURSOR_OFFSET := Vector2(0, 20)
const WHITE := Color.WHITE
const UPGRADED := Color8(0xFF, 0xAA, 0x00)
const FLAG := Color8(0xFF, 0xAA, 0x00)
const LABEL := Color8(0xFF, 0xEF, 0xCE)
const PLUS := Color8(0xAF, 0xAD, 0xFF)
## The minus part's color (live reads #FF4F4F-ish; the font table says #FF0066, M).
const MINUS := Color8(0xFF, 0x4F, 0x4F)

## Equipment categories by family ("Type:", SP 791-805 for weapons, 813-850 for armor; "Shield" 823 is M; the
## cash weapons have none; pet equipment shows "Pet Equipment", live 2026-10-24_12-53-18).
const CATEGORIES: Dictionary[int, String] = {
	100: "Hat",
	101: "Face Accessory",
	102: "Eye Accessory",
	103: "Earrings",
	104: "Top",
	105: "Outfit",
	106: "Bottom",
	107: "Shoes",
	108: "Gloves",
	109: "Shield",
	110: "Cape",
	111: "Ring",
	112: "Pendant",
	130: "One-handed Sword",
	131: "One-handed Axe",
	132: "One-handed Blunt Weapon",
	133: "Dagger",
	137: "Wand",
	138: "Staff",
	140: "Two-handed Sword",
	141: "Two-handed Axe",
	142: "Two-handed Blunt Weapon",
	143: "Spear",
	144: "Polearm",
	145: "Bow",
	146: "Crossbow",
	147: "Claw",
	180: "Pet Equipment",
}
## Attack speed words by "attackSpeed" (SP 873-882).
const SPEEDS: Array[String] = [
	"Super Fast",
	"Super Fast",
	"Very Fast",
	"Very Fast",
	"Fast",
	"Fast",
	"Average",
	"Slow",
	"Slow",
	"Very Slow",
	"Super Slow",
	"Super Slow",
	"Super Slow",
]
## Stat lines in order: [stat key, label].
const STAT_LINES: Array[Array] = [
	["incSTR", "STR"],
	["incDEX", "DEX"],
	["incINT", "INT"],
	["incLUK", "LUK"],
	["incMHP", "MaxHP"],
	["incMMP", "MaxMP"],
	["incWAT", "Weapon Attack"],
	["incPAD", "Attack Power"],
	["incMAD", "Magic Attack"],
	["incPDD", "Weapon Def."],
	["incMDD", "Magic Def."],
	["incACC", "Accuracy"],
	["incEVA", "Evasion"],
	["incCRT", "Critical Rate"],
	["incCRD", "Critical Damage"],
	["incSpeed", "Speed"],
	["incJump", "Jump"],
]
## Flag lines by info key (SP 954, 955, 957, 962, 3253; joined with ", "; the trade-once variants aren't mapped).
const FLAGS: Array[Array] = [
	["only", "One-of-a-kind Item"],
	["quest", "Quest Item"],
	["tradeBlock", "Untradable"],
	["onlyEquip", "Unique Equipped Item"],
	["accountSharable", "Account-bound. Transferable within world."],
]
const UNTRADABLE: String = "Untradable"
## A Cash Shop sale entry's tooltip (its data's [constant SALE_KEY]; login-and-channels.md 7 "Hover"): the trade line
## after the description, SP 3235 for cashTradeBlock items and the permits, else SP 3233; a pet shows its magic
## duration (SP 939) instead of its life.
const SALE_KEY: String = "cash_shop_sale"
const SALE_TRADABLE: String = "#Tradable once before it is used if purchased with NX.#"
const SALE_UNTRADABLE: String = "#Untradable even if purchased with NX.#"
const SALE_UNTRADABLE_RANGES: Array[Vector2i] = [
	Vector2i(5030000, 5030011),
	Vector2i(5140000, 5140004),
	Vector2i(5230000, 5230000),
	Vector2i(5230003, 5230003),
]
const PET_DURATION: String = "Magic Duration: %d days"
## A limited sale entry's lines: the data's [constant SALE_LIMIT_KEY] is the count left and
## [constant SALE_LIMIT_KIND_KEY] its [enum CashShopRules.LimitKind] (the account's when missing).
const SALE_LIMIT_KEY: String = "cash_shop_limit_left"
const SALE_LIMIT_KIND_KEY: String = "cash_shop_limit_kind"
## An NPC shop row's citizenship need ([town, grade]; ui-drawing.md "Shop item tooltip footer"): under the description a
## 1 px white line (6 px in from each side, 8 px above the old bottom), then SP 6110 in #FDF514, centered between 5 and
## W − 5 (equipment 6 and W − 6), from 10 px under the line, 16 px a line, 10 px of room below.
const CITIZEN_KEY: String = "shop_citizenship"
const CITIZEN_LINE: String = "This item requires a %s Citizenship Grade of %s or higher."
const CITIZEN_COLOR := Color8(0xFD, 0xF5, 0x14)
const FOOTER_RISE: float = 8.0
const FOOTER_TEXT_GAP: float = 10.0
const FOOTER_BOTTOM: float = 10.0
## Keys a tooltip's data carries for the box alone, not rolled stats: with only these, equipment shows its template's.
const TIP_ONLY_KEYS: Array[String] = [SALE_KEY, SALE_LIMIT_KEY, SALE_LIMIT_KIND_KEY, CITIZEN_KEY]
## [header, count line] per limit kind: SP 3244 / 4090, SP 3245 / 4089, SP 3246 / 4088.
const SALE_LIMIT_LINES: Dictionary[CashShopRules.LimitKind, Array] = {
	CashShopRules.LimitKind.ACCOUNT: ["<Purchase Limit per Nexon ID>", "Remaining within the account: %d"],
	CashShopRules.LimitKind.WORLD: ["<Purchase Limit per World>", "Remaining within the world: %d"],
	CashShopRules.LimitKind.CHARACTER: ["<Character Limited Sale>", "Remaining: %d"],
}
## The description's highlight (FontType 11).
const ITEM_HIGHLIGHT := UiColors.HIGHLIGHT
## The dye line's color (tooltip font 44, Arial 12 #CCFF00; wrapped like the description, the space kept at a break:
## live 12312.png) and the dye preview's band below its avatar (ui-drawing.md "Icon badges, the dye line and the dye
## preview").
const DYE_COLOR := Color8(0xCC, 0xFF, 0x00)
const PREVIEW_MARGIN: float = 8.0
## Live 12312.png: the dye line starts at x 13 and the mannequin's feet sit 4 px into the band's margin.
const DYE_X: float = 13.0
const PREVIEW_DROP: float = 4.0
## SP 6260: a crate item not yet worn (items.md 10).
const EXCHANGE_NOTE: String = (
	"#cThis item cannot be traded once it has been equipped.#\\n#c If this item is "
	+ "equipped, it cannot be exchanged for an Aurora Stamp.#"
)
const REQUIREMENTS: Array[Array] = [
	["reqLEV", "reqLevel"],
	["reqSTR", "reqSTR"],
	["reqDEX", "reqDEX"],
	["reqINT", "reqINT"],
	["reqLUK", "reqLUK"],
	["reqPOP", "reqPOP"],
]

var item: ItemData
## The equip instance's stats (its "inc" values, "tuc", "upgrades"); empty for the template.
var instance: Dictionary = { }
var stats: CharacterStats

var _title_font: Font
var _font: Font
var _bold: Font
var _small: Font
var _frame: UiLayoutData
var _dots: UiLayoutData
## The equipment layout worked out by [method lay_out].
var _name_lines: Array[String] = []
## A pet's centered title rows: [text, color] each (empty for other items).
var _pet_rows: Array[Array] = []
## A non-equip item's flag lines (not a pet's: its rows above take them).
var _flag_rows: Array[String] = []
var _flags: String = ""
## The expiry header line ("" without one).
var _until: String = ""
## The citizenship footer's wrapped lines and its line's y.
var _footer: Array[Array] = []
var _footer_top: float = 0.0
var _lines: Array[Array] = []
var _description: Array[Array] = []
## The dye line (SP 6177, after a blank line) and its preview's band height (0 for none).
var _dye_lines: Array[Array] = []
var _preview_height: float = 0.0


func _init() -> void:
	super()
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## A tooltip for [param item_data] (with [param equip_stats] for an equip instance) as [param character] sees it.
static func show_item(
	item_data: ItemData,
	equip_stats: Dictionary = { },
	character: CharacterStats = null,
) -> ItemToolTip:
	var tool_tip := ItemToolTip.new()
	tool_tip.item = item_data
	tool_tip.instance = equip_stats
	tool_tip.stats = character
	tool_tip.lay_out()
	return tool_tip


## Shows tooltips for the hovered item: [param entry] ([item id, count] or [item id, 1, stats]) and, for
## [param compare], the worn item in its body slot to the right (the inventory's comparison). [param tips] holds the
## shown ones; they are rebuilt when [param key] changes and placed at the cursor + (0, 20), the pair clamped to
## [param layer] as one block. An empty [param entry] hides them. Returns the key now shown.
## [param offset] places a single tooltip from the cursor, [param pair_offset] a compare pair (the shop's pair sits
## at the raw cursor: ui-drawing.md "Shop behavior"; Phase 3 audit SHP-05, VER-01).
static func update_hover(
	layer: Control,
	tips: Array[ItemToolTip],
	shown_key: String,
	key: String,
	entry: Array,
	inventory: Dictionary,
	character: CharacterStats,
	compare: bool,
	offset: Vector2 = CURSOR_OFFSET,
	pair_offset: Vector2 = CURSOR_OFFSET,
) -> String:
	if key != shown_key:
		for tip: ItemToolTip in tips:
			tip.queue_free()
		tips.clear()
		var item_data: ItemData = Assets.item(int(entry[0])) if not entry.is_empty() else null
		if item_data != null and layer != null:
			tips.append(show_item(item_data, entry[2] if entry.size() > 2 else { }, character))
			if compare and EquipSlots.get_slot(item_data.id) != 0:
				var worn: Array = inventory.get(ItemData.Tab.EQUIP, { }).get(EquipSlots.get_position(item_data.id), [])
				var worn_data: ItemData = Assets.item(int(worn[0])) if not worn.is_empty() else null
				if worn_data != null:
					tips.append(show_item(worn_data, worn[2] if worn.size() > 2 else { }, character))
			for tip: ItemToolTip in tips:
				layer.add_child(tip)
	if tips.is_empty():
		return key
	var width: float = 0.0
	var height: float = 0.0
	for tip: ItemToolTip in tips:
		width += tip.size.x
		height = maxf(height, tip.size.y)
	# A compare pair sits at the cursor + (0, 20) too (ui-drawing.md 6); the shop's at the raw cursor.
	var at: Vector2 = layer.get_local_mouse_position() + (offset if tips.size() == 1 else pair_offset)
	at.x = maxf(minf(at.x, layer.size.x - width), 0.0)
	at.y = maxf(minf(at.y, layer.size.y - height), 0.0)
	for tip: ItemToolTip in tips:
		tip.position = at.floor()
		at.x += tip.size.x
	return key


## Adds UIToolTip.img's "Item/Frame2" 9-slice over [param rect] to [param holder]: corners as they are, edges
## and center stretched between them.
static func add_frame2(holder: Control, frame: UiLayoutData, rect: Rect2) -> void:
	var corner_sprite: SpriteData = frame.get_canvas(FRAME2 + "/nw")
	if corner_sprite == null:
		return
	var corner: Vector2 = corner_sprite.texture.get_size()
	# A box smaller than two corners (the 21-px name box) shares its size between them, each cut to its outer part,
	# so the translucent fill is drawn once (live: one layer of α 181; overlapping corners doubled it).
	var top: float = minf(corner.y, ceilf(rect.size.y / 2.0))
	var bottom: float = minf(corner.y, rect.size.y - top)
	var left: float = minf(corner.x, ceilf(rect.size.x / 2.0))
	var right: float = minf(corner.x, rect.size.x - left)
	var columns: Array[float] = [0.0, left, rect.size.x - right]
	var rows: Array[float] = [0.0, top, rect.size.y - bottom]
	var widths: Array[float] = [left, rect.size.x - left - right, right]
	var heights: Array[float] = [top, rect.size.y - top - bottom, bottom]
	for index: int in NINE_PIECES.size():
		var piece: SpriteData = frame.get_canvas("%s/%s" % [FRAME2, NINE_PIECES[index]])
		@warning_ignore("integer_division")
		var row: int = index / 3
		var column: int = index % 3
		if piece == null or widths[column] <= 0.0 or heights[row] <= 0.0:
			continue
		var area := Rect2(rect.position + Vector2(columns[column], rows[row]), Vector2(widths[column], heights[row]))
		var piece_size: Vector2 = piece.texture.get_size()
		# A cut corner shows its outer part: the top rows of a top piece, the bottom rows of a bottom one.
		var cut_x: bool = column != 1 and widths[column] < piece_size.x
		var cut_y: bool = row != 1 and heights[row] < piece_size.y
		if not cut_x and not cut_y:
			UiNodeCanvas.stretched(holder, piece.texture, area)
			continue
		var source := Rect2(Vector2.ZERO, piece_size)
		if cut_x:
			source.size.x = widths[column]
			source.position.x = piece_size.x - widths[column] if column == 2 else 0.0
		if cut_y:
			source.size.y = heights[row]
			source.position.y = piece_size.y - heights[row] if row == 2 else 0.0
		UiNodeCanvas.region(holder, piece.texture, area, source)


func _is_equip() -> bool:
	return EquipSlots.get_slot(item.id) != 0


func lay_out() -> void:
	_title_font = Assets.ui_font(14, true)
	_font = Assets.ui_font(12)
	# The stat values are antialiased in grayscale live (EQ-11).
	_bold = Assets.ui_font(12, true, "arial", true)
	_small = Assets.ui_font(11)
	_frame = Assets.ui_layout(FRAME_UI)
	_dots = Assets.ui_layout(DOT_UI)
	var name_text: String = item.item_name
	# Gender-locked equipment (id / 1000 % 10: 0 or 5 male, 1 or 6 female) gets "%s (M)" / "%s (F)" (SP 1616, 1353,
	# 1354), before the upgrade suffix.
	if _is_equip():
		@warning_ignore("integer_division")
		var gender_digit: int = item.id / 1000 % 10
		if gender_digit in [0, 5]:
			name_text = "%s (M)" % name_text
		elif gender_digit in [1, 6]:
			name_text = "%s (F)" % name_text
	var upgrades: int = int(instance.get(EquipSlots.UPGRADES, 0))
	if upgrades > 0:
		name_text = "%s (+%d)" % [name_text, upgrades]
	if not _is_equip():
		_lay_out_item(name_text)
		return
	_name_lines = [name_text]
	if _title_font.get_string_size(name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 20.0 > EQUIP_WIDTH:
		@warning_ignore("integer_division")
		var middle: int = name_text.find(" ", name_text.length() / 2)
		if middle > 0:
			_name_lines = [name_text.substr(0, middle), name_text.substr(middle + 1)]
	var flags: Array[String] = []
	for flag: Array in FLAGS:
		if int(item.info.get(flag[0], 0)) != 0:
			flags.append(flag[1])
	# Cash equipment can't be traded either (live: the Red Ribbon shows "Untradable" without tradeBlock); a crate item
	# not yet worn can, and shows SP 6260 instead (its flag text isn't pinned: none, M).
	var exchangeable: bool = bool(instance.get(Crates.EXCHANGEABLE_KEY, false))
	if exchangeable:
		pass
	elif int(item.info.get("cash", 0)) != 0 and not flags.has(UNTRADABLE):
		flags.append(UNTRADABLE)
	_flags = ", ".join(flags)
	_until = get_usable_until(instance)
	_lines.clear()
	var family: int = EquipSlots.get_family(item.id)
	if CATEGORIES.has(family):
		_lines.append([["Type: ", LABEL, _font], [CATEGORIES[family], WHITE, _bold]])
	if EquipSlots.is_weapon(item.id) and item.info.has("attackSpeed"):
		var speed: int = clampi(int(item.info["attackSpeed"]), 0, SPEEDS.size() - 1)
		_lines.append([["Attack Speed: ", LABEL, _font], [SPEEDS[speed], WHITE, _bold]])
	for line: Array in STAT_LINES:
		var template: int = int(item.info.get(line[0], 0))
		# An instance stores only the stats that rolled above 0: a missing one is 0, not the template's.
		var total: int = int(instance.get(line[0], 0)) if _has_rolls() else template
		if total <= 0:
			continue
		var runs: Array = [["%s: " % line[1], LABEL, _font], ["+%d" % total, WHITE, _bold]]
		var own: int = total - template
		if own != 0:
			runs.append([" (%d" % template, LABEL, _font])
			runs.append([" %+d" % own, PLUS if own > 0 else MINUS, _small if own > 0 else _font])
			runs.append([")", LABEL, _font])
		_lines.append(runs)
	# Shown only when the template has upgrade slots (tuc ≠ 0; ui-drawing.md).
	if int(item.info.get(EquipSlots.UPGRADE_SLOTS, 0)) != 0 and int(item.info.get("exceptUpgrade", 0)) == 0:
		var left: int = int(instance.get(EquipSlots.UPGRADE_SLOTS, item.info[EquipSlots.UPGRADE_SLOTS]))
		_lines.append([["Remaining Enhancements: ", LABEL, _font], [str(left), WHITE, _bold]])
	_description.clear()
	if not item.description.is_empty():
		_description = _wrap_item(item.description, WHITE, _font, 12, DESCRIPTION_RIGHT - DESCRIPTION_X)
	# SP 6260 for an item still exchangeable for Aurora Stamps (items.md 10; its place after the description is M).
	if exchangeable:
		_description.append_array(_wrap_item(EXCHANGE_NOTE, WHITE, _font, 12, DESCRIPTION_RIGHT - DESCRIPTION_X))
	if instance.get(SALE_KEY, false):
		_description.append_array(
			_wrap_item(_get_sale_trade_line(), WHITE, _font, 12, DESCRIPTION_RIGHT - DESCRIPTION_X)
		)
	_add_shadow(Vector2(ICON_ANCHOR.x, _get_icon_top() + ICON_ANCHOR.y))
	_lay_out_dye()
	var height: float = (
		_get_icon_top() + ICON_BLOCK + STATS_GAP + LINE_PITCH * _lines.size()
		+ LINE_PITCH * _dye_lines.size() + _preview_height + LINE_PITCH * _description.size() + BOTTOM
	)
	size = Vector2(EQUIP_WIDTH, height)
	_lay_out_footer()
	queue_repaint()


## Whether [member instance] holds a real item's values (not only [constant TIP_ONLY_KEYS]).
func _has_rolls() -> bool:
	return instance.keys().any(
		func(key: Variant) -> bool:
			return str(key) not in TIP_ONLY_KEYS,
	)


## Lays out the citizenship footer ([constant CITIZEN_KEY]) under the box as laid out so far, growing it.
func _lay_out_footer() -> void:
	_footer.clear()
	var need: Array = instance.get(CITIZEN_KEY, [])
	if need.size() < 2 or int(need[0]) == 0 or int(need[1]) == 0:
		return
	var margin: float = 6.0 if _is_equip() else 5.0
	var text: String = CITIZEN_LINE % [
		Citizenship.TOWN_NAMES.get(int(need[0]), ""),
		Citizenship.get_grade_name(int(need[1])),
	]
	_footer = _wrap_item(text, CITIZEN_COLOR, _font, 12, size.x - 2 * margin)
	_footer_top = size.y - FOOTER_RISE
	size.y = _footer_top + FOOTER_TEXT_GAP + LINE_PITCH * _footer.size() + FOOTER_BOTTOM


func _add_footer() -> void:
	if _footer.is_empty():
		return
	UiNodeCanvas.rect(_canvas, Rect2(6, _footer_top, size.x - 12, 1), Color.WHITE)
	var y: float = _footer_top + FOOTER_TEXT_GAP
	for runs: Array in _footer:
		var width: float = 0.0
		for run: Array in runs:
			width += _font.get_string_size(run[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		var x: float = floorf((size.x - width) / 2.0)
		for run: Array in runs:
			_add_text(run[0], Vector2(x, y), _font, 12, run[1])
			x += _font.get_string_size(run[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		y += LINE_PITCH


## The shadow under the doubled icon (every item's), smoothed (CItemInfo::DrawItemIcon draws it filtered): Item.img's
## shadow doubled at the icon anchor [param anchor] + 2 × (3, −6), its place under a 32 × 32 icon.
func _add_shadow(anchor: Vector2) -> void:
	var item_layout: UiLayoutData = Assets.ui_layout(ITEM_UI)
	var shadow: SpriteData = item_layout.get_canvas(SHADOW) if item_layout != null else null
	if shadow == null:
		return
	var rect := TextureRect.new()
	rect.texture = shadow.texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.position = anchor + SHADOW_OFFSET * ICON_SCALE
	rect.size = shadow.texture.get_size() * ICON_SCALE
	add_child(rect)
	# The icon over it (a child too, so it draws after the shadow).
	var icon: SpriteAnimationData = item.icon_raw if item.icon_raw != null else item.icon
	if icon == null or icon.frames.is_empty():
		return
	var frame: SpriteData = icon.frames[0]
	var icon_rect := TextureRect.new()
	icon_rect.texture = frame.texture
	icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_rect.stretch_mode = TextureRect.STRETCH_SCALE
	icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_rect.position = anchor - Vector2(frame.origin) * ICON_SCALE
	icon_rect.size = frame.texture.get_size() * ICON_SCALE
	add_child(icon_rect)
	# A dyed item's prism label at the doubled icon's bottom-left, doubled with it (ui-drawing.md "Icon badges"; M).
	var prism_layout: UiLayoutData = Assets.ui_layout(ItemSlot.PRISM_UI)
	var prism: SpriteData = (
		prism_layout.get_canvas(ItemSlot.PRISM_BADGE)
		if (prism_layout != null and not Dye.of(instance).is_empty())
		else null
	)
	if prism != null:
		var prism_rect := TextureRect.new()
		prism_rect.texture = prism.texture
		prism_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		prism_rect.stretch_mode = TextureRect.STRETCH_SCALE
		prism_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		prism_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		prism_rect.position = anchor - Vector2(prism.origin) * ICON_SCALE
		prism_rect.size = prism.texture.get_size() * ICON_SCALE
		add_child(prism_rect)
	# The Aurora badge at the doubled icon's bottom-right, doubled with it (ui-drawing.md "Icon badges"; M scale).
	var aurora: bool = ItemSlot.has_aurora_badge(item.id, instance)
	var badge: SpriteData = item_layout.get_canvas(ItemSlot.AURORA_BADGE) if aurora else null
	if badge != null:
		var badge_rect := TextureRect.new()
		badge_rect.texture = badge.texture
		badge_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		badge_rect.stretch_mode = TextureRect.STRETCH_SCALE
		badge_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		badge_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge_rect.position = anchor + (Vector2(ItemSlot.SLOT_SIZE.x, 0) - Vector2(badge.origin)) * ICON_SCALE
		badge_rect.size = badge.texture.get_size() * ICON_SCALE
		add_child(badge_rect)


## A dyed item's dye line and its preview: a mannequin (the bare body and head: no face or hair, live 12312.png;
## the spec reads face 20000) wearing only this item with its dye, standing in a band as tall as it + 8, centered.
func _lay_out_dye() -> void:
	_dye_lines.clear()
	_preview_height = 0.0
	var dye: Dictionary = Dye.of(instance)
	if dye.is_empty():
		return
	_dye_lines.append([])
	_dye_lines.append_array(
		UiRichText.wrap(Dye.describe(dye), DYE_COLOR, _font, 12, DESCRIPTION_RIGHT - DESCRIPTION_X, false, true)
	)
	var mannequin := Avatar.new()
	mannequin.name = "DyePreview"
	mannequin.wear(
		[["", AvatarLook.BODY_ID], ["", AvatarLook.HEAD_ID], [EquipSlots.get_category(item.id), item.id, dye]]
	)
	mannequin.show_action(mannequin.stand_action, true)
	add_child(mannequin)
	var drawn: float = float(mannequin.get_height())
	_preview_height = drawn + PREVIEW_MARGIN
	var band_top: float = _get_icon_top() + ICON_BLOCK + STATS_GAP + LINE_PITCH * (_lines.size() + _dye_lines.size())
	mannequin.position = Vector2(floorf(EQUIP_WIDTH / 2.0), band_top + drawn + PREVIEW_DROP)


## Where the icon block starts: under the name and the flag line.
func _get_icon_top() -> float:
	return (
		LINE_AREA + NAME_LINE * _name_lines.size() + (FLAG_LINE if not _flags.is_empty() else 0.0)
		+ (FLAG_LINE if not _until.is_empty() else 0.0)
	)


func _lay_out_item(name_text: String) -> void:
	var pet: PetData = Assets.pet(item.id) if Pets.is_pet(item.id) else null
	# A renamed pet: "PetName (ItemName)".
	var pet_name: String = str(instance.get("name", "")) if pet != null else ""
	if pet != null and not pet_name.is_empty() and pet_name != item.item_name:
		name_text = PET_NAME_LINE % [pet_name, item.item_name]
	_name_lines = [name_text]
	var name_width: float = _title_font.get_string_size(name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	var width: float = ITEM_MIN_WIDTH + maxf(0.0, name_width - ITEM_NAME_ROOM)
	_description.clear()
	var text: String = BeautyAlbum.fill_film_text(item.id, item.description)
	var wrap_width: float = width - ITEM_DESCRIPTION_MARGIN - ITEM_DESCRIPTION.x
	var dead: bool = pet != null and not instance.is_empty() and Pets.is_dead(instance)
	_until = get_usable_until(instance) if pet == null else ""
	_pet_rows.clear()
	_flag_rows.clear()
	if pet == null:
		# The flags share one line, comma-separated, as an equip's do (live).
		var flags: Array[String] = []
		for flag: Array in FLAGS:
			if int(item.info.get(flag[0], 0)) != 0:
				flags.append(flag[1])
		if not flags.is_empty():
			_flag_rows.append(", ".join(flags))
	if pet != null:
		if _is_untradable():
			_pet_rows.append([UNTRADABLE, PET_ORANGE])
		var life: String = (
			PET_DURATION % int(item.info.get("life", 0))
			if instance.get(SALE_KEY, false)
			else _get_pet_life(dead)
		)
		_pet_rows.append([life, WHITE])
		if dead and not pet.description_dead.is_empty():
			text = pet.description_dead
		# The "Skill:" line follows the description on a line of its own (a WZ-style literal backslash-n).
		text += "\\n" + get_pet_skill_line(pet)
	if not text.is_empty():
		_description.append_array(_wrap_item(text, WHITE, _font, 12, wrap_width))
	if pet != null:
		# The learned lines show on the inventory hover, not on a Cash Shop listing (pets.md "The pet tooltip" 5b).
		if not instance.get(SALE_KEY, false) and instance.has("skill"):
			for line: String in get_pet_learned_lines(pet, int(instance["skill"])):
				_description.append_array(_wrap_item(line, PET_ORANGE, _font, 12, PET_SKILL_WIDTH))
		for line: String in get_pet_command_lines(pet):
			_description.append_array(_wrap_item(line, WHITE, _font, 12, wrap_width))
		_description.append_array(_wrap_item(PET_EXAMPLE, PET_ORANGE, _font, 12, wrap_width))
	if instance.get(SALE_KEY, false):
		_description.append_array(_wrap_item(_get_sale_trade_line(), WHITE, _font, 12, wrap_width))
		if instance.has(SALE_LIMIT_KEY):
			var kind := (
				int(instance.get(SALE_LIMIT_KIND_KEY, CashShopRules.LimitKind.ACCOUNT)) as CashShopRules.LimitKind
			)
			var lines: Array = SALE_LIMIT_LINES.get(kind, SALE_LIMIT_LINES[CashShopRules.LimitKind.ACCOUNT])
			_description.append_array(_wrap_item(str(lines[0]), WHITE, _font, 12, wrap_width))
			_description.append_array(
				_wrap_item(str(lines[1]) % int(instance[SALE_LIMIT_KEY]), WHITE, _font, 12, wrap_width)
			)
	var cooldown: int = int(item.info.get("useCooldown", 0))
	if cooldown > 0:
		# Its own line, in orange (live screenshot 2026-10-22: #FF9900).
		_description.append_array(_wrap_item(COOLDOWN_LINE % cooldown, COOLDOWN_COLOR, _font, 12, wrap_width))
	var description_height: float = LINE_PITCH * _description.size()
	# With the REQ LEV row the description starts lower, so it has that much less room (assumed).
	var room: float = ITEM_DESCRIPTION_ROOM
	if int(item.info.get("reqLevel", 0)) > 0:
		room -= ITEM_REQ_DESCRIPTION_Y - ITEM_DESCRIPTION.y
	size = Vector2(width, ITEM_HEIGHT + _get_pet_shift() + maxf(0.0, description_height - room))
	# Every item's doubled icon has the smoothed shadow under it, not only equipment's (live 2026-10-22: Elixir,
	# Subi Throwing Stars).
	_add_shadow(ITEM_ICON_ANCHOR + Vector2(0, _get_pet_shift()))
	_lay_out_footer()
	queue_repaint()


## The "Usable Until" line of an item whose [param data] carries an "expire" (empty without one).
static func get_usable_until(data: Dictionary) -> String:
	var expire: int = int(data.get(CashShopRules.EXPIRE_KEY, 0))
	if expire <= 0:
		return ""
	return USABLE_UNTIL % TextFormat.date_time(expire)


## [method UiRichText.wrap] with the item tooltip's highlight (FontType 11, #FF9900; ui-drawing.md "Tooltip
## rich-text # rules").
static func _wrap_item(text: String, color: Color, text_font: Font, text_size: int, width: float) -> Array[Array]:
	return UiRichText.wrap(text, color, text_font, text_size, width, false, false, ITEM_HIGHLIGHT)


## The Cash Shop sale entry's trade line (SP 3233 / 3235).
func _get_sale_trade_line() -> String:
	var blocked: bool = int(item.info.get("cashTradeBlock", 0)) != 0
	for span: Vector2i in SALE_UNTRADABLE_RANGES:
		blocked = blocked or (item.id >= span.x and item.id <= span.y)
	return SALE_UNTRADABLE if blocked else SALE_TRADABLE


## The pet's life line: never expires (no date), dried up, or the date it dries up (UTC; the date format is assumed).
func _get_pet_life(dead: bool) -> String:
	var expire: int = int(instance.get("expire", 0))
	if instance.is_empty() or expire == 0:
		return PET_FOREVER
	if dead:
		return PET_DRIED
	return PET_DRIES % TextFormat.date_time(expire)


## The pet's "Skill:" line (pets.md "The pet tooltip" 5a), always shown: Meso Magnet, then the template's default
## skills in bit order, as one highlighted line.
static func get_pet_skill_line(pet: PetData) -> String:
	var defaults: int = Pets.get_template_skills(pet)
	var names: String = ""
	for flag: int in Pets.SKILL_NAMES:
		if defaults & flag != 0:
			names += ", " + Pets.SKILL_NAMES[flag]
	return PET_SKILL_LINE % names


## The pet's learned / unregistered lines (pets.md "The pet tooltip" 5b) for its own [param skill] flags, in the
## fixed order: a skill the pet has and its template doesn't is "(Learned)", one its template has and it lacks is
## "This is an unregistered pet.".
static func get_pet_learned_lines(pet: PetData, skill: int) -> Array[String]:
	var defaults: int = Pets.get_template_skills(pet)
	var lines: Array[String] = []
	for flag: int in Pets.SKILL_LINE_ORDER:
		var named: String = Pets.SKILL_NAMES.get(flag, "")
		if skill & flag != 0 and defaults & flag == 0:
			lines.append(PET_SKILL_LEARNED % named)
		elif defaults & flag != 0 and skill & flag == 0:
			lines.append(PET_SKILL_UNREGISTERED % named)
	return lines


## The pet's command list (pets.md "The pet tooltip" 7): "[Usable Commands]", one "Lv. n+: word, word" line per level
## group (each word once, at the lowest l0 of the entries with it, words in byte order), then the /pet tip; nothing
## for a pet without commands.
static func get_pet_command_lines(pet: PetData) -> Array[String]:
	var first_level: Dictionary[String, int] = { }
	for entry: Dictionary in pet.interactions:
		for word: String in entry.get("words", PackedStringArray()):
			var level: int = int(entry.get("l0", 0))
			if not first_level.has(word) or level < first_level[word]:
				first_level[word] = level
	var lines: Array[String] = []
	if first_level.is_empty():
		return lines
	var levels: Array = first_level.values()
	levels.sort()
	lines.append(PET_COMMANDS)
	var done: Array[int] = []
	for level: int in levels:
		if level in done:
			continue
		done.append(level)
		var words: Array = first_level.keys().filter(
			func(word: String) -> bool:
				return first_level[word] == level,
		)
		words.sort()
		var line: String = PET_COMMAND_LEVEL % level
		for word: String in words:
			line += " %s," % word
		lines.append(line.left(-1))
	lines.append(PET_TIP)
	return lines


## The look as nodes on the internal canvas (made again after a change).
func _repaint() -> void:
	UiNodeCanvas.clear(_canvas)
	if item == null or _frame == null:
		return
	if _is_equip():
		_add_equip()
	else:
		_add_item()
	_add_footer()


func _add_equip() -> void:
	var top: SpriteData = _frame.get_canvas(EQUIP_FRAME + "/top")
	var line: SpriteData = _frame.get_canvas(EQUIP_FRAME + "/line")
	var bottom: SpriteData = _frame.get_canvas(EQUIP_FRAME + "/bottom")
	if line != null:
		UiNodeCanvas.stretched(_canvas, line.texture, Rect2(0, LINE_AREA, EQUIP_WIDTH, size.y - LINE_AREA - BOTTOM))
	if top != null:
		UiNodeCanvas.texture(_canvas, top.texture, Vector2.ZERO)
	if bottom != null:
		UiNodeCanvas.texture(_canvas, bottom.texture, Vector2(0, size.y - BOTTOM))
	var upgraded: bool = int(instance.get(EquipSlots.UPGRADES, 0)) > 0
	var name_color: Color = UPGRADED if upgraded else WHITE
	if _name_lines.size() == 1:
		_add_dot(DOT_TITLE, NAME_DOT_AT)
		_add_text(_name_lines[0], NAME_AT, _title_font, 14, name_color)
	else:
		for index: int in _name_lines.size():
			var width: float = _title_font.get_string_size(_name_lines[index], HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
			_add_text(
				_name_lines[index],
				Vector2(floorf((EQUIP_WIDTH - width) / 2.0), NAME_AT.y + NAME_LINE * index),
				_title_font,
				14,
				name_color,
			)
	if not _flags.is_empty():
		var flag_width: float = _font.get_string_size(_flags, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		_add_text(
			_flags,
			Vector2(floorf((EQUIP_WIDTH - flag_width) / 2.0), LINE_AREA + NAME_LINE * _name_lines.size()),
			_font,
			12,
			FLAG,
		)
	if not _until.is_empty():
		var until_width: float = _font.get_string_size(_until, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		_add_text(
			_until,
			Vector2(
				floorf((EQUIP_WIDTH - until_width) / 2.0),
				LINE_AREA + NAME_LINE * _name_lines.size() + (FLAG_LINE if not _flags.is_empty() else 0.0),
			),
			_font,
			12,
			EQUIP_EXPIRY,
		)
	var y0: float = _get_icon_top()
	_add_icon_base(Vector2(ICON_BASE_X, y0))
	_add_requirements(y0)
	_add_jobs(y0)
	var dotline: SpriteData = _frame.get_canvas(EQUIP_FRAME + "/dotline")
	if dotline != null:
		UiNodeCanvas.texture(_canvas, dotline.texture, Vector2(0, y0 + ICON_BLOCK))
	var y: float = y0 + ICON_BLOCK + STATS_GAP
	for runs: Array in _lines:
		_add_dot(DOT_LINE, Vector2(LINE_DOT_AT.x, y + LINE_DOT_AT.y))
		var x: float = LINE_X
		for run: Array in runs:
			var font: Font = run[2]
			var font_size: int = 11 if font == _small else 12
			# The smaller font sits on the same baseline.
			_add_text(run[0], Vector2(x, y + (1.0 if font == _small else 0.0)), font, font_size, run[1])
			x += font.get_string_size(run[0], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		y += LINE_PITCH
	for runs: Array in _dye_lines:
		var x: float = DYE_X
		for run: Array in runs:
			_add_text(run[0], Vector2(x, y), _font, 12, run[1])
			x += _font.get_string_size(run[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		y += LINE_PITCH
	_add_description(Vector2(DESCRIPTION_X, y + _preview_height))


func _add_item() -> void:
	add_frame2(_canvas, _frame, Rect2(Vector2.ZERO, size))
	var shift := Vector2(0, _get_pet_shift())
	if _pet_rows.is_empty():
		_add_dot(DOT_TITLE, ITEM_DOT_AT)
		_add_text(_name_lines[0], ITEM_NAME_AT, _title_font, 14, WHITE)
	else:
		# A pet's title and its rows are centered (pets.md "The pet tooltip" 1-3).
		var title_width: float = _title_font.get_string_size(_name_lines[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		_add_text(_name_lines[0], Vector2(floorf((size.x - title_width) / 2.0), ITEM_NAME_AT.y), _title_font, 14, WHITE)
		for index: int in _pet_rows.size():
			var row_width: float = _font.get_string_size(_pet_rows[index][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			_add_text(
				_pet_rows[index][0],
				Vector2(floorf((size.x - row_width) / 2.0), PET_ROWS_TOP + PET_ROW_PITCH * index),
				_font,
				12,
				_pet_rows[index][1],
			)
	for index: int in _flag_rows.size():
		var row_width: float = _font.get_string_size(_flag_rows[index], HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		_add_text(
			_flag_rows[index],
			Vector2(floorf((size.x - row_width) / 2.0), PET_ROWS_TOP + FLAG_ROW_PITCH * index),
			_font,
			12,
			PET_ORANGE,
		)
	if not _until.is_empty():
		var until_width: float = _font.get_string_size(_until, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		_add_text(
			_until,
			Vector2(floorf((size.x - until_width) / 2.0), PET_ROWS_TOP + FLAG_ROW_PITCH * _flag_rows.size()),
			_font,
			12,
			WHITE,
		)
	_add_icon_base(ITEM_ICON_BASE + shift)
	var required: int = int(item.info.get("reqLevel", 0))
	var description_at: Vector2 = ITEM_DESCRIPTION + shift
	if required > 0:
		# Red when the character's level is short.
		var glyph_set: String = "Cannot" if required > _get_have("reqLEV") else "Can"
		var req_y: float = (
			ITEM_REQ_AT.y + FLAG_ROW_PITCH * _flag_rows.size() + (EXPIRY_REQ_PITCH if not _until.is_empty() else 0.0)
		)
		_add_glyph(glyph_set, "reqLEV", Vector2(ITEM_REQ_AT.x, req_y))
		var x: float = ITEM_REQ_DIGITS_X
		for digit: String in str(required):
			x += _add_glyph(glyph_set, digit, Vector2(x, req_y)) + REQ_DIGIT_GAP
		description_at.y = ITEM_REQ_DESCRIPTION_Y + shift.y
	_add_description(description_at)


## How far a pet's title rows, or another item's flag lines and expiry line, push the icon block and the
## description down (0 without them).
func _get_pet_shift() -> float:
	var expiry: float = EXPIRY_PITCH if not _until.is_empty() else 0.0
	if not _flag_rows.is_empty() or expiry > 0.0:
		return FLAG_ROW_PITCH * _flag_rows.size() + expiry
	if _pet_rows.is_empty():
		return 0.0
	return PET_ROWS_TOP + PET_ROW_PITCH * _pet_rows.size() - ITEM_ICON_BASE.y


## Whether the pet can't be traded: tradeBlock, or (a cash item tradable once before it's used, SP 3233) once it
## has been summoned (M: CW keeps the flag in the item's attributes).
func _is_untradable() -> bool:
	return int(item.info.get("tradeBlock", 0)) != 0 or bool(instance.get("summoned", false))


## The icon base at [param base_at] (the item's icon is added as a child over its shadow).
func _add_icon_base(base_at: Vector2) -> void:
	var base: SpriteData = _frame.get_canvas(ICON_BASE)
	if base != null:
		UiNodeCanvas.texture(_canvas, base.texture, base_at)


## The REQ rows: each label and number in the Can (met), Cannot (unmet) or Disabled (no requirement) glyphs.
func _add_requirements(y0: float) -> void:
	for index: int in REQUIREMENTS.size():
		var required: int = int(item.info.get(REQUIREMENTS[index][1], 0))
		var have: int = _get_have(REQUIREMENTS[index][0])
		var glyph_set: String = "Disabled" if required <= 0 else ("Cannot" if required > have else "Can")
		var y: float = y0 + REQ_Y + REQ_PITCH * index
		_add_glyph(glyph_set, REQUIREMENTS[index][0], Vector2(REQ_X, y))
		var x: float = REQ_DIGITS_X
		for digit: String in str(maxi(required, 0)):
			x += _add_glyph(glyph_set, digit, Vector2(x, y)) + REQ_DIGIT_GAP


## The character's value a requirement is compared with.
func _get_have(requirement: String) -> int:
	if stats == null:
		return 0
	match requirement:
		"reqLEV":
			return stats.level
		"reqSTR":
			return stats.total_strength
		"reqDEX":
			return stats.total_dexterity
		"reqINT":
			return stats.total_intelligence
		"reqLUK":
			return stats.total_luck
		"reqPOP":
			return stats.fame
	return 0


## Draws glyph [param glyph] of set [param glyph_set] at [param at] (its top-left); returns its width.
func _add_glyph(glyph_set: String, glyph: String, at: Vector2) -> float:
	var sprite: SpriteData = _frame.get_canvas((GLYPHS % glyph_set) + "/" + glyph)
	if sprite == null or sprite.texture == null:
		return 0.0
	UiNodeCanvas.texture(_canvas, sprite.texture, at)
	return sprite.texture.get_width()


## The job row: Beginner, Warrior, Magician, Bowman, Thief, each enabled when the item's "reqJob" allows it.
func _add_jobs(y0: float) -> void:
	var required: int = int(item.info.get("reqJob", 0))
	for index: int in JOB_COUNT:
		var allowed: bool = (
			required <= 0
			if index == 0
			else (required >= 0 and (required == 0 or required & (1 << (index - 1)) != 0))
		)
		var sprite: SpriteData = _frame.get_canvas(JOBS % ["enable" if allowed else "disable", index])
		if sprite != null:
			UiNodeCanvas.texture(_canvas, sprite.texture, Vector2(JOB_X, y0 + JOB_ROW) - Vector2(sprite.origin))


func _add_description(at: Vector2) -> void:
	var y: float = at.y
	for runs: Array in _description:
		var x: float = at.x
		for run: Array in runs:
			_add_text(run[0], Vector2(x, y), _font, 12, run[1])
			x += _font.get_string_size(run[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		y += LINE_PITCH


func _add_dot(path: String, at: Vector2) -> void:
	var dot: SpriteData = _dots.get_canvas(path) if _dots != null else null
	if dot != null:
		UiNodeCanvas.texture(_canvas, dot.texture, at)


## [param text] with its cell's top-left at [param at].
func _add_text(text: String, at: Vector2, font: Font, font_size: int, color: Color) -> void:
	if font != null:
		UiNodeCanvas.text(_canvas, font, at + Vector2(0, font.get_ascent(font_size)), text, font_size, color)
