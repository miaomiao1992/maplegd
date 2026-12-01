## The Cash Shop's hover tooltip for a package commodity (ItemId 9100000-9109999; decomp/spec/login-and-channels.md
## "The Cash Shop window" 7, "Package tooltip", RE 2026-10-29, function 0x142706FA0): UIToolTip's Item/Frame2 box,
## 239 wide and 67 + 16 × note lines + 41 × rows tall. The title dot (Tooltip.img Equip/Dot/0) at (10, 15) and the
## package's name at (18, 10) (Arial 14 bold white); then, from y 32, the notes (x 10, wrapped at 229, 16 px apart):
## the account limit's count left (red), "Can only be purchased with NX." and the trade line (orange #FF8A18), and
## "Available Again: <date> UTC" (red) while its cooldown runs. Each content row (Etc/CashPackage SN list): y + 3 the
## separator (tooltipPackage/line, #5255A9) at x 10, y + 4 the row: the icon's back (tooltipPackage/iconback) at
## (10, row), the icon with its origin at (10, row + 32), the name at (49, row) (Arial 12 white, cut to 140 px with
## "..."), then at 55 + the name's width (top row + 1) the BONUS badge for a bonus row or the discount badge
## (saleEntry/discountRateBack) with "%d%%" (Arial 10 black, centered on its left + 12); the price at (49, row + 16):
## the original price, red for a bonus row; a discounted row strikes it through (1 px white at half the font's
## height), then the arrow at (49 + w + 5, row + 20) and the sale price at (49 + w + 17, row + 16). One more
## separator after the last row, then the TOTAL art at (14, y + 4) and the package's own price at (49, y). The % is
## (orig − price) × 100 / orig, truncated; the original price is the commodity's originalPrice (else its Price).
class_name CashShopPackageTip
extends NodeCanvasControl

const UI_NAME: String = "CashShopUI"
const FRAME_UI: String = "UIToolTip"
const DOT_UI: String = "Tooltip"
const DOT: String = "Equip/Dot/0"
const ROOT: String = "tooltipPackage/"
const DISCOUNT_BADGE: String = "saleEntry/discountRateBack"
const WIDTH: float = 239.0
const BASE_HEIGHT: float = 67.0
const ROW_PITCH: float = 41.0
const NOTE_PITCH: float = 16.0
const NOTE_WRAP: float = 229.0
const TITLE_AT := Vector2(18, 10)
const DOT_AT := Vector2(10, 15)
const TITLE_GAP: float = 22.0
const LEFT: float = 10.0
const TEXT_X: float = 49.0
const NAME_WIDTH: float = 140.0
const BADGE_GAP: float = 6.0
const BADGE_TEXT_CENTER: float = 12.0
const ARROW_GAP: float = 5.0
const SALE_GAP: float = 17.0
const TOTAL_AT := Vector2(14, 4)
const TITLE_SIZE: int = 14
const FONT_SIZE: int = 12
const BADGE_SIZE: int = 10
const NOTE_COLOR := Color8(0xFF, 0x8A, 0x18)
const RED := Color8(0xFF, 0x33, 0x33)
## SP 3237, the count line per limit kind (SP 4090, 4089, 4088) and SP 6249.
const NX_ONLY: String = "Can only be purchased with NX."
const LIMIT_LEFT: Dictionary[CashShopRules.LimitKind, String] = {
	CashShopRules.LimitKind.ACCOUNT: "Remaining within the account: %d",
	CashShopRules.LimitKind.WORLD: "Remaining within the world: %d",
	CashShopRules.LimitKind.CHARACTER: "Remaining: %d",
}
const AVAILABLE_AGAIN: String = "Available Again: %s UTC"

## [text, color] per note line.
var _notes: Array[Array] = []
## Per row: {"item_id", "name", "orig", "price", "bonus"}.
var _rows: Array[Dictionary] = []
var _title: String = ""
var _total: int = 0
var _font: Font
var _title_font: Font
var _badge_font: Font


