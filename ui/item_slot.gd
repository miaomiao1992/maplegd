@tool
## One 32 × 32 inventory slot (decomp/spec/ui-windows.md 2; ui-drawing.md "Inventory"): the item's shadow, its icon
## and its count. "canvas:shadow" at (3, 26), for equipment only (other items' icons carry their own shadow; the code
## and the live screenshots agree); the icon at (0, 32) − its origin; the count in Basic's "ItemNo" digits at
## (0, 20), touching, for every item but pets and the cash items that don't stack (CUIItem__Draw_q's gate: Use /
## Set-up / Etc always; elsewhere 0x140467690, true for all equipment, stackable cash types, 568xxxx and 5180000; a
## live Equip-tab screenshot shows the "1"). A cash item stacks when its slotMax is over 1 (the cash type list
## itself isn't converted). The Aurora badge (Item.img "AuroraStamp", 12 × 12, at (20, 20)) marks a dyeable
## (`colorvar`) item that is bound, i.e. no longer exchangeable for Aurora Stamps (ui-drawing.md "Icon badges, the dye
## line and the dye preview"; CW draws it in every item icon).
class_name ItemSlot
extends Control

const SLOT_SIZE := Vector2(32, 32)
const ICON_BASE := Vector2(0, 32)
const SHADOW_OFFSET := Vector2(3, 26)
const COUNT_OFFSET := Vector2(0, 20)
const COUNT_DIGITS: String = "ItemNo"
const BASIC_UI: String = "Basic"
const ITEM_UI: String = "Item"
const AURORA_BADGE: String = "AuroraStamp"
## The cash badge (ui-drawing.md "Icon badges"): Item.img "Cash" (13 × 13, origin (13, 13)) at the icon's
## bottom-right, on any cash item (5000000-5999999, or info "cash"), unless a bottom-right mark (the Aurora "A") is
## drawn. The expiry clock: ItemIcon.img "timeLimit" (11 × 11, origin (0, 32)) at the icon's top-left, where the
## caller enables it ([member show_expiry]), on an item with an end date.
const CASH_BADGE: String = "Cash"
const ICON_UI: String = "ItemIcon"
const EXPIRY_BADGE: String = "timeLimit"
const CASH_FIRST: int = 5000000
const CASH_LAST: int = 5999999
## The dyed item's prism label (ColoringPrism.img, 11 × 10, origin (−2, 11): at (2, 21) on a slot).
const PRISM_UI: String = "ColoringPrism"
const PRISM_BADGE: String = "ColoringPrism/ColoringPrismLabel/0"
## Pets (500xxxx) show no count; these cash items always do.
const PET_PREFIX: int = 500
const COUNTED_CASH_RANGE := Vector2i(5680000, 5690000)
const COUNTED_CASH_ITEM: int = 5180000

## The shadow under every item (Item.img "canvas:shadow").
@export var shadow: Texture2D
## The item shown (0 for none) and how many.
var item_id: int = 0:
	set(value):
		if value != item_id:
			item_id = value
			_queue_repaint()
var count: int = 0:
	set(value):
		if value != count:
			count = value
			_queue_repaint()
## Dimmed with Item.img's "disabled2" (a palette's ineligible Deco items: items.md 10; the look is M).
var dimmed: bool = false:
	set(value):
		if value != dimmed:
			dimmed = value
			_queue_repaint()
## The item's own data (an equip's stats, the crate flag, a dye), for the icon badges.
var data: Dictionary = { }:
	set(value):
		if value != data:
			data = value
			_queue_repaint()
## The running cooldown's "cooltime" frame drawn over the slot (at −its origin), or null.
var cooldown: SpriteData:
	set(value):
		if value != cooldown:
			cooldown = value
			_queue_repaint()
## False in the equipment window, which draws no counts.
var show_count: bool = true
## Draws the count whatever the item (the Cash Shop's inventory panel), and where it starts.
var always_count: bool = false
var count_offset: Vector2 = COUNT_OFFSET
## The cash "C" badge (on unless the caller hides it) and the expiry clock (the inventory turns it on).
var show_cash_badge: bool = true
var show_expiry: bool = false
## True in the equipment window: CW draws the slot into its 33 × 33 canvas first, so the shadow's alpha applies twice
## (live: about the square of the inventory's).
var shadow_alpha_twice: bool = false

## [member shadow] with every pixel's alpha squared, made once per texture.
static var _faded_shadows: Dictionary[Texture2D, Texture2D] = { }


## The internal holder of the look's nodes ([UiNodeCanvas]); the first look is made at the end of the frame.
var _canvas: Control = _make_canvas()
var _repaint_queued: bool = false


func _make_canvas() -> Control:
	var canvas: Control = UiNodeCanvas.make_canvas(self)
	_queue_repaint()
	return canvas


## Makes the nodes again at the end of the frame (once, however many changes).
func _queue_repaint() -> void:
	if not _repaint_queued:
		_repaint_queued = true
		_repaint.call_deferred()


func _init() -> void:
	size = SLOT_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## [param texture] with its alpha applied twice (each pixel's alpha squared).