func _init() -> void:
	super()
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## The tooltip of package commodity [param sn] from [param catalog]; [param buy_left] the account's purchases left
## (−1: no limit), [param available_at] the Unix second its cooldown ends (0: none).
static func show_package(
	catalog: CashShopData,
	sn: int,
	buy_left: int = -1,
	available_at: int = 0,
) -> CashShopPackageTip:
	var tip := CashShopPackageTip.new()
	tip.set_up(catalog, sn, buy_left, available_at)
	return tip


func set_up(catalog: CashShopData, sn: int, buy_left: int, available_at: int) -> void:
	_font = Assets.ui_font(FONT_SIZE)
	_title_font = Assets.ui_font(TITLE_SIZE, true)
	_badge_font = Assets.ui_font(BADGE_SIZE)
	var commodity: Dictionary = catalog.commodities.get(sn, { })
	var package_id: int = int(commodity.get("ItemId", 0))
	var package: ItemData = Assets.item(package_id)
	_title = package.item_name if package != null else ""
	_total = int(commodity.get("Price", 0))
	_notes.clear()
	var kind: CashShopRules.LimitKind = CashShopRules.get_limit_kind(commodity)
	if buy_left >= 0 and LIMIT_LEFT.has(kind):
		_add_note(LIMIT_LEFT[kind] % buy_left, RED)
	_add_note(NX_ONLY, NOTE_COLOR)
	_add_note(ItemToolTip.SALE_UNTRADABLE.replace("#", ""), NOTE_COLOR)
	if available_at > 0:
		_add_note(AVAILABLE_AGAIN % _format_date(available_at), RED)
	_rows.clear()
	for row_sn: Variant in catalog.packages.get(package_id, []):
		var row: Dictionary = catalog.commodities.get(int(row_sn), { })
		var item_id: int = int(row.get("ItemId", 0))
		var item: ItemData = Assets.item(item_id)
		var price: int = int(row.get("Price", 0))
		_rows.append(
			{
				"item_id": item_id,
				"name": item.item_name if item != null else "",
				"price": price,
				"orig": int(row.get("originalPrice", price)),
				"bonus": int(row.get("Bonus", 0)) != 0,
			}
		)
	size = Vector2(WIDTH, BASE_HEIGHT + NOTE_PITCH * _notes.size() + ROW_PITCH * _rows.size())
	queue_repaint()


## The discount of a row: (orig − price) × 100 / orig, truncated; 0 without one.
static func get_discount(orig: int, price: int) -> int:
	if orig <= 0 or price >= orig:
		return 0
	@warning_ignore("integer_division")
	return (orig - price) * 100 / orig


func _add_note(text: String, color: Color) -> void:
	var line: String = ""
	for word: String in text.split(" "):
		var tried: String = word if line.is_empty() else line + " " + word
		if not line.is_empty() and _width(_font, FONT_SIZE, tried) > NOTE_WRAP:
			_notes.append([line, color])
			line = word
		else:
			line = tried
	if not line.is_empty():
		_notes.append([line, color])


## "M/D/YYYY HH:MM" in UTC (live: "Available Again: 11/6/2026 11:27 UTC").
static func _format_date(unix: int) -> String:
	var date: Dictionary = Time.get_datetime_dict_from_unix_time(unix)
	return "%d/%d/%d %02d:%02d" % [date["month"], date["day"], date["year"], date["hour"], date["minute"]]


func _repaint() -> void:
	UiNodeCanvas.clear(_canvas)
	var frame: UiLayoutData = Assets.ui_layout(FRAME_UI)
	if frame != null:
		ItemToolTip.add_frame2(_canvas, frame, Rect2(Vector2.ZERO, size))
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	var dots: UiLayoutData = Assets.ui_layout(DOT_UI)
	if layout == null or _font == null:
		return
	var dot: SpriteData = dots.get_canvas(DOT) if dots != null else null
	if dot != null:
		UiNodeCanvas.texture(_canvas, dot.texture, DOT_AT)
	_text(_title_font, TITLE_SIZE, TITLE_AT, _title, Color.WHITE)
	var y: float = TITLE_AT.y + TITLE_GAP
	for note: Array in _notes:
		_text(_font, FONT_SIZE, Vector2(LEFT, y), str(note[0]), note[1])
		y += NOTE_PITCH
	var line: SpriteData = layout.get_canvas(ROOT + "line")
	for row: Dictionary in _rows:
		y += 3.0
		if line != null:
			UiNodeCanvas.texture(_canvas, line.texture, Vector2(LEFT, y))
		y += 4.0
		_paint_row(layout, row, y)
		y += ROW_PITCH - 7.0
	y += 3.0
	if line != null:
		UiNodeCanvas.texture(_canvas, line.texture, Vector2(LEFT, y))
	y += 4.0
	var total: SpriteData = layout.get_canvas(ROOT + "total")
	if total != null:
		UiNodeCanvas.texture(_canvas, total.texture, Vector2(TOTAL_AT.x, y + TOTAL_AT.y))
	_text(
		_font,
		FONT_SIZE,
		Vector2(TEXT_X, y),
		CashShopEntry.PRICE_FORMAT % TextFormat.group_digits(_total),
		Color.WHITE,
	)