static func _get_faded_shadow(texture: Texture2D) -> Texture2D:
	if _faded_shadows.has(texture):
		return _faded_shadows[texture]
	var image: Image = texture.get_image()
	if image == null:
		return texture
	image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	for y: int in image.get_height():
		for x: int in image.get_width():
			var color: Color = image.get_pixel(x, y)
			color.a = color.a * color.a
			image.set_pixel(x, y, color)
	var faded := ImageTexture.create_from_image(image)
	_faded_shadows[texture] = faded
	return faded


## The inventory icon of item [param id], or null.
static func get_icon(id: int) -> SpriteData:
	var item: ItemData = Assets.item(id)
	if item == null or item.icon == null or item.icon.frames.is_empty():
		return null
	return item.icon.frames[0]


## The look as nodes on the internal canvas (made again after a change).
func _repaint() -> void:
	_repaint_queued = false
	UiNodeCanvas.clear(_canvas)
	if item_id == 0:
		return
	if shadow != null and ItemData.get_tab(item_id) == ItemData.Tab.EQUIP:
		UiNodeCanvas.texture(_canvas, _get_faded_shadow(shadow) if shadow_alpha_twice else shadow, SHADOW_OFFSET)
	var icon: SpriteData = get_icon(item_id)
	if icon != null:
		UiNodeCanvas.texture(_canvas, icon.texture, ICON_BASE - Vector2(icon.origin))
	if not Dye.of(data).is_empty():
		var prism_layout: UiLayoutData = Assets.ui_layout(PRISM_UI)
		var prism: SpriteData = prism_layout.get_canvas(PRISM_BADGE) if prism_layout != null else null
		if prism != null:
			UiNodeCanvas.texture(_canvas, prism.texture, ICON_BASE - Vector2(prism.origin))
	var item_layout: UiLayoutData = Assets.ui_layout(ITEM_UI)
	if has_aurora_badge(item_id, data):
		var badge: SpriteData = item_layout.get_canvas(AURORA_BADGE) if item_layout != null else null
		if badge != null:
			UiNodeCanvas.texture(_canvas, badge.texture, SLOT_SIZE - Vector2(badge.origin))
	elif show_cash_badge and is_cash(item_id):
		var cash: SpriteData = item_layout.get_canvas(CASH_BADGE) if item_layout != null else null
		if cash != null:
			UiNodeCanvas.texture(_canvas, cash.texture, SLOT_SIZE - Vector2(cash.origin))
	if show_expiry and int(data.get(ServerCashShop.EXPIRE_KEY, 0)) > 0:
		var icon_layout: UiLayoutData = Assets.ui_layout(ICON_UI)
		var clock: SpriteData = icon_layout.get_canvas(EXPIRY_BADGE) if icon_layout != null else null
		if clock != null:
			UiNodeCanvas.texture(_canvas, clock.texture, ICON_BASE - Vector2(clock.origin))
	if show_count and (always_count or _has_count(item_id)):
		_add_count()
	if dimmed:
		var dim_layout: UiLayoutData = Assets.ui_layout(ITEM_UI)
		var dim: SpriteData = dim_layout.get_canvas("canvas:disabled2") if dim_layout != null else null
		if dim != null:
			UiNodeCanvas.texture(_canvas, dim.texture, -Vector2(dim.origin))
	if cooldown != null:
		UiNodeCanvas.texture(_canvas, cooldown.texture, -Vector2(cooldown.origin))


## Whether item [param id] is a cash item (its "C" badge): 5000000-5999999, or an item with info "cash".
static func is_cash(id: int) -> bool:
	if id >= CASH_FIRST and id <= CASH_LAST:
		return true
	var item: ItemData = Assets.item(id)
	return item != null and int(item.info.get("cash", 0)) != 0


## Whether item [param id] with [param item_data] shows the Aurora badge: a `colorvar` equip that is bound (not
## exchangeable for stamps any more).
static func has_aurora_badge(id: int, item_data: Dictionary) -> bool:
	if id < 1000000 or id >= 2000000:
		return false
	var item: ItemData = Assets.item(id)
	return (
		item != null and int(item.info.get("colorvar", 0)) != 0
		and not bool(item_data.get(ServerCrates.EXCHANGEABLE_KEY, false))
	)


## Whether [param id]'s count is drawn.
static func _has_count(id: int) -> bool:
	@warning_ignore("integer_division")
	if id / 10000 == PET_PREFIX:
		return false
	if ItemData.get_tab(id) != ItemData.Tab.CASH:
		return true
	if id == COUNTED_CASH_ITEM or (id >= COUNTED_CASH_RANGE.x and id < COUNTED_CASH_RANGE.y):
		return true
	var item: ItemData = Assets.item(id)
	return item != null and item.get_slot_max() > 1


func _add_count() -> void:
	var basic: UiLayoutData = Assets.ui_layout(BASIC_UI)
	if basic == null:
		return
	var x: float = count_offset.x
	for digit: String in str(count):
		var sprite: SpriteData = basic.get_canvas("%s/%s" % [COUNT_DIGITS, digit])
		if sprite == null:
			continue
		UiNodeCanvas.texture(_canvas, sprite.texture, Vector2(x, count_offset.y) - Vector2(sprite.origin))
		x += sprite.texture.get_width()