func _paint_row(layout: UiLayoutData, row: Dictionary, top: float) -> void:
	var back: SpriteData = layout.get_canvas(ROOT + "iconback")
	if back != null:
		UiNodeCanvas.texture(_canvas, back.texture, Vector2(LEFT, top))
	var icon: SpriteData = ItemSlot.get_icon(int(row["item_id"]))
	if icon != null:
		UiNodeCanvas.texture(_canvas, icon.texture, Vector2(LEFT, top + 32.0) - Vector2(icon.origin))
	var shown_name: String = TextFormat.cut_to_width(str(row["name"]), _font, FONT_SIZE, NAME_WIDTH)
	_text(_font, FONT_SIZE, Vector2(TEXT_X, top), shown_name, Color.WHITE)
	var badge_left: float = TEXT_X + BADGE_GAP + _width(_font, FONT_SIZE, shown_name)
	var orig: int = int(row["orig"])
	var price: int = int(row["price"])
	var bonus: bool = bool(row["bonus"])
	var discount: int = 0 if bonus else get_discount(orig, price)
	if bonus:
		var badge: SpriteData = layout.get_canvas(ROOT + "bonus")
		if badge != null:
			UiNodeCanvas.texture(_canvas, badge.texture, Vector2(badge_left, top + 1.0))
	elif discount > 0:
		var badge: SpriteData = layout.get_canvas(DISCOUNT_BADGE)
		if badge != null:
			UiNodeCanvas.texture(_canvas, badge.texture, Vector2(badge_left, top + 1.0))
		var percent: String = "%d%%" % discount
		var center: float = badge_left + BADGE_TEXT_CENTER - floorf(_width(_badge_font, BADGE_SIZE, percent) / 2.0)
		_text(_badge_font, BADGE_SIZE, Vector2(center, top + 2.0), percent, Color.BLACK)
	var orig_text: String = CashShopEntry.PRICE_FORMAT % TextFormat.group_digits(orig)
	var price_y: float = top + 16.0
	_text(_font, FONT_SIZE, Vector2(TEXT_X, price_y), orig_text, RED if bonus else Color.WHITE)
	if discount <= 0:
		return
	var w: float = _width(_font, FONT_SIZE, orig_text)
	UiNodeCanvas.rect(_canvas, Rect2(TEXT_X, price_y + floorf(FONT_SIZE / 2.0), w, 1.0), Color.WHITE)
	var arrow: SpriteData = layout.get_canvas(ROOT + "arrow")
	if arrow != null:
		UiNodeCanvas.texture(_canvas, arrow.texture, Vector2(TEXT_X + w + ARROW_GAP, top + 20.0))
	_text(
		_font,
		FONT_SIZE,
		Vector2(TEXT_X + w + SALE_GAP, price_y),
		CashShopEntry.PRICE_FORMAT % TextFormat.group_digits(price),
		Color.WHITE,
	)


## [param shown] with its top-left at [param at].
func _text(font: Font, font_size: int, at: Vector2, shown: String, color: Color) -> void:
	if font != null:
		UiNodeCanvas.text(_canvas, font, at + Vector2(0, font.get_ascent(font_size)), shown, font_size, color)


static func _width(font: Font, font_size: int, shown: String) -> float:
	return font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x if font != null else 0.0
